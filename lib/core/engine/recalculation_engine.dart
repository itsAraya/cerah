import 'dart:math';

import '../models/account_model.dart';
import '../models/cycle_settings_model.dart';
import '../models/pocket_model.dart';
import '../models/transaction_model.dart';

class ObligationCutSimulation {
  final PocketModel pocket;
  final int rawCut;
  final int actualNextCut;
  final int? effectiveRatioPercent;
  final String ratioLabel;

  const ObligationCutSimulation({
    required this.pocket,
    required this.rawCut,
    required this.actualNextCut,
    this.effectiveRatioPercent,
    required this.ratioLabel,
  });

  bool get isCapped => actualNextCut < rawCut;
}

class RecalculationResult {
  final List<AccountModel> accounts;
  final List<PocketModel> pockets;
  final CycleSettingsModel cycleSettings;
  final int mainSafeToSpend;
  final int totalReceivables;
  final int effectiveMainWithReceivables;
  final int remainingDays;
  final int dailySpendingLimit;

  const RecalculationResult({
    required this.accounts,
    required this.pockets,
    required this.cycleSettings,
    required this.mainSafeToSpend,
    this.totalReceivables = 0,
    int? effectiveMainWithReceivables,
    required this.remainingDays,
    required this.dailySpendingLimit,
  }) : effectiveMainWithReceivables =
           effectiveMainWithReceivables ?? (mainSafeToSpend + totalReceivables);
}

class RecalculationEngine {
  static const String behaviorDebtPayable = PocketModel.behaviorDebtPayable;
  static const String behaviorDebtReceivable = PocketModel.behaviorDebtReceivable;

  const RecalculationEngine();

  /// Menghitung total dana terkunci pada seluruh pocket aktif selain piutang teman (DEBT_RECEIVABLE).
  int calculateTotalLockedPockets(List<PocketModel> pockets) {
    return pockets
        .where((p) => p.isActive && p.behaviorType != behaviorDebtReceivable)
        .fold<int>(0, (sum, p) => sum + p.allocatedAmount);
  }

  /// Menghitung Main_Safe_To_Spend = Total_Liquid_Assets - Total_Locked_Pockets
  /// Nilai negatif ditampilkan jujur (tanpa di-clamp ke 0) bila terjadi defisit.
  int calculateMainSafeToSpend({
    required List<AccountModel> accounts,
    required List<PocketModel> pockets,
  }) {
    final totalLiquid = accounts
        .where((a) => a.type == 'LIQUID')
        .fold<int>(0, (sum, a) => sum + a.balance);

    final totalLocked = calculateTotalLockedPockets(pockets);

    return totalLiquid - totalLocked;
  }

  /// Menghitung total dana talangan / piutang teman aktif (DEBT_RECEIVABLE).
  int calculateTotalReceivables(List<PocketModel> pockets) {
    return pockets
        .where((p) => p.isActive && p.behaviorType == behaviorDebtReceivable)
        .fold<int>(0, (sum, p) => sum + p.allocatedAmount);
  }

  /// Menghitung total hak uang sebenarnya termasuk dana talangan yang harus dibayar teman:
  /// Effective_Main = Main_Safe_To_Spend + Total_Receivables.
  int calculateEffectiveMainWithReceivables({
    required List<AccountModel> accounts,
    required List<PocketModel> pockets,
  }) {
    final safeToSpend = calculateMainSafeToSpend(
      accounts: accounts,
      pockets: pockets,
    );
    final totalReceivables = calculateTotalReceivables(pockets);
    return safeToSpend + totalReceivables;
  }

  /// Menghitung sisa hari dalam siklus aktif.
  /// Jika now >= activeCycleEnd, pembagi bernilai minimal 1 (EC-08 anti-division-by-zero).
  int calculateRemainingDays({
    required int activeCycleEnd,
    required int nowTimestamp,
  }) {
    final diffMs = activeCycleEnd - nowTimestamp;
    if (diffMs <= 0) return 1;

    final days = (diffMs / 86400000).ceil();
    return max(1, days);
  }

