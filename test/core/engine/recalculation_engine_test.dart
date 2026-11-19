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

    test('simulateObligationCuts hanya memfilter pocket aktif FIXED_COMMITMENT & SINKING_FUND', () {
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
          id: 'p-paylater',
          name: 'Cadangan PayLater',
          icon: 'credit_card',
          behaviorType: 'INSTALLMENT_RESERVE',
          targetAmount: 200000,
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
}
