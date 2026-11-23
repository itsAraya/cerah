import 'package:flutter_test/flutter_test.dart';
import 'package:cerah/core/engine/recalculation_engine.dart';
import 'package:cerah/core/models/account_model.dart';
import 'package:cerah/core/models/pocket_model.dart';
import 'package:cerah/core/models/cycle_settings_model.dart';
import 'package:cerah/core/models/transaction_model.dart';

void main() {
  group('RecalculationEngine Edge Cases (EC-01 to EC-08)', () {
    late RecalculationEngine engine;

    setUp(() {
      engine = const RecalculationEngine();
    });

    test('EC-01: Siklus Default 14 Hari & Potong 50%', () {
      final now = DateTime(2026, 11, 1).millisecondsSinceEpoch;
      final cycleSettings = CycleSettingsModel(
        id: 1,
        cycleDurationDays: 14,
        triggerMode: 'EVENT_DRIVEN',
        activeCycleStart: now,
        activeCycleEnd: now + (14 * 86400000),
      );

      final accounts = [
        const AccountModel(
          id: 'acc-jago',
          name: 'Bank Jago',
          type: 'LIQUID',
          balance: 0,
        ),
      ];

      final pockets = [
        const PocketModel(
          id: 'pocket-kakak',
          name: 'Pocket Kakak',
          icon: 'family',
          behaviorType: 'FIXED_COMMITMENT',
          targetAmount: 200000,
          allocatedAmount: 0,
          allocationRule: 'AUTO_BY_CYCLE',
        ),
        const PocketModel(
          id: 'pocket-paylater',
          name: 'Pocket PayLater',
          icon: 'credit_card',
          behaviorType: 'INSTALLMENT_RESERVE',
          targetAmount: 200000,
          allocatedAmount: 0,
          allocationRule: 'AUTO_BY_CYCLE',
        ),
      ];

      final primaryIncomeTx = TransactionModel(
        id: 'tx-01',
        type: 'INCOME',
        amount: 500000,
        accountId: 'acc-jago',
        categoryId: 'cat-salary',
        isPrimaryIncome: true,
        timestamp: now,
      );

      final result = engine.processTransaction(
        transaction: primaryIncomeTx,
        accounts: accounts,
        pockets: pockets,
        cycleSettings: cycleSettings,
        currentTimestamp: now,
      );

      final pocketKakak = result.pockets.firstWhere((p) => p.id == 'pocket-kakak');
      final pocketPayLater = result.pockets.firstWhere((p) => p.id == 'pocket-paylater');
      final jago = result.accounts.firstWhere((a) => a.id == 'acc-jago');

      expect(jago.balance, equals(500000));
      expect(pocketKakak.allocatedAmount, equals(100000), reason: '50% of 200000 in 14-day cycle');
      expect(pocketPayLater.allocatedAmount, equals(100000), reason: '50% of 200000 in 14-day cycle');
      expect(result.mainSafeToSpend, equals(300000), reason: '500000 - (100000 + 100000)');
      expect(result.remainingDays, equals(14));
      expect(result.dailySpendingLimit, equals(21428), reason: '300000 ~/ 14');
    });

    test('EC-02: Kiriman Kedua & Pencegahan Over-Deduction', () {
      final now = DateTime(2026, 11, 1).millisecondsSinceEpoch;
      final cycleSettings = CycleSettingsModel(
        id: 1,
        cycleDurationDays: 14,
        triggerMode: 'EVENT_DRIVEN',
        activeCycleStart: now,
        activeCycleEnd: now + (14 * 86400000),
      );

      // State after EC-01
      var accounts = [
        const AccountModel(
          id: 'acc-jago',
          name: 'Bank Jago',
          type: 'LIQUID',
          balance: 500000,
        ),
      ];

      var pockets = [
        const PocketModel(
          id: 'pocket-kakak',
          name: 'Pocket Kakak',
          icon: 'family',
          behaviorType: 'FIXED_COMMITMENT',
          targetAmount: 200000,
          allocatedAmount: 100000,
          allocationRule: 'AUTO_BY_CYCLE',
        ),
        const PocketModel(
          id: 'pocket-paylater',
          name: 'Pocket PayLater',
          icon: 'credit_card',
          behaviorType: 'INSTALLMENT_RESERVE',
          targetAmount: 200000,
          allocatedAmount: 100000,
          allocationRule: 'AUTO_BY_CYCLE',
        ),
      ];

      // Second primary income 500000 arrives before pockets are spent
      final tx2 = TransactionModel(
        id: 'tx-02',
        type: 'INCOME',
        amount: 500000,
        accountId: 'acc-jago',
        categoryId: 'cat-salary',
        isPrimaryIncome: true,
        timestamp: now + (7 * 86400000),
      );

      var result = engine.processTransaction(
        transaction: tx2,
        accounts: accounts,
        pockets: pockets,
        cycleSettings: cycleSettings,
        currentTimestamp: tx2.timestamp,
      );

      var pocketKakak = result.pockets.firstWhere((p) => p.id == 'pocket-kakak');
      var pocketPayLater = result.pockets.firstWhere((p) => p.id == 'pocket-paylater');

      expect(pocketKakak.allocatedAmount, equals(200000), reason: 'Should reach exactly 100% target');
      expect(pocketPayLater.allocatedAmount, equals(200000), reason: 'Should reach exactly 100% target');

      // Third primary income arrives while allocated_amount == target_amount
      final tx3 = TransactionModel(
        id: 'tx-03',
        type: 'INCOME',
        amount: 500000,
        accountId: 'acc-jago',
        categoryId: 'cat-salary',
        isPrimaryIncome: true,
        timestamp: tx2.timestamp + (2 * 86400000),
      );

      result = engine.processTransaction(
        transaction: tx3,
        accounts: result.accounts,
        pockets: result.pockets,
        cycleSettings: result.cycleSettings,
        currentTimestamp: tx3.timestamp,
      );

      pocketKakak = result.pockets.firstWhere((p) => p.id == 'pocket-kakak');
      pocketPayLater = result.pockets.firstWhere((p) => p.id == 'pocket-paylater');

      expect(pocketKakak.allocatedAmount, equals(200000), reason: 'Should NOT overdeduct past target');
      expect(pocketPayLater.allocatedAmount, equals(200000), reason: 'Should NOT overdeduct past target');
    });

    test('EC-03: Perubahan Durasi Siklus ke 23 Hari atau 30 Hari', () {
      // 1. Cycle 30 days -> 100% cut
      final pockets30 = [
        const PocketModel(
          id: 'p-30',
          name: 'Target 300k',
          icon: 'target',
          behaviorType: 'FIXED_COMMITMENT',
          targetAmount: 300000,
          allocatedAmount: 0,
          allocationRule: 'AUTO_BY_CYCLE',
        ),
      ];

      final cuts30 = engine.calculateObligationCuts(
        pockets: pockets30,
        cycleDurationDays: 30,
      );
      expect(cuts30.first.allocatedAmount, equals(300000), reason: '30-day cycle takes 100%');

      // 2. Cycle 23 days -> proportional (target * 23) ~/ 30
      final pockets23 = [
        const PocketModel(
          id: 'p-23',
          name: 'Target 300k',
          icon: 'target',
          behaviorType: 'FIXED_COMMITMENT',
          targetAmount: 300000,
          allocatedAmount: 0,
          allocationRule: 'AUTO_BY_CYCLE',
        ),
      ];

      final cuts23 = engine.calculateObligationCuts(
        pockets: pockets23,
        cycleDurationDays: 23,
      );
      // (300000 * 23) ~/ 30 = 6900000 ~/ 30 = 230000
      expect(cuts23.first.allocatedAmount, equals(230000), reason: '23-day proportional cut using integer division');
    });

    test('EC-04: Pemasukan Masuk Lebih Cepat atau Telat dari Jadwal', () {
      final t0 = DateTime(2026, 11, 1).millisecondsSinceEpoch;
      const durationDays = 14;

      // Pemasukan baru masuk di hari ke-10 (lebih cepat 4 hari)
      final earlyTimestamp = t0 + (10 * 86400000);
      final earlyCycle = engine.calculateCycleDatesOnPrimaryIncome(
        transactionTimestamp: earlyTimestamp,
        cycleDurationDays: durationDays,
        triggerMode: 'EVENT_DRIVEN',
      );

      expect(earlyCycle.start, equals(earlyTimestamp));
      expect(earlyCycle.end, equals(earlyTimestamp + (durationDays * 86400000)));

      // Pemasukan baru masuk di hari ke-18 (telat 4 hari)
      final lateTimestamp = t0 + (18 * 86400000);
      final lateCycle = engine.calculateCycleDatesOnPrimaryIncome(
        transactionTimestamp: lateTimestamp,
        cycleDurationDays: durationDays,
        triggerMode: 'EVENT_DRIVEN',
      );

      expect(lateCycle.start, equals(lateTimestamp));
      expect(lateCycle.end, equals(lateTimestamp + (durationDays * 86400000)));
    });

    test('EC-05: Penambahan Custom Pocket Mendadak Hingga Defisit', () {
      final accounts = [
        const AccountModel(
          id: 'acc-1',
          name: 'Bank Jago',
          type: 'LIQUID',
          balance: 100000,
        ),
      ];

      // User creates new Pocket Servis Laptop with allocated 150000
      final pockets = [
        const PocketModel(
          id: 'pocket-servis',
          name: 'Servis Laptop',
          icon: 'laptop',
          behaviorType: 'FIXED_COMMITMENT',
          targetAmount: 150000,
          allocatedAmount: 150000,
          allocationRule: 'AUTO_BY_CYCLE',
        ),
      ];

      final safeToSpend = engine.calculateMainSafeToSpend(
        accounts: accounts,
        pockets: pockets,
      );

      expect(safeToSpend, equals(-50000), reason: 'Must show negative deficit honestly, never clamped to 0');

      final dailyLimit = engine.calculateDailySpendingLimit(
        mainSafeToSpend: safeToSpend,
        remainingDays: 10,
      );

      expect(dailyLimit, equals(0), reason: 'Daily limit must be 0 when safe-to-spend is negative');
    });

    test('EC-06: Pengeluaran dari Pocket Wajib Tidak Memotong Main Pocket', () {
      final accounts = [
        const AccountModel(
          id: 'acc-jago',
          name: 'Bank Jago',
          type: 'LIQUID',
          balance: 500000,
        ),
      ];

      final pockets = [
        const PocketModel(
          id: 'pocket-kakak',
          name: 'Pocket Kakak',
          icon: 'family',
          behaviorType: 'FIXED_COMMITMENT',
          targetAmount: 200000,
          allocatedAmount: 200000,
          allocationRule: 'AUTO_BY_CYCLE',
        ),
      ];

      final initialSafeToSpend = engine.calculateMainSafeToSpend(
        accounts: accounts,
        pockets: pockets,
      );
      expect(initialSafeToSpend, equals(300000));

      // User spends 200000 with pocket_id = Pocket Kakak
      final expenseTx = const TransactionModel(
        id: 'tx-exp-kakak',
        type: 'EXPENSE',
        amount: 200000,
        accountId: 'acc-jago',
        pocketId: 'pocket-kakak',
        categoryId: 'cat-family',
        timestamp: 1700000000000,
      );

      final cycleSettings = CycleSettingsModel(
        id: 1,
        cycleDurationDays: 14,
        triggerMode: 'EVENT_DRIVEN',
        activeCycleStart: 1700000000000,
        activeCycleEnd: 1700000000000 + (14 * 86400000),
      );

      final result = engine.processTransaction(
        transaction: expenseTx,
        accounts: accounts,
        pockets: pockets,
        cycleSettings: cycleSettings,
        currentTimestamp: 1700000000000,
      );

      final updatedJago = result.accounts.firstWhere((a) => a.id == 'acc-jago');
      final updatedKakak = result.pockets.firstWhere((p) => p.id == 'pocket-kakak');

      expect(updatedJago.balance, equals(300000));
      expect(updatedKakak.allocatedAmount, equals(0));
      expect(result.mainSafeToSpend, equals(300000), reason: 'Safe-to-spend remains unchanged (impact Rp0)');
    });

    test('EC-07: Belanja PayLater Mengunci Dana Tunai', () {
      final accounts = [
        const AccountModel(
          id: 'acc-jago',
          name: 'Bank Jago',
          type: 'LIQUID',
          balance: 300000,
        ),
        const AccountModel(
          id: 'acc-paylater',
          name: 'Shopee PayLater',
          type: 'LIABILITY',
          balance: 0,
        ),
      ];

      final pockets = [
        const PocketModel(
          id: 'pocket-paylater',
          name: 'Cadangan PayLater',
          icon: 'credit_card',
          behaviorType: 'INSTALLMENT_RESERVE',
          targetAmount: 0,
          allocatedAmount: 0,
          allocationRule: 'AUTO_BY_CYCLE',
        ),
      ];

      final initialSafeToSpend = engine.calculateMainSafeToSpend(
        accounts: accounts,
        pockets: pockets,
      );
      expect(initialSafeToSpend, equals(300000));

      // User spends 120000 with Shopee PayLater
      final expenseTx = const TransactionModel(
        id: 'tx-paylater-buy',
        type: 'EXPENSE',
        amount: 120000,
        accountId: 'acc-paylater',
        categoryId: 'cat-shopping',
        timestamp: 1700000000000,
      );

      final cycleSettings = CycleSettingsModel(
        id: 1,
        cycleDurationDays: 14,
        triggerMode: 'EVENT_DRIVEN',
        activeCycleStart: 1700000000000,
        activeCycleEnd: 1700000000000 + (14 * 86400000),
      );

      final result = engine.processTransaction(
        transaction: expenseTx,
        accounts: accounts,
        pockets: pockets,
        cycleSettings: cycleSettings,
        currentTimestamp: 1700000000000,
      );

      final updatedShopee = result.accounts.firstWhere((a) => a.id == 'acc-paylater');
      final updatedPocket = result.pockets.firstWhere((p) => p.id == 'pocket-paylater');

      expect(updatedShopee.balance, equals(120000), reason: 'Liability balance increases');
      expect(updatedPocket.allocatedAmount, equals(120000), reason: 'Pocket PayLater locks 120000 cash');
      expect(result.mainSafeToSpend, equals(180000), reason: '300000 - 120000 = 180000');
    });

    test('EC-08: Sisa Hari = 0 / Lewat Batas Siklus', () {
      final activeCycleEnd = 1700000000000;
      final nowPast = activeCycleEnd + 1000; // Past cycle end

      final remainingDays = engine.calculateRemainingDays(
        activeCycleEnd: activeCycleEnd,
        nowTimestamp: nowPast,
      );

      expect(remainingDays, equals(1), reason: 'When now >= cycle_end, remainingDays must be 1 to prevent division by zero');

      final dailyLimit = engine.calculateDailySpendingLimit(
        mainSafeToSpend: 300000,
        remainingDays: remainingDays,
      );

      expect(dailyLimit, equals(300000), reason: 'Daily limit equals mainSafeToSpend without throwing');
    });
  });

  group('RecalculationEngine — Live Simulation & FIXED_DATE (Tiket 2.3)', () {
    late RecalculationEngine engine;

    setUp(() {
      engine = const RecalculationEngine();
    });

    test('simulateObligationCuts memfilter pocket aktif FIXED_COMMITMENT, SINKING_FUND, DEBT_PAYABLE, & INSTALLMENT_RESERVE bertarget > 0 (mengecualikan akrual murni target 0 & SPENDING_CAP)', () {
      final pockets = [
        const PocketModel(
          id: 'p-kakak',
          name: 'Kirim Kakak',
          icon: 'family_restroom',
          behaviorType: 'FIXED_COMMITMENT',
          targetAmount: 200000,
          allocatedAmount: 0,
          allocationRule: 'AUTO_BY_CYCLE',
          isActive: true,
        ),
        const PocketModel(
          id: 'p-servis',
          name: 'Servis Laptop',
          icon: 'build',
          behaviorType: 'SINKING_FUND',
          targetAmount: 300000,
          allocatedAmount: 250000,
          allocationRule: 'AUTO_BY_CYCLE',
          isActive: true,
        ),
        const PocketModel(
          id: 'p-paylater-accrual-only',
          name: 'Cadangan PayLater Akrual',
          icon: 'credit_card',
          behaviorType: 'INSTALLMENT_RESERVE',
          targetAmount: 0,
          allocatedAmount: 0,
          allocationRule: 'AUTO_BY_CYCLE',
          isActive: true,
        ),
        const PocketModel(
          id: 'p-cap',
          name: 'Batas Jajan',
          icon: 'wallet',
          behaviorType: 'SPENDING_CAP',
          targetAmount: 100000,
          allocatedAmount: 0,
          allocationRule: 'AUTO_BY_CYCLE',
          isActive: true,
        ),
        const PocketModel(
          id: 'p-inactive',
          name: 'Nonaktif',
          icon: 'savings',
          behaviorType: 'FIXED_COMMITMENT',
          targetAmount: 100000,
          allocatedAmount: 0,
          allocationRule: 'AUTO_BY_CYCLE',
          isActive: false,
        ),
      ];

      // 14 hari -> 50%
      final sim14 = engine.simulateObligationCuts(pockets: pockets, cycleDurationDays: 14);
      expect(sim14.length, equals(2));
      expect(sim14[0].pocket.id, equals('p-kakak'));
      expect(sim14[0].rawCut, equals(100000));
      expect(sim14[0].actualNextCut, equals(100000));
      expect(sim14[0].isCapped, isFalse);

      // p-servis: rawCut 150.000, tapi sisa target hanya 50.000 -> capped
      expect(sim14[1].pocket.id, equals('p-servis'));
      expect(sim14[1].rawCut, equals(150000));
      expect(sim14[1].actualNextCut, equals(50000));
      expect(sim14[1].isCapped, isTrue);

      // 23 hari -> (target * 23) ~/ 30
      final sim23 = engine.simulateObligationCuts(pockets: pockets, cycleDurationDays: 23);
      expect(sim23[0].rawCut, equals(153333), reason: '(200000 * 23) ~/ 30 = 153333');
      expect(sim23[1].rawCut, equals(230000), reason: '(300000 * 23) ~/ 30 = 230000');

      // 30 hari -> 100%
      final sim30 = engine.simulateObligationCuts(pockets: pockets, cycleDurationDays: 30);
      expect(sim30[0].rawCut, equals(200000));
      expect(sim30[1].rawCut, equals(300000));
    });

    test('FIXED_DATE edge-case: tanggal 31 pada Februari non-kabisat (2026) & kabisat (2028)', () {
      // 15 Feb 2026 (sebelum tanggal gajian Feb = 28 Feb 2026)
      final feb15NonLeap = DateTime(2026, 2, 15).millisecondsSinceEpoch;
      final boundsBefore = engine.calculateFixedDateCycleBounds(
        referenceTimestamp: feb15NonLeap,
        fixedDayOfMonth: 31,
      );
      expect(boundsBefore.start, equals(DateTime(2026, 1, 31).millisecondsSinceEpoch));
      expect(boundsBefore.end, equals(DateTime(2026, 2, 28).millisecondsSinceEpoch));

      // 28 Feb 2026 (tepat di tanggal gajian yang di-clamp dari 31 -> 28)
      final feb28NonLeap = DateTime(2026, 2, 28).millisecondsSinceEpoch;
      final boundsOnPayday = engine.calculateFixedDateCycleBounds(
        referenceTimestamp: feb28NonLeap,
        fixedDayOfMonth: 31,
      );
      expect(boundsOnPayday.start, equals(DateTime(2026, 2, 28).millisecondsSinceEpoch));
      expect(boundsOnPayday.end, equals(DateTime(2026, 3, 31).millisecondsSinceEpoch));

      // 15 Feb 2028 (tahun kabisat -> 29 Feb 2028)
      final feb15Leap = DateTime(2028, 2, 15).millisecondsSinceEpoch;
      final boundsLeapBefore = engine.calculateFixedDateCycleBounds(
        referenceTimestamp: feb15Leap,
        fixedDayOfMonth: 31,
      );
      expect(boundsLeapBefore.start, equals(DateTime(2028, 1, 31).millisecondsSinceEpoch));
      expect(boundsLeapBefore.end, equals(DateTime(2028, 2, 29).millisecondsSinceEpoch));

      // 29 Feb 2028 (tepat hari gajian di tahun kabisat)
      final feb29Leap = DateTime(2028, 2, 29).millisecondsSinceEpoch;
      final boundsLeapOnPayday = engine.calculateFixedDateCycleBounds(
        referenceTimestamp: feb29Leap,
        fixedDayOfMonth: 31,
      );
      expect(boundsLeapOnPayday.start, equals(DateTime(2028, 2, 29).millisecondsSinceEpoch));
      expect(boundsLeapOnPayday.end, equals(DateTime(2028, 3, 31).millisecondsSinceEpoch));
    });

    test('FIXED_DATE edge-case: tanggal 31 di bulan April (30 hari) & transisi lintas tahun', () {
      // April 2026 hanya punya 30 hari
      final apr30 = DateTime(2026, 4, 30).millisecondsSinceEpoch;
      final boundsApr = engine.calculateFixedDateCycleBounds(
        referenceTimestamp: apr30,
        fixedDayOfMonth: 31,
      );
      expect(boundsApr.start, equals(DateTime(2026, 4, 30).millisecondsSinceEpoch));
      expect(boundsApr.end, equals(DateTime(2026, 5, 31).millisecondsSinceEpoch));

      // Transisi Des 2026 -> Jan 2027 (fixedDayOfMonth = 25)
      final dec26 = DateTime(2026, 12, 26).millisecondsSinceEpoch;
      final boundsDec = engine.calculateFixedDateCycleBounds(
        referenceTimestamp: dec26,
        fixedDayOfMonth: 25,
      );
      expect(boundsDec.start, equals(DateTime(2026, 12, 25).millisecondsSinceEpoch));
      expect(boundsDec.end, equals(DateTime(2027, 1, 25).millisecondsSinceEpoch));

      // Transisi mundur Jan 2026 -> Des 2025
      final jan10 = DateTime(2026, 1, 10).millisecondsSinceEpoch;
      final boundsJan = engine.calculateFixedDateCycleBounds(
        referenceTimestamp: jan10,
        fixedDayOfMonth: 25,
      );
      expect(boundsJan.start, equals(DateTime(2025, 12, 25).millisecondsSinceEpoch));
      expect(boundsJan.end, equals(DateTime(2026, 1, 25).millisecondsSinceEpoch));
    });

    test('calculateCycleDatesOnPrimaryIncome mendukung mode FIXED_DATE', () {
      final feb15 = DateTime(2026, 2, 15).millisecondsSinceEpoch;
      final result = engine.calculateCycleDatesOnPrimaryIncome(
        transactionTimestamp: feb15,
        cycleDurationDays: 30,
        triggerMode: 'FIXED_DATE',
        fixedDayOfMonth: 31,
      );
      expect(result.start, equals(DateTime(2026, 1, 31).millisecondsSinceEpoch));
      expect(result.end, equals(DateTime(2026, 2, 28).millisecondsSinceEpoch));
    });
  });

  group('RecalculationEngine — Debt Payable & Friend Receivable (Tiket 3.5)', () {
    late RecalculationEngine engine;

    setUp(() {
      engine = const RecalculationEngine();
    });

    test('DEBT_RECEIVABLE tidak mengurangi Main_Safe_To_Spend (anti-double-deduction) dan tidak terpotong pemasukan utama', () {
      final accounts = [
        const AccountModel(
          id: 'acc-jago',
          name: 'Bank Jago',
          type: 'LIQUID',
          balance: 400000,
        ),
      ];

      final pockets = [
        const PocketModel(
          id: 'p-kakak',
          name: 'Kirim Kakak',
          icon: 'family_restroom',
          behaviorType: 'FIXED_COMMITMENT',
          targetAmount: 200000,
          allocatedAmount: 100000,
        ),
        const PocketModel(
          id: 'p-talangan',
          name: 'Piutang Andi',
          icon: 'wallet',
          behaviorType: 'DEBT_RECEIVABLE',
          targetAmount: 150000, // bahkan jika diisi > 0, tetap tidak boleh dipotong otomatis
          allocatedAmount: 80000,
        ),
      ];

      // Total locked hanya menghitung p-kakak (100.000), bukan p-talangan (80.000)
      expect(engine.calculateTotalLockedPockets(pockets), equals(100000));
      final safeToSpend = engine.calculateMainSafeToSpend(
        accounts: accounts,
        pockets: pockets,
      );
      expect(safeToSpend, equals(300000), reason: '400.000 - 100.000 = 300.000');

      final totalReceivables = engine.calculateTotalReceivables(pockets);
      expect(totalReceivables, equals(80000));

      final effectiveMain = engine.calculateEffectiveMainWithReceivables(
        accounts: accounts,
        pockets: pockets,
      );
      expect(effectiveMain, equals(380000), reason: '300.000 + 80.000 = 380.000');

      // Saat pemasukan utama masuk, DEBT_RECEIVABLE tidak ikut terpotong
      final updatedPockets = engine.calculateObligationCuts(
        pockets: pockets,
        cycleDurationDays: 14,
      );
      final updatedKakak = updatedPockets.firstWhere((p) => p.id == 'p-kakak');
      final updatedTalangan = updatedPockets.firstWhere((p) => p.id == 'p-talangan');
      expect(updatedKakak.allocatedAmount, equals(200000));
      expect(updatedTalangan.allocatedAmount, equals(80000), reason: 'DEBT_RECEIVABLE tidak boleh dipotong otomatis');

      // simulateObligationCuts juga mengecualikan DEBT_RECEIVABLE
      final sims = engine.simulateObligationCuts(
        pockets: pockets,
        cycleDurationDays: 14,
      );
      expect(sims.any((s) => s.pocket.id == 'p-talangan'), isFalse);
    });

    test('Alur lengkap Nalangin Teman (EXPENSE) & Teman Bayar Hutang sebagian, lunas, dan berlebih (INCOME tanpa reset siklus)', () {
      final t0 = DateTime(2026, 11, 1).millisecondsSinceEpoch;
      var cycleSettings = CycleSettingsModel(
        id: 1,
        cycleDurationDays: 14,
        triggerMode: 'EVENT_DRIVEN',
        activeCycleStart: t0,
        activeCycleEnd: t0 + (14 * 86400000),
      );

      var accounts = [
        const AccountModel(
          id: 'acc-jago',
          name: 'Bank Jago',
          type: 'LIQUID',
          balance: 500000,
        ),
      ];

      var pockets = [
        const PocketModel(
          id: 'p-kakak',
          name: 'Kirim Kakak',
          icon: 'family_restroom',
          behaviorType: 'FIXED_COMMITMENT',
          targetAmount: 200000,
          allocatedAmount: 0,
        ),
        const PocketModel(
          id: 'p-andi',
          name: 'Talangan Andi',
          icon: 'wallet',
          behaviorType: 'DEBT_RECEIVABLE',
          targetAmount: 0,
          allocatedAmount: 0,
        ),
      ];

      // 1. Nalangin Andi Rp 120.000 (EXPENSE dari Bank Jago ke pocket DEBT_RECEIVABLE)
      final txNalangin = TransactionModel(
        id: 'tx-nalangin-1',
        type: 'EXPENSE',
        amount: 120000,
        accountId: 'acc-jago',
        pocketId: 'p-andi',
        categoryId: 'cat-makan',
        timestamp: t0 + 3600000,
      );

      var res = engine.applyTransaction(
        transaction: txNalangin,
        accounts: accounts,
        pockets: pockets,
        cycleSettings: cycleSettings,
        currentTimestamp: txNalangin.timestamp,
      );

      expect(res.accounts.first.balance, equals(380000), reason: 'Uang fisik keluar Rp 120.000');
      expect(
        res.pockets.firstWhere((p) => p.id == 'p-andi').allocatedAmount,
        equals(120000),
        reason: 'Piutang Andi naik Rp 120.000',
      );
      expect(res.mainSafeToSpend, equals(380000), reason: 'Main_Safe_To_Spend jujur mengikuti kas tersisa');
      expect(res.totalReceivables, equals(120000));
      expect(
        res.effectiveMainWithReceivables,
        equals(500000),
        reason: 'Total hak uang (EffectiveMain) tetap utuh Rp 500.000',
      );

      // 2. Andi bayar sebagian Rp 50.000 (INCOME dengan pocketId = p-andi; walau isPrimaryIncome=true dikirim, wajib dipaksa false)
      final txBayarSebagian = TransactionModel(
        id: 'tx-repay-1',
        type: 'INCOME',
        amount: 50000,
        accountId: 'acc-jago',
        pocketId: 'p-andi',
        categoryId: 'cat-gaji',
        isPrimaryIncome: true, // Harus diabaikan/dipaksa false karena pelunasan DEBT_RECEIVABLE
        timestamp: t0 + (3 * 86400000),
      );

      res = engine.processTransaction(
        transaction: txBayarSebagian,
        accounts: res.accounts,
        pockets: res.pockets,
        cycleSettings: res.cycleSettings,
        currentTimestamp: txBayarSebagian.timestamp,
      );

      expect(res.accounts.first.balance, equals(430000));
      expect(res.pockets.firstWhere((p) => p.id == 'p-andi').allocatedAmount, equals(70000));
      expect(res.pockets.firstWhere((p) => p.id == 'p-kakak').allocatedAmount, equals(0), reason: 'Tidak boleh memotong pocket kewajiban');
      expect(res.cycleSettings.activeCycleStart, equals(t0), reason: 'Siklus tidak boleh reset saat pelunasan piutang');
      expect(res.mainSafeToSpend, equals(430000));
      expect(res.effectiveMainWithReceivables, equals(500000));

      // 3. Andi bayar lunas / berlebih Rp 80.000 (sisa piutang 70.000 -> di-clamp ke 0)
      final txBayarLunas = TransactionModel(
        id: 'tx-repay-2',
        type: 'INCOME',
        amount: 80000,
        accountId: 'acc-jago',
        pocketId: 'p-andi',
        categoryId: 'cat-gaji',
        isPrimaryIncome: false,
        timestamp: t0 + (4 * 86400000),
      );

      res = engine.processTransaction(
        transaction: txBayarLunas,
        accounts: res.accounts,
        pockets: res.pockets,
        cycleSettings: res.cycleSettings,
        currentTimestamp: txBayarLunas.timestamp,
      );

      expect(res.accounts.first.balance, equals(510000));
      expect(res.pockets.firstWhere((p) => p.id == 'p-andi').allocatedAmount, equals(0), reason: 'Sisa piutang minimal 0');
      expect(res.mainSafeToSpend, equals(510000));
      expect(res.totalReceivables, equals(0));
      expect(res.effectiveMainWithReceivables, equals(510000));
    });

    test('Alur lengkap DEBT_PAYABLE: kunci penuh (termasuk defisit), cicil via pemasukan utama, dan bayar sebagian/lunas tanpa over-deduct', () {
      final t0 = DateTime(2026, 11, 1).millisecondsSinceEpoch;
      final cycleSettings = CycleSettingsModel(
        id: 1,
        cycleDurationDays: 14,
        triggerMode: 'EVENT_DRIVEN',
        activeCycleStart: t0,
        activeCycleEnd: t0 + (14 * 86400000),
      );

      // A. Kunci penuh yang melebihi saldo menyebabkan defisit jujur
      final deficitAccounts = [
        const AccountModel(
          id: 'acc-jago',
          name: 'Bank Jago',
          type: 'LIQUID',
          balance: 100000,
        ),
      ];
      final lockedDebtPocket = [
        const PocketModel(
          id: 'p-hutang-budi',
          name: 'Hutang Budi',
          icon: 'wallet',
          behaviorType: 'DEBT_PAYABLE',
          targetAmount: 150000,
          allocatedAmount: 150000,
        ),
      ];
      expect(
        engine.calculateMainSafeToSpend(
          accounts: deficitAccounts,
          pockets: lockedDebtPocket,
        ),
        equals(-50000),
      );

      // B. Cicil via pemasukan utama + bayar sebagian + pemasukan berikutnya tidak over-deduct
      var accounts = [
        const AccountModel(
          id: 'acc-jago',
          name: 'Bank Jago',
          type: 'LIQUID',
          balance: 0,
        ),
      ];
      var pockets = [
        const PocketModel(
          id: 'p-hutang',
          name: 'Hutang Kos',
          icon: 'home',
          behaviorType: 'DEBT_PAYABLE',
          targetAmount: 200000,
          allocatedAmount: 0,
          allocationRule: 'AUTO_BY_CYCLE',
        ),
      ];

      // Pastikan DEBT_PAYABLE masuk dalam simulateObligationCuts
      final sims = engine.simulateObligationCuts(
        pockets: pockets,
        cycleDurationDays: 14,
      );
      expect(sims.length, equals(1));
      expect(sims.first.pocket.id, equals('p-hutang'));
      expect(sims.first.rawCut, equals(100000));

      // 1. Pemasukan utama pertama Rp 500.000 (siklus 14 hari -> potong 50% = Rp 100.000)
      var res = engine.processTransaction(
        transaction: TransactionModel(
          id: 'tx-inc-1',
          type: 'INCOME',
          amount: 500000,
          accountId: 'acc-jago',
          categoryId: 'cat-gaji',
          isPrimaryIncome: true,
          timestamp: t0,
        ),
        accounts: accounts,
        pockets: pockets,
        cycleSettings: cycleSettings,
        currentTimestamp: t0,
      );

      var debtPocket = res.pockets.first;
      expect(debtPocket.allocatedAmount, equals(100000));
      expect(debtPocket.targetAmount, equals(200000));
      expect(res.mainSafeToSpend, equals(400000));

      // 2. Bayar hutang sebagian Rp 100.000 (EXPENSE dengan pocketId = p-hutang)
      // allocatedAmount: 100.000 -> 0, targetAmount (sisa hutang): 200.000 -> 100.000
      res = engine.processTransaction(
        transaction: TransactionModel(
          id: 'tx-pay-debt-1',
          type: 'EXPENSE',
          amount: 100000,
          accountId: 'acc-jago',
          pocketId: 'p-hutang',
          categoryId: 'cat-cicilan',
          timestamp: t0 + 86400000,
        ),
        accounts: res.accounts,
        pockets: res.pockets,
        cycleSettings: res.cycleSettings,
        currentTimestamp: t0 + 86400000,
      );

      debtPocket = res.pockets.first;
      expect(res.accounts.first.balance, equals(400000));
      expect(debtPocket.allocatedAmount, equals(0));
      expect(debtPocket.targetAmount, equals(100000), reason: 'Sisa hutang berkurang menjadi Rp 100.000');
      expect(res.mainSafeToSpend, equals(400000), reason: 'Main_Safe_To_Spend tidak terpotong lagi karena memakai dana terkunci');

      // 3. Pemasukan utama kedua Rp 500.000 (50% dari sisa target 100.000 = 50.000; atau pada siklus 30 hari max 100.000)
      res = engine.processTransaction(
        transaction: TransactionModel(
          id: 'tx-inc-2',
          type: 'INCOME',
          amount: 500000,
          accountId: 'acc-jago',
          categoryId: 'cat-gaji',
          isPrimaryIncome: true,
          timestamp: t0 + (14 * 86400000),
        ),
        accounts: res.accounts,
        pockets: res.pockets,
        cycleSettings: res.cycleSettings.copyWith(cycleDurationDays: 30),
        currentTimestamp: t0 + (14 * 86400000),
      );

      debtPocket = res.pockets.first;
      expect(
        debtPocket.allocatedAmount,
        equals(100000),
        reason: 'Hanya memotong sisa hutang Rp 100.000, tidak pernah memotong ulang Rp 100.000 yang sudah dibayar',
      );
      expect(debtPocket.targetAmount, equals(100000));

      // 4. Bayar lunas sisa Rp 100.000 -> allocatedAmount == 0, targetAmount == 0
      res = engine.processTransaction(
        transaction: TransactionModel(
          id: 'tx-pay-debt-2',
          type: 'EXPENSE',
          amount: 100000,
          accountId: 'acc-jago',
          pocketId: 'p-hutang',
          categoryId: 'cat-cicilan',
          timestamp: t0 + (15 * 86400000),
        ),
        accounts: res.accounts,
        pockets: res.pockets,
        cycleSettings: res.cycleSettings,
        currentTimestamp: t0 + (15 * 86400000),
      );

      debtPocket = res.pockets.first;
      expect(debtPocket.allocatedAmount, equals(0));
      expect(debtPocket.targetAmount, equals(0));

      // 5. Pemasukan utama ketiga -> potongan Rp 0 karena targetAmount sudah 0
      res = engine.processTransaction(
        transaction: TransactionModel(
          id: 'tx-inc-3',
          type: 'INCOME',
          amount: 500000,
          accountId: 'acc-jago',
          categoryId: 'cat-gaji',
          isPrimaryIncome: true,
          timestamp: t0 + (30 * 86400000),
        ),
        accounts: res.accounts,
        pockets: res.pockets,
        cycleSettings: res.cycleSettings,
        currentTimestamp: t0 + (30 * 86400000),
      );

      debtPocket = res.pockets.first;
      expect(debtPocket.allocatedAmount, equals(0));
      expect(debtPocket.targetAmount, equals(0));
    });
  });

  group('RecalculationEngine — Pocket Billing Periods & Editable Cycle Start (Schema v3)', () {
    late RecalculationEngine engine;

    setUp(() {
      engine = const RecalculationEngine();
    });

    test('billingPeriodToDays mengonversi DAY, WEEK, MONTH, dan YEAR secara murni int', () {
      expect(engine.billingPeriodToDays(1, 'DAY'), equals(1));
      expect(engine.billingPeriodToDays(5, 'DAY'), equals(5));
      expect(engine.billingPeriodToDays(1, 'WEEK'), equals(7));
      expect(engine.billingPeriodToDays(2, 'WEEK'), equals(14));
      expect(engine.billingPeriodToDays(1, 'MONTH'), equals(30));
      expect(engine.billingPeriodToDays(3, 'MONTH'), equals(90));
      expect(engine.billingPeriodToDays(1, 'YEAR'), equals(365));
      expect(engine.billingPeriodToDays(2, 'YEAR'), equals(730));
    });

    test(
      'Sabun 30.000 (1 Bulan) & PayLater 50.000 (INSTALLMENT_RESERVE, 1 Bulan) di siklus 14 hari memotong persis 15.000 & 25.000',
      () {
        const pockets = [
          PocketModel(
            id: 'p-sabun',
            name: 'Sabun & Kebutuhan',
            icon: 'shopping_bag',
            behaviorType: PocketModel.behaviorFixedCommitment,
            targetAmount: 30000,
            allocatedAmount: 0,
            allocationRule: 'AUTO_BY_CYCLE',
            billingPeriodValue: 1,
            billingPeriodUnit: PocketModel.periodUnitMonth,
            isRecurring: true,
          ),
          PocketModel(
            id: 'p-paylater-monthly',
            name: 'Cicilan PayLater Bulanan',
            icon: 'credit_card',
            behaviorType: PocketModel.behaviorInstallmentReserve,
            targetAmount: 50000,
            allocatedAmount: 0,
            allocationRule: 'AUTO_BY_CYCLE',
            billingPeriodValue: 1,
            billingPeriodUnit: PocketModel.periodUnitMonth,
            isRecurring: true,
          ),
          PocketModel(
            id: 'p-paylater-zero-target',
            name: 'Cadangan PayLater Akrual Murni',
            icon: 'credit_card',
            behaviorType: PocketModel.behaviorInstallmentReserve,
            targetAmount: 0,
            allocatedAmount: 40000,
            allocationRule: 'AUTO_BY_CYCLE',
          ),
        ];

        final updated = engine.calculateObligationCuts(
          pockets: pockets,
          cycleDurationDays: 14,
        );
        expect(
          updated.firstWhere((p) => p.id == 'p-sabun').allocatedAmount,
          equals(15000),
        );
        expect(
          updated
              .firstWhere((p) => p.id == 'p-paylater-monthly')
              .allocatedAmount,
          equals(25000),
        );
        expect(
          updated
              .firstWhere((p) => p.id == 'p-paylater-zero-target')
              .allocatedAmount,
          equals(40000),
          reason: 'Pocket akrual murni targetAmount == 0 tidak ikut dipotong',
        );

        final sims = engine.simulateObligationCuts(
          pockets: pockets,
          cycleDurationDays: 14,
        );
        expect(sims.length, equals(2));
        expect(sims[0].rawCut, equals(15000));
        expect(sims[1].rawCut, equals(25000));
      },
    );

    test(
      'Tagihan tahunan 1.200.000 (1 YEAR = 365 hari), tagihan mingguan (1 WEEK = 7 hari), & BigInt anti-overflow',
      () {
        const annualPocket = PocketModel(
          id: 'p-pajak-tahunan',
          name: 'Pajak Motor Tahunan',
          icon: 'build',
          behaviorType: PocketModel.behaviorSinkingFund,
          targetAmount: 1200000,
          allocatedAmount: 0,
          allocationRule: 'AUTO_BY_CYCLE',
          billingPeriodValue: 1,
          billingPeriodUnit: PocketModel.periodUnitYear,
        );
        const weeklyPocket = PocketModel(
          id: 'p-bensin-mingguan',
          name: 'Bensin Mingguan',
          icon: 'wallet',
          behaviorType: PocketModel.behaviorFixedCommitment,
          targetAmount: 70000,
          allocatedAmount: 0,
          allocationRule: 'AUTO_BY_CYCLE',
          billingPeriodValue: 1,
          billingPeriodUnit: PocketModel.periodUnitWeek,
        );
        const largePocket = PocketModel(
          id: 'p-besar',
          name: 'Dana Besar Anti Overflow',
          icon: 'savings',
          behaviorType: PocketModel.behaviorSinkingFund,
          targetAmount: 500000000000, // Rp 500 Miliar
          allocatedAmount: 0,
          allocationRule: 'AUTO_BY_CYCLE',
          billingPeriodValue: 1,
          billingPeriodUnit: PocketModel.periodUnitYear,
        );

        // Siklus 14 hari:
        // - Tahunan: (1.200.000 * 14) ~/ 365 = 46.027
        // - Mingguan (periodDays 7 <= cycle 14): 100% = 70.000
        // - Besar: (500.000.000.000 * 14) ~/ 365 = 19.178.082.191
        final cuts14 = engine.calculateObligationCuts(
          pockets: const [annualPocket, weeklyPocket, largePocket],
          cycleDurationDays: 14,
        );
        expect(cuts14[0].allocatedAmount, equals(46027));
        expect(cuts14[1].allocatedAmount, equals(70000));
        expect(cuts14[2].allocatedAmount, equals(19178082191));

        // Siklus 30 hari untuk tahunan: (1.200.000 * 30) ~/ 365 = 98.630
        final cuts30 = engine.calculateObligationCuts(
          pockets: const [annualPocket],
          cycleDurationDays: 30,
        );
        expect(cuts30[0].allocatedAmount, equals(98630));
      },
    );

    test(
      'calculateCycleBoundsForSettings mendukung newActiveCycleStart mundur 2–3 hari dan mempertahankan start lama bila null',
      () {
        final now = DateTime(2026, 11, 22).millisecondsSinceEpoch;
        final initialStart = now - (5 * 86400000);
        final currentSettings = CycleSettingsModel(
          id: 1,
          cycleDurationDays: 14,
          triggerMode: 'EVENT_DRIVEN',
          activeCycleStart: initialStart,
          activeCycleEnd: initialStart + (14 * 86400000),
        );

        // 1. Tanpa mengubah tanggal mulai (newActiveCycleStart == null) -> start lama tetap utuh
        final preserved = engine.calculateCycleBoundsForSettings(
          currentSettings: currentSettings,
          newCycleDurationDays: 30,
          newTriggerMode: 'EVENT_DRIVEN',
          referenceTimestamp: now,
        );
        expect(preserved.start, equals(initialStart));
        expect(preserved.end, equals(initialStart + (30 * 86400000)));

        // 2. Mengubah tanggal mulai mundur 3 hari dari hari ini
        final threeDaysAgo = now - (3 * 86400000);
        final shifted = engine.calculateCycleBoundsForSettings(
          currentSettings: currentSettings,
          newCycleDurationDays: 14,
          newTriggerMode: 'EVENT_DRIVEN',
          newActiveCycleStart: threeDaysAgo,
          referenceTimestamp: now,
        );
        expect(shifted.start, equals(threeDaysAgo));
        expect(shifted.end, equals(threeDaysAgo + (14 * 86400000)));
        expect(
          engine.calculateRemainingDays(
            activeCycleEnd: shifted.end,
            nowTimestamp: now,
          ),
          equals(11),
        );
      },
    );
  });

  group('RecalculationEngine — Predikat Tunggal SPENDING_CAP (Tiket 5.1)', () {
    const engine = RecalculationEngine();

    test(
      'isEligibleForAutomaticObligationCut sinkron 100% antara calculateObligationCuts, processTransaction, dan simulateObligationCuts',
      () {
        const fixedActive = PocketModel(
          id: 'p_fixed',
          name: 'Kirim Kakak',
          icon: 'family_restroom',
          behaviorType: PocketModel.behaviorFixedCommitment,
          targetAmount: 200000,
          allocatedAmount: 0,
          allocationRule: 'AUTO_BY_CYCLE',
          isActive: true,
        );
        const sinkingActive = PocketModel(
          id: 'p_sinking',
          name: 'Servis',
          icon: 'build',
          behaviorType: PocketModel.behaviorSinkingFund,
          targetAmount: 300000,
          allocatedAmount: 0,
          allocationRule: 'AUTO_BY_CYCLE',
          isActive: true,
        );
        const debtPayableActive = PocketModel(
          id: 'p_debt',
          name: 'Hutangku',
          icon: 'handshake',
          behaviorType: PocketModel.behaviorDebtPayable,
          targetAmount: 400000,
          allocatedAmount: 0,
          allocationRule: 'AUTO_BY_CYCLE',
          isActive: true,
        );
        const installmentWithTarget = PocketModel(
          id: 'p_inst_target',
          name: 'Cicilan HP',
          icon: 'credit_card',
          behaviorType: PocketModel.behaviorInstallmentReserve,
          targetAmount: 100000,
          allocatedAmount: 0,
          allocationRule: 'AUTO_BY_CYCLE',
          isActive: true,
        );
        const installmentAccrualOnly = PocketModel(
          id: 'p_inst_zero',
          name: 'Cadangan PayLater',
          icon: 'credit_card',
          behaviorType: PocketModel.behaviorInstallmentReserve,
          targetAmount: 0,
          allocatedAmount: 0,
          allocationRule: 'FIXED_PER_INCOME',
          customSplitValue: 50000,
          isActive: true,
        );
        const spendingCapAuto = PocketModel(
          id: 'p_cap_auto',
          name: 'Batas Jajan Auto',
          icon: 'wallet',
          behaviorType: PocketModel.behaviorSpendingCap,
          targetAmount: 200000,
          allocatedAmount: 0,
          allocationRule: 'AUTO_BY_CYCLE',
          isActive: true,
        );
        const spendingCapFixed = PocketModel(
          id: 'p_cap_fixed',
          name: 'Batas Jajan Tetap',
          icon: 'wallet',
          behaviorType: PocketModel.behaviorSpendingCap,
          targetAmount: 200000,
          allocatedAmount: 25000,
          allocationRule: 'FIXED_PER_INCOME',
          customSplitValue: 50000,
          isActive: true,
        );
        const receivableActive = PocketModel(
          id: 'p_receivable',
          name: 'Piutang Teman',
          icon: 'handshake',
          behaviorType: PocketModel.behaviorDebtReceivable,
          targetAmount: 0,
          allocatedAmount: 50000,
          isActive: true,
        );
        const inactiveFixed = PocketModel(
          id: 'p_inactive',
          name: 'Arsip',
          icon: 'savings',
          behaviorType: PocketModel.behaviorFixedCommitment,
          targetAmount: 200000,
          allocatedAmount: 0,
          isActive: false,
        );

        expect(engine.isEligibleForAutomaticObligationCut(fixedActive), isTrue);
        expect(engine.isEligibleForAutomaticObligationCut(sinkingActive), isTrue);
        expect(engine.isEligibleForAutomaticObligationCut(debtPayableActive), isTrue);
        expect(engine.isEligibleForAutomaticObligationCut(installmentWithTarget), isTrue);
        expect(engine.isEligibleForAutomaticObligationCut(installmentAccrualOnly), isFalse);
        expect(engine.isEligibleForAutomaticObligationCut(spendingCapAuto), isFalse);
        expect(engine.isEligibleForAutomaticObligationCut(spendingCapFixed), isFalse);
        expect(engine.isEligibleForAutomaticObligationCut(receivableActive), isFalse);
        expect(engine.isEligibleForAutomaticObligationCut(inactiveFixed), isFalse);

        const allPockets = [
          fixedActive,
          sinkingActive,
          debtPayableActive,
          installmentWithTarget,
          installmentAccrualOnly,
          spendingCapAuto,
          spendingCapFixed,
          receivableActive,
          inactiveFixed,
        ];

        // 1. simulateObligationCuts hanya mengembalikan 4 pocket eligible
        final sims = engine.simulateObligationCuts(
          pockets: allPockets,
          cycleDurationDays: 14,
        );
        expect(
          sims.map((s) => s.pocket.id).toList(),
          equals(['p_fixed', 'p_sinking', 'p_debt', 'p_inst_target']),
        );

        // 2. calculateObligationCuts tidak memotong SPENDING_CAP, DEBT_RECEIVABLE, akrual murni, maupun nonaktif
        final cutResult = engine.calculateObligationCuts(
          pockets: allPockets,
          cycleDurationDays: 14,
        );
        final byId = {for (final p in cutResult) p.id: p};
        expect(byId['p_fixed']!.allocatedAmount, equals(100000));
        expect(byId['p_sinking']!.allocatedAmount, equals(150000));
        expect(byId['p_debt']!.allocatedAmount, equals(200000));
        expect(byId['p_inst_target']!.allocatedAmount, equals(50000));
        expect(byId['p_inst_zero']!.allocatedAmount, equals(0));
        expect(byId['p_cap_auto']!.allocatedAmount, equals(0));
        expect(byId['p_cap_fixed']!.allocatedAmount, equals(25000));
        expect(byId['p_receivable']!.allocatedAmount, equals(50000));
        expect(byId['p_inactive']!.allocatedAmount, equals(0));

        // 3. processTransaction (pemasukan utama) juga tidak memotong SPENDING_CAP
        const now = 1700000000000;
        final txResult = engine.processTransaction(
          transaction: const TransactionModel(
            id: 'tx_primary',
            type: 'INCOME',
            amount: 1000000,
            accountId: 'acc_jago',
            categoryId: 'cat_gaji',
            isPrimaryIncome: true,
            timestamp: now,
          ),
          accounts: const [
            AccountModel(
              id: 'acc_jago',
              name: 'Bank Jago',
              type: 'LIQUID',
              balance: 0,
              isDefaultPayment: true,
            ),
          ],
          pockets: const [fixedActive, spendingCapAuto, spendingCapFixed],
          cycleSettings: const CycleSettingsModel(
            id: 1,
            cycleDurationDays: 14,
            triggerMode: 'EVENT_DRIVEN',
            activeCycleStart: now,
            activeCycleEnd: now + (14 * 86400000),
          ),
          currentTimestamp: now,
        );
        final txPocketsById = {for (final p in txResult.pockets) p.id: p};
        expect(txPocketsById['p_fixed']!.allocatedAmount, equals(100000));
        expect(txPocketsById['p_cap_auto']!.allocatedAmount, equals(0));
        expect(txPocketsById['p_cap_fixed']!.allocatedAmount, equals(25000));
        // Main Safe-to-Spend = 1.000.000 - (100.000 + 0 + 25.000) = 875.000
        expect(txResult.mainSafeToSpend, equals(875000));
      },
    );
  });
}