  /// Menghitung batas belanja harian.
  /// Bernilai 0 jika Main_Safe_To_Spend <= 0.
  int calculateDailySpendingLimit({
    required int mainSafeToSpend,
    required int remainingDays,
  }) {
    if (mainSafeToSpend <= 0) return 0;
    final divisor = max(1, remainingDays);
    return mainSafeToSpend ~/ divisor;
  }

  /// Menghitung jumlah hari dalam bulan tertentu (menangani Februari 28/29 hari & bulan 30/31 hari).
  int _daysInMonth(int year, int month) {
    return DateTime(year, month + 1, 0).day;
  }

  /// Menghitung tanggal dalam bulan yang aman di-clamp (mis. tgl 31 pada Feb 2026 -> 28 Feb 2026).
  DateTime _clampedMonthDate(int year, int month, int desiredDay) {
    final normalized = DateTime(year, month, 1);
    final maxDay = _daysInMonth(normalized.year, normalized.month);
    final safeDay = desiredDay.clamp(1, maxDay);
    return DateTime(normalized.year, normalized.month, safeDay);
  }

  /// Menghitung rentang siklus aktif (start, end) untuk mode FIXED_DATE berdasarkan tanggal referensi.
  /// Menangani edge-case tanggal 29–31 pada bulan pendek (Februari kabisat/non-kabisat, April, dll.)
  /// serta transisi lintas tahun (Desember <-> Januari).
  ({int start, int end}) calculateFixedDateCycleBounds({
    required int referenceTimestamp,
    required int fixedDayOfMonth,
  }) {
    final safeDay = fixedDayOfMonth.clamp(1, 31);
    final ref = DateTime.fromMillisecondsSinceEpoch(referenceTimestamp);
    final refDateOnly = DateTime(ref.year, ref.month, ref.day);
    final thisMonthPayday = _clampedMonthDate(ref.year, ref.month, safeDay);

    if (!refDateOnly.isBefore(thisMonthPayday)) {
      final nextMonthPayday = _clampedMonthDate(ref.year, ref.month + 1, safeDay);
      return (
        start: thisMonthPayday.millisecondsSinceEpoch,
        end: nextMonthPayday.millisecondsSinceEpoch,
      );
    } else {
      final prevMonthPayday = _clampedMonthDate(ref.year, ref.month - 1, safeDay);
      return (
        start: prevMonthPayday.millisecondsSinceEpoch,
        end: thisMonthPayday.millisecondsSinceEpoch,
      );
    }
  }

  /// Menghitung rentang siklus aktif (start, end) ketika user menyimpan perubahan pengaturan siklus.
  ({int start, int end}) calculateCycleBoundsForSettings({
    required CycleSettingsModel currentSettings,
    required int newCycleDurationDays,
    required String newTriggerMode,
    int? newFixedDayOfMonth,
    int? newActiveCycleStart,
    required int referenceTimestamp,
  }) {
    final safeDuration = max(1, newCycleDurationDays);
    if (newTriggerMode == 'FIXED_DATE') {
      final day = (newFixedDayOfMonth ?? currentSettings.fixedDayOfMonth ?? 1).clamp(1, 31);
      return calculateFixedDateCycleBounds(
        referenceTimestamp: referenceTimestamp,
        fixedDayOfMonth: day,
      );
    }

    // Mode EVENT_DRIVEN: gunakan newActiveCycleStart bila diubah eksplisit oleh user,
    // atau pertahankan activeCycleStart eksisting (clamp ke referenceTimestamp jika di masa depan),
    // lalu hitung activeCycleEnd = start + (newCycleDurationDays * 86400000).
    final candidateStart = newActiveCycleStart ?? currentSettings.activeCycleStart;
    final start = candidateStart <= referenceTimestamp
        ? candidateStart
        : referenceTimestamp;
    final end = start + (safeDuration * 86400000);
    return (start: start, end: end);
  }

