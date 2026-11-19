import 'dart:math';

import '../models/account_model.dart';
import '../models/cycle_settings_model.dart';
import '../models/pocket_model.dart';
import '../models/transaction_model.dart';

class RecalculationResult {
  final List<AccountModel> accounts;
  final List<PocketModel> pockets;
  final CycleSettingsModel cycleSettings;
  final int mainSafeToSpend;
  final int remainingDays;
  final int dailySpendingLimit;

  const RecalculationResult({
    required this.accounts,
    required this.pockets,
    required this.cycleSettings,
    required this.mainSafeToSpend,
    required this.remainingDays,
    required this.dailySpendingLimit,
  });
}

class RecalculationEngine {
  const RecalculationEngine();

  /// Menghitung Main_Safe_To_Spend = Total_Liquid_Assets - Total_Locked_Pockets
  /// Nilai negatif ditampilkan jujur (tanpa di-clamp ke 0) bila terjadi defisit.
  int calculateMainSafeToSpend({
    required List<AccountModel> accounts,
    required List<PocketModel> pockets,
  }) {
    final totalLiquid = accounts
        .where((a) => a.type == 'LIQUID')
        .fold<int>(0, (sum, a) => sum + a.balance);

    final totalLocked = pockets
        .where((p) => p.isActive)
        .fold<int>(0, (sum, p) => sum + p.allocatedAmount);

    return totalLiquid - totalLocked;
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

  /// Menghitung tanggal mulai dan akhir siklus baru saat pemasukan utama dicatat.
  ({int start, int end}) calculateCycleDatesOnPrimaryIncome({
    required int transactionTimestamp,
    required int cycleDurationDays,
    required String triggerMode,
    int? fixedDayOfMonth,
  }) {
    // Mode EVENT_DRIVEN: siklus langsung dimulai dari timestamp pemasukan baru.
    final start = transactionTimestamp;
    final end = transactionTimestamp + (cycleDurationDays * 86400000);
    return (start: start, end: end);
  }

  /// Menghitung potongan kewajiban otomatis pada pocket yang aktif dengan aturan anti-overdeduction.
  List<PocketModel> calculateObligationCuts({
    required List<PocketModel> pockets,
    required int cycleDurationDays,
  }) {
    return pockets.map((pocket) {
      if (!pocket.isActive) return pocket;

      int rawCut = 0;
      switch (pocket.allocationRule) {
        case 'AUTO_BY_CYCLE':
          if (cycleDurationDays <= 15) {
            // Misal siklus 14 hari: 50% target
            rawCut = pocket.targetAmount ~/ 2;
          } else if (cycleDurationDays >= 28) {
            // Misal siklus 30 hari: 100% target
            rawCut = pocket.targetAmount;
          } else {
            // Siklus fleksibel (misal 23 hari): proporsional pembagian integer
            rawCut = (pocket.targetAmount * cycleDurationDays) ~/ 30;
          }
          break;
        case 'CUSTOM_PERCENTAGE':
          rawCut = (pocket.targetAmount * pocket.customSplitValue) ~/ 100;
          break;
        case 'FIXED_PER_INCOME':
          rawCut = pocket.customSplitValue;
          break;
        default:
          rawCut = 0;
      }

      // Cap Anti-Overdeduction: tidak boleh melebihi sisa kebutuhan menuju target_amount
      final remainingNeed = max(0, pocket.targetAmount - pocket.allocatedAmount);
      final actualCut = min(rawCut, remainingNeed);

      return pocket.copyWith(
        allocatedAmount: pocket.allocatedAmount + actualCut,
      );
    }).toList();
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

    if (transaction.isPrimaryIncome) {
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
      // Pemasukan sekunder biasa (tidak me-reset siklus atau potong kewajiban)
      updatedAccounts = updatedAccounts.map((acc) {
        if (acc.id == transaction.accountId) {
          return acc.copyWith(balance: acc.balance + transaction.amount);
        }
        return acc;
      }).toList();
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

        // Jika belanja dari pocket khusus, kurangi alokasi dana pocket tersebut (EC-06)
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
      remainingDays: remainingDays,
      dailySpendingLimit: dailyLimit,
    );
  }
}