  /// Menghitung tanggal mulai dan akhir siklus baru saat pemasukan utama dicatat.
  ({int start, int end}) calculateCycleDatesOnPrimaryIncome({
    required int transactionTimestamp,
    required int cycleDurationDays,
    required String triggerMode,
    int? fixedDayOfMonth,
  }) {
    if (triggerMode == 'FIXED_DATE') {
      return calculateFixedDateCycleBounds(
        referenceTimestamp: transactionTimestamp,
        fixedDayOfMonth: (fixedDayOfMonth ?? 1).clamp(1, 31),
      );
    }

    // Mode EVENT_DRIVEN: siklus langsung dimulai dari timestamp pemasukan baru.
    final start = transactionTimestamp;
    final end = transactionTimestamp + (cycleDurationDays * 86400000);
    return (start: start, end: end);
  }

  /// Mengembalikan persentase rasio efektif (integer) untuk aturan AUTO_BY_CYCLE.
  int calculateAutoCycleRatioPercent(int cycleDurationDays) {
    final safeDays = max(1, cycleDurationDays);
    if (safeDays <= 15) return 50;
    if (safeDays >= 28) return 100;
    return (safeDays * 100) ~/ 30;
  }

  /// Mengembalikan label ringkas rasio otomatis berdasarkan durasi siklus (untuk tampilan UI).
  String describeAutoCycleRatio(int cycleDurationDays) {
    final safeDays = max(1, cycleDurationDays);
    if (safeDays <= 15) return '50% dari target';
    if (safeDays >= 28) return '100% dari target';
    final percent = calculateAutoCycleRatioPercent(safeDays);
    return '$percent% ($safeDays/30 target)';
  }

  /// Mengonversi periode tagihan pocket (`DAY`, `WEEK`, `MONTH`, `YEAR`) menjadi jumlah hari murni `int`.
  int billingPeriodToDays(int value, String unit) {
    final safeValue = max(1, value);
    switch (unit.trim().toUpperCase()) {
      case PocketModel.periodUnitDay:
        return safeValue;
      case PocketModel.periodUnitWeek:
        return safeValue * 7;
      case PocketModel.periodUnitMonth:
        return safeValue * 30;
      case PocketModel.periodUnitYear:
        return safeValue * 365;
      default:
        return safeValue * 30;
    }
  }

  /// Menghitung nominal potongan mentah (sebelum cap anti-overdeduction) secara murni integer / BigInt (nol double).
  int calculatePocketRawCut(PocketModel pocket, int cycleDurationDays) {
    return _calculateRawCut(pocket, cycleDurationDays);
  }

  int _calculateRawCut(PocketModel pocket, int cycleDurationDays) {
    final safeDays = max(1, cycleDurationDays);
    if (pocket.targetAmount <= 0 &&
        pocket.allocationRule != 'FIXED_PER_INCOME') {
      return 0;
    }

    switch (pocket.allocationRule) {
      case 'AUTO_BY_CYCLE':
        final periodDays = billingPeriodToDays(
          pocket.billingPeriodValue,
          pocket.billingPeriodUnit,
        );
        if (safeDays >= periodDays) {
          return pocket.targetAmount;
        } else if (periodDays == 30 && safeDays >= 14 && safeDays <= 15) {
          // Siklus 2-mingguan (14-15 hari) terhadap tagihan bulanan (30 hari): persis 50% target (EC-01)
          return pocket.targetAmount ~/ 2;
        } else if (periodDays == 30 && safeDays >= 28) {
          // Siklus bulanan (28-30 hari) terhadap tagihan bulanan (30 hari): 100% target (EC-03)
          return pocket.targetAmount;
        } else {
          // Kasus umum (tahunan 365 hari, multi-bulan, mingguan, harian, atau siklus kustom 23 hari)
          // Menggunakan BigInt agar aman dari integer overflow pada nominal besar.
          return (BigInt.from(pocket.targetAmount) *
                  BigInt.from(safeDays) ~/
                  BigInt.from(periodDays))
              .toInt();
        }
      case 'CUSTOM_PERCENTAGE':
        return (BigInt.from(pocket.targetAmount) *
                BigInt.from(pocket.customSplitValue) ~/
                BigInt.from(100))
            .toInt();
      case 'FIXED_PER_INCOME':
        return pocket.customSplitValue;
      default:
        return 0;
    }
  }

  /// Predikat tunggal bersama untuk menentukan apakah sebuah pocket berhak menerima
  /// potongan kewajiban otomatis saat pemasukan utama dicatat maupun dalam simulasi
  /// potongan siklus.
  ///
  /// Mengecualikan:
  /// - Pocket nonaktif (`!pocket.isActive`)
  /// - Piutang teman (`DEBT_RECEIVABLE`)
  /// - Batas jajan (`SPENDING_CAP`)
  /// - Akrual murni PayLater (`INSTALLMENT_RESERVE` dengan `targetAmount <= 0`)
  bool isEligibleForAutomaticObligationCut(PocketModel pocket) {
    if (!pocket.isActive) return false;
    switch (pocket.behaviorType) {
      case PocketModel.behaviorFixedCommitment:
      case PocketModel.behaviorSinkingFund:
      case PocketModel.behaviorDebtPayable:
        return true;
      case PocketModel.behaviorInstallmentReserve:
        return pocket.targetAmount > 0;
      case PocketModel.behaviorDebtReceivable:
      case PocketModel.behaviorSpendingCap:
      default:
        return false;
    }
  }

  /// Menyimulasikan potongan kewajiban otomatis untuk pocket aktif yang memenuhi
  /// `isEligibleForAutomaticObligationCut` pada durasi siklus tertentu tanpa
  /// memodifikasi state database.
  List<ObligationCutSimulation> simulateObligationCuts({
    required List<PocketModel> pockets,
    required int cycleDurationDays,
  }) {
    final safeDays = max(1, cycleDurationDays);
    final eligiblePockets = pockets.where(isEligibleForAutomaticObligationCut);

    return eligiblePockets.map((pocket) {
      final rawCut = _calculateRawCut(pocket, safeDays);
      final remainingNeed = max(0, pocket.targetAmount - pocket.allocatedAmount);
      final actualNextCut = min(rawCut, remainingNeed);
      final periodDays = billingPeriodToDays(
        pocket.billingPeriodValue,
        pocket.billingPeriodUnit,
      );

      int? effectivePercent;
      String ratioLabel;
      switch (pocket.allocationRule) {
        case 'AUTO_BY_CYCLE':
          if (periodDays == 30) {
            effectivePercent = calculateAutoCycleRatioPercent(safeDays);
            ratioLabel = (safeDays >= 14 && safeDays <= 15)
                ? '50% target'
                : safeDays >= 28
                    ? '100% target'
                    : '$effectivePercent% ($safeDays/30)';
          } else if (safeDays >= periodDays) {
            effectivePercent = 100;
            ratioLabel = '100% target';
          } else {
            effectivePercent = (safeDays * 100) ~/ periodDays;
            ratioLabel = '$effectivePercent% ($safeDays/$periodDays)';
          }
          break;
        case 'CUSTOM_PERCENTAGE':
          effectivePercent = pocket.customSplitValue;
          ratioLabel = 'Kustom ${pocket.customSplitValue}%';
          break;
        case 'FIXED_PER_INCOME':
          effectivePercent = pocket.targetAmount > 0
              ? (rawCut * 100) ~/ pocket.targetAmount
              : null;
          ratioLabel = 'Nominal tetap';
          break;
        default:
          effectivePercent = 0;
          ratioLabel = '0%';
      }

      return ObligationCutSimulation(
        pocket: pocket,
        rawCut: rawCut,
        actualNextCut: actualNextCut,
        effectiveRatioPercent: effectivePercent,
        ratioLabel: ratioLabel,
      );
    }).toList();
  }

  /// Menghitung potongan kewajiban otomatis pada pocket yang memenuhi
  /// `isEligibleForAutomaticObligationCut` dengan aturan anti-overdeduction.
  /// Mengecualikan pocket nonaktif, `DEBT_RECEIVABLE`, `SPENDING_CAP`, serta
  /// `INSTALLMENT_RESERVE` akrual murni (`targetAmount <= 0`).
  List<PocketModel> calculateObligationCuts({
    required List<PocketModel> pockets,
    required int cycleDurationDays,
  }) {
    return pockets.map((pocket) {
      if (!isEligibleForAutomaticObligationCut(pocket)) {
        return pocket;
      }

      final rawCut = _calculateRawCut(pocket, cycleDurationDays);

      // Cap Anti-Overdeduction: tidak boleh melebihi sisa kebutuhan menuju target_amount
      final remainingNeed = max(0, pocket.targetAmount - pocket.allocatedAmount);
      final actualCut = min(rawCut, remainingNeed);

      return pocket.copyWith(
        allocatedAmount: pocket.allocatedAmount + actualCut,
      );
    }).toList();
  }

  /// Alias atomik untuk memproses transaksi baru.
  RecalculationResult applyTransaction({
    required TransactionModel transaction,
    required List<AccountModel> accounts,
    required List<PocketModel> pockets,
    required CycleSettingsModel cycleSettings,
    required int currentTimestamp,
  }) {
    return processTransaction(
      transaction: transaction,
      accounts: accounts,
      pockets: pockets,
      cycleSettings: cycleSettings,
      currentTimestamp: currentTimestamp,
    );
  }

  /// Memproses transaksi baru dan memperbarui saldo akun, alokasi pocket, siklus, serta metrik keuangan.
  RecalculationResult processTransaction({
    required TransactionModel transaction,
    required List<AccountModel> accounts,
    required List<PocketModel> pockets,
    required CycleSettingsModel cycleSettings,
    required int currentTimestamp,
  }) {
    var updatedAccounts = List<AccountModel>.from(accounts);
    var updatedPockets = List<PocketModel>.from(pockets);
    var updatedCycle = cycleSettings;

    PocketModel? targetPocket;
    if (transaction.pocketId != null) {
      for (final p in updatedPockets) {
        if (p.id == transaction.pocketId) {
          targetPocket = p;
          break;
        }
      }
    }

    // Pelunasan piutang dari teman (INCOME ke pocket DEBT_RECEIVABLE) tidak pernah me-reset siklus.
    final isReceivableRepayment =
        transaction.type == 'INCOME' &&
        targetPocket != null &&
        targetPocket.behaviorType == behaviorDebtReceivable;
    final effectiveIsPrimaryIncome =
        transaction.isPrimaryIncome && !isReceivableRepayment;

    if (effectiveIsPrimaryIncome) {
      // 1. Reset / update siklus aktif
      final dates = calculateCycleDatesOnPrimaryIncome(
        transactionTimestamp: transaction.timestamp,
        cycleDurationDays: cycleSettings.cycleDurationDays,
        triggerMode: cycleSettings.triggerMode,
        fixedDayOfMonth: cycleSettings.fixedDayOfMonth,
      );
      updatedCycle = cycleSettings.copyWith(
        activeCycleStart: dates.start,
        activeCycleEnd: dates.end,
      );

      // 2. Tambah saldo akun penerima pemasukan
      updatedAccounts = updatedAccounts.map((acc) {
        if (acc.id == transaction.accountId) {
          return acc.copyWith(balance: acc.balance + transaction.amount);
        }
        return acc;
      }).toList();

      // 3. Potong kewajiban otomatis (anti-overdeduction)
      updatedPockets = calculateObligationCuts(
        pockets: updatedPockets,
        cycleDurationDays: updatedCycle.cycleDurationDays,
      );
    } else if (transaction.type == 'INCOME') {
      // Pemasukan sekunder biasa atau pelunasan piutang teman (tidak me-reset siklus atau potong kewajiban)
      updatedAccounts = updatedAccounts.map((acc) {
        if (acc.id == transaction.accountId) {
          return acc.copyWith(balance: acc.balance + transaction.amount);
        }
        return acc;
      }).toList();

      if (isReceivableRepayment) {
        updatedPockets = updatedPockets.map((p) {
          if (p.id == transaction.pocketId) {
            return p.copyWith(
              allocatedAmount: max(0, p.allocatedAmount - transaction.amount),
            );
          }
          return p;
        }).toList();
      }
    } else if (transaction.type == 'EXPENSE') {
      final accountIndex = updatedAccounts.indexWhere((a) => a.id == transaction.accountId);
      if (accountIndex == -1) {
        throw ArgumentError('Account with id "${transaction.accountId}" not found');
      }
      final account = updatedAccounts[accountIndex];

      if (account.type == 'LIQUID') {
        // Kurangi saldo liquid
        updatedAccounts[accountIndex] = account.copyWith(
          balance: account.balance - transaction.amount,
        );

        // Jika transaksi terhubung ke pocket khusus:
        if (transaction.pocketId != null) {
          updatedPockets = updatedPockets.map((p) {
            if (p.id == transaction.pocketId) {
              if (p.behaviorType == behaviorDebtReceivable) {
                // Nalangin teman: piutang bertambah
                return p.copyWith(
                  allocatedAmount: p.allocatedAmount + transaction.amount,
                );
              } else if (p.behaviorType == behaviorDebtPayable) {
                // Membayar hutangku: dana terkunci & sisa pokok hutang berkurang
                return p.copyWith(
                  allocatedAmount: max(0, p.allocatedAmount - transaction.amount),
                  targetAmount: max(0, p.targetAmount - transaction.amount),
                );
              }
              // Pengeluaran kewajiban biasa (EC-06)
              return p.copyWith(
                allocatedAmount: max(0, p.allocatedAmount - transaction.amount),
              );
            }
            return p;
          }).toList();
        }
      } else if (account.type == 'LIABILITY') {
        // Belanja PayLater (EC-07): utang berjalan bertambah
        updatedAccounts[accountIndex] = account.copyWith(
          balance: account.balance + transaction.amount,
        );

        // Kunci dana tunai pada pocket INSTALLMENT_RESERVE
        updatedPockets = updatedPockets.map((p) {
          if (p.behaviorType == 'INSTALLMENT_RESERVE' && p.isActive) {
            return p.copyWith(
              allocatedAmount: p.allocatedAmount + transaction.amount,
            );
          }
          return p;
        }).toList();
      }
    } else if (transaction.type == 'TRANSFER') {
      // Pelunasan tagihan PayLater atau transfer antar rekening
      if (transaction.pocketId != null) {
        updatedPockets = updatedPockets.map((p) {
          if (p.id == transaction.pocketId) {
            return p.copyWith(
              allocatedAmount: max(0, p.allocatedAmount - transaction.amount),
            );
          }
          return p;
        }).toList();
      }
    }

    final safeToSpend = calculateMainSafeToSpend(
      accounts: updatedAccounts,
      pockets: updatedPockets,
    );

    final totalReceivables = calculateTotalReceivables(updatedPockets);
    final effectiveMain = safeToSpend + totalReceivables;

    final remainingDays = calculateRemainingDays(
      activeCycleEnd: updatedCycle.activeCycleEnd,
      nowTimestamp: currentTimestamp,
    );

    final dailyLimit = calculateDailySpendingLimit(
      mainSafeToSpend: safeToSpend,
      remainingDays: remainingDays,
    );

    return RecalculationResult(
      accounts: updatedAccounts,
      pockets: updatedPockets,
      cycleSettings: updatedCycle,
      mainSafeToSpend: safeToSpend,
      totalReceivables: totalReceivables,
      effectiveMainWithReceivables: effectiveMain,
      remainingDays: remainingDays,
      dailySpendingLimit: dailyLimit,
    );
  }
}
