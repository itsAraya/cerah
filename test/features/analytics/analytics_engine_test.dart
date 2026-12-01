import 'package:cerah/core/models/account_model.dart';
import 'package:cerah/core/models/category_model.dart';
import 'package:cerah/core/models/transaction_model.dart';
import 'package:cerah/features/analytics/domain/analytics_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const engine = AnalyticsEngine();

  const categories = [
    CategoryModel(
      id: 'cat_makan',
      name: 'Makan & Jajan',
      type: 'EXPENSE',
      icon: 'restaurant',
    ),
    CategoryModel(
      id: 'cat_transport',
      name: 'Transport',
      type: 'EXPENSE',
      icon: 'commute',
    ),
    CategoryModel(
      id: 'cat_belanja',
      name: 'Belanja',
      type: 'EXPENSE',
      icon: 'shopping_bag',
    ),
    CategoryModel(
      id: 'cat_gaji',
      name: 'Gaji',
      type: 'INCOME',
      icon: 'payments',
    ),
    CategoryModel(
      id: 'cat_cicilan',
      name: 'Cicilan',
      type: 'EXPENSE',
      icon: 'receipt_long',
    ),
  ];

  group('AnalyticsEngine.formatPermille & formatCompactRupiahAxis', () {
    test('formatPermille handles positive, zero, and small negative (-5 -> -0,5%) accurately', () {
      expect(AnalyticsEngine.formatPermille(185), equals('+18,5%'));
      expect(
        AnalyticsEngine.formatPermille(185, showPlusSign: false),
        equals('18,5%'),
      );
      expect(AnalyticsEngine.formatPermille(0), equals('0,0%'));
      expect(AnalyticsEngine.formatPermille(-5), equals('-0,5%'));
      expect(
        AnalyticsEngine.formatPermille(-5, showPlusSign: false),
        equals('-0,5%'),
      );
      expect(AnalyticsEngine.formatPermille(-42), equals('-4,2%'));
    });

    test('formatCompactRupiahAxis formats integer Rupiah into compact Indonesian labels', () {
      expect(AnalyticsEngine.formatCompactRupiahAxis(0), equals('0'));
      expect(AnalyticsEngine.formatCompactRupiahAxis(500000), equals('500rb'));
      expect(AnalyticsEngine.formatCompactRupiahAxis(1500000), equals('1,5jt'));
      expect(AnalyticsEngine.formatCompactRupiahAxis(2000000), equals('2jt'));
      expect(
        AnalyticsEngine.formatCompactRupiahAxis(-200000),
        equals('-200rb'),
      );
      expect(
        AnalyticsEngine.formatCompactRupiahAxis(2500000000),
        equals('2,5M'),
      );
    });

    test('formatCompactRupiahAxis formats integer Rupiah into compact English labels (isEn: true)', () {
      expect(
        AnalyticsEngine.formatCompactRupiahAxis(0, isEn: true),
        equals('0'),
      );
      expect(
        AnalyticsEngine.formatCompactRupiahAxis(950, isEn: true),
        equals('950'),
      );
      expect(
        AnalyticsEngine.formatCompactRupiahAxis(500000, isEn: true),
        equals('500k'),
      );
      expect(
        AnalyticsEngine.formatCompactRupiahAxis(1500000, isEn: true),
        equals('1.5M'),
      );
      expect(
        AnalyticsEngine.formatCompactRupiahAxis(2000000, isEn: true),
        equals('2M'),
      );
      expect(
        AnalyticsEngine.formatCompactRupiahAxis(-200000, isEn: true),
        equals('-200k'),
      );
      expect(
        AnalyticsEngine.formatCompactRupiahAxis(2500000000, isEn: true),
        equals('2.5B'),
      );
      expect(
        AnalyticsEngine.formatCompactRupiahAxis(3000000000, isEn: true),
        equals('3B'),
      );
    });

    test('shortMonthLabel supports both Indonesian (default) and English month names', () {
      expect(AnalyticsEngine.shortMonthLabel(5), equals('Mei'));
      expect(AnalyticsEngine.shortMonthLabel(8), equals('Agu'));
      expect(AnalyticsEngine.shortMonthLabel(10), equals('Okt'));
      expect(AnalyticsEngine.shortMonthLabel(12), equals('Des'));

      expect(AnalyticsEngine.shortMonthLabel(5, isEn: true), equals('May'));
      expect(AnalyticsEngine.shortMonthLabel(8, isEn: true), equals('Aug'));
      expect(AnalyticsEngine.shortMonthLabel(10, isEn: true), equals('Oct'));
      expect(AnalyticsEngine.shortMonthLabel(12, isEn: true), equals('Dec'));
    });

    test('shouldShowCashflowBottomLabel uses backward stride for 12 months (1,3,5,7,9,11) without OktNov collision', () {
      final shownFor12 = [
        for (var i = 0; i < 12; i++)
          if (AnalyticsEngine.shouldShowCashflowBottomLabel(
            index: i,
            seriesLength: 12,
          ))
            i,
      ];
      expect(shownFor12, equals([1, 3, 5, 7, 9, 11]));

      final shownFor6 = [
        for (var i = 0; i < 6; i++)
          if (AnalyticsEngine.shouldShowCashflowBottomLabel(
            index: i,
            seriesLength: 6,
          ))
            i,
      ];
      expect(shownFor6, equals([0, 1, 2, 3, 4, 5]));

      expect(
        AnalyticsEngine.shouldShowCashflowBottomLabel(
          index: -1,
          seriesLength: 12,
        ),
        isFalse,
      );
      expect(
        AnalyticsEngine.shouldShowCashflowBottomLabel(
          index: 12,
          seriesLength: 12,
        ),
        isFalse,
      );
    });
  });

  group('AnalyticsEngine Net Worth & Cashflow Rules', () {
    test('calculates Net Worth as SUM(LIQUID) - SUM(LIABILITY)', () {
      const accounts = [
        AccountModel(
          id: 'acc_jago',
          name: 'Bank Jago',
          type: 'LIQUID',
          balance: 3000000,
        ),
        AccountModel(
          id: 'acc_gopay',
          name: 'GoPay',
          type: 'LIQUID',
          balance: 500000,
        ),
        AccountModel(
          id: 'acc_spaylater',
          name: 'Shopee PayLater',
          type: 'LIABILITY',
          balance: 800000,
        ),
      ];

      expect(engine.calculateTotalLiquidAssets(accounts), equals(3500000));
      expect(engine.calculateTotalLiabilityBalance(accounts), equals(800000));
      expect(engine.calculateCurrentNetWorth(accounts), equals(2700000));
    });

    test('excludes TRANSFER from monthly cashflow, category breakdowns, and projections', () {
      final now = DateTime(2026, 3, 20, 12, 0).millisecondsSinceEpoch;
      final janTx = DateTime(2026, 1, 15, 10, 0).millisecondsSinceEpoch;
      final febTx = DateTime(2026, 2, 10, 10, 0).millisecondsSinceEpoch;
      final marTx = DateTime(2026, 3, 5, 10, 0).millisecondsSinceEpoch;

      final transactions = [
        TransactionModel(
          id: 'tx_1',
          type: 'INCOME',
          amount: 4000000,
          accountId: 'acc_jago',
          categoryId: 'cat_gaji',
          timestamp: janTx,
        ),
        TransactionModel(
          id: 'tx_2',
          type: 'EXPENSE',
          amount: 1000000,
          accountId: 'acc_jago',
          categoryId: 'cat_makan',
          timestamp: janTx + 3600000,
        ),
        // TRANSFER besar antar dompet & pelunasan PayLater -> wajib diabaikan
        TransactionModel(
          id: 'tx_transfer_1',
          type: 'TRANSFER',
          amount: 2500000,
          accountId: 'acc_jago',
          categoryId: 'cat_cicilan',
          timestamp: febTx,
        ),
        TransactionModel(
          id: 'tx_3',
          type: 'EXPENSE',
          amount: 500000,
          accountId: 'acc_jago',
          categoryId: 'cat_transport',
          timestamp: marTx,
        ),
      ];

      final series = engine.calculateMonthlyCashflowSeries(
        transactions: transactions,
        nowTimestamp: now,
        monthsCount: 3,
      );

      expect(series.length, equals(3));
      // Jan: +4.000.000 - 1.000.000 = +3.000.000
      expect(series[0].label, equals('Jan'));
      expect(series[0].totalIncome, equals(4000000));
      expect(series[0].totalExpense, equals(1000000));
      expect(series[0].netCashflow, equals(3000000));

      // Feb: hanya ada TRANSFER -> income = 0, expense = 0, net = 0
      expect(series[1].label, equals('Feb'));
      expect(series[1].totalIncome, equals(0));
      expect(series[1].totalExpense, equals(0));
      expect(series[1].netCashflow, equals(0));

      // Mar: expense 500.000 -> net = -500.000
      expect(series[2].label, equals('Mar'));
      expect(series[2].totalIncome, equals(0));
      expect(series[2].totalExpense, equals(500000));
      expect(series[2].netCashflow, equals(-500000));

      // Category breakdown hanya menghitung EXPENSE (1.000.000 Makan + 500.000 Transport = 1.500.000)
      final breakdowns = engine.calculateCategoryBreakdowns(
        transactions: transactions,
        categories: categories,
      );
      expect(breakdowns.length, equals(2));
      expect(breakdowns[0].categoryId, equals('cat_makan'));
      expect(breakdowns[0].totalAmount, equals(1000000));
      expect(breakdowns[0].sharePermille, equals(666)); // (1000000 * 1000) ~/ 1500000
      expect(breakdowns[1].categoryId, equals('cat_transport'));
      expect(breakdowns[1].totalAmount, equals(500000));
      expect(breakdowns[1].sharePermille, equals(333));
    });

    test('renders consecutive calendar months across year boundary and returns empty breakdowns when totalExpenses == 0', () {
      final now = DateTime(2026, 2, 15, 12, 0).millisecondsSinceEpoch;
      final transactions = [
        TransactionModel(
          id: 'tx_income_only',
          type: 'INCOME',
          amount: 2000000,
          accountId: 'acc_jago',
          categoryId: 'cat_gaji',
          timestamp: now - 86400000,
        ),
      ];

      final series = engine.calculateMonthlyCashflowSeries(
        transactions: transactions,
        nowTimestamp: now,
        monthsCount: 4,
      );

      // Nov 2025, Des 2025, Jan 2026, Feb 2026
      expect(series.map((s) => (s.year, s.month, s.label)).toList(), equals([
        (2025, 11, 'Nov'),
        (2025, 12, 'Des'),
        (2026, 1, 'Jan'),
        (2026, 2, 'Feb'),
      ]));

      final breakdowns = engine.calculateCategoryBreakdowns(
        transactions: transactions,
        categories: categories,
      );
      expect(breakdowns, isEmpty);
    });
  });

  group('AnalyticsEngine Growth Projections & Edge Cases', () {
    test('projects 3, 6, 12, and 36 months accurately for 60-day history (isEarlyEstimate == false)', () {
      const now = 1700000000000;
      const sixtyDaysAgo = now - (60 * 86400000);

      // Total net selama 60 hari = +4.000.000 - 1.000.000 = +3.000.000
      // averageMonthlyNet = (3.000.000 * 30) ~/ 60 = +1.500.000 / bulan
      final transactions = [
        const TransactionModel(
          id: 'tx_1',
          type: 'INCOME',
          amount: 4000000,
          accountId: 'acc_jago',
          categoryId: 'cat_gaji',
          timestamp: sixtyDaysAgo,
        ),
        const TransactionModel(
          id: 'tx_2',
          type: 'EXPENSE',
          amount: 1000000,
          accountId: 'acc_jago',
          categoryId: 'cat_makan',
          timestamp: now - (10 * 86400000),
        ),
      ];

      final summary = engine.calculateGrowthProjections(
        currentNetWorth: 10000000,
        transactions: transactions,
        nowTimestamp: now,
      );

      expect(summary.activeDataDays, equals(60));
      expect(summary.isEarlyEstimate, isFalse);
      expect(summary.averageMonthlyNet, equals(1500000));
      expect(summary.monthsToBreakEven, isNull);

      // 3 Bulan: 10.000.000 + 4.500.000 = 14.500.000 (+45,0% -> 450 permille)
      final p3 = summary.horizons[3]!;
      expect(p3.projectedNetWorth, equals(14500000));
      expect(p3.growthPermille, equals(450));

      // 6 Bulan: 10.000.000 + 9.000.000 = 19.000.000 (+90,0% -> 900 permille)
      final p6 = summary.horizons[6]!;
      expect(p6.projectedNetWorth, equals(19000000));
      expect(p6.growthPermille, equals(900));

      // 12 Bulan (1 Tahun): 10.000.000 + 18.000.000 = 28.000.000 (+180,0% -> 1800 permille)
      final p12 = summary.horizons[12]!;
      expect(p12.projectedNetWorth, equals(28000000));
      expect(p12.growthPermille, equals(1800));

      // 36 Bulan (3 Tahun): 10.000.000 + 54.000.000 = 64.000.000 (+540,0% -> 5400 permille)
      final p36 = summary.horizons[36]!;
      expect(p36.projectedNetWorth, equals(64000000));
      expect(p36.growthPermille, equals(5400));
    });

    test('normalizes safely when data is < 30 days (isEarlyEstimate == true)', () {
      const now = 1700000000000;
      const fiveDaysAgo = now - (5 * 86400000);

      final transactions = [
        const TransactionModel(
          id: 'tx_gaji_awal',
          type: 'INCOME',
          amount: 2500000,
          accountId: 'acc_jago',
          categoryId: 'cat_gaji',
          timestamp: fiveDaysAgo,
        ),
        const TransactionModel(
          id: 'tx_jajan',
          type: 'EXPENSE',
          amount: 500000,
          accountId: 'acc_jago',
          categoryId: 'cat_makan',
          timestamp: now,
        ),
      ];

      final summary = engine.calculateGrowthProjections(
        currentNetWorth: 2000000,
        transactions: transactions,
        nowTimestamp: now,
      );

      expect(summary.activeDataDays, equals(5));
      expect(summary.isEarlyEstimate, isTrue);
      // effectiveDays = max(30, 5) = 30 -> averageMonthlyNet = 2.000.000 (tidak meledak 6x lipat)
      expect(summary.averageMonthlyNet, equals(2000000));
      expect(summary.horizons[3]!.projectedNetWorth, equals(8000000));
    });

    test('returns growthPermille == null when currentNetWorth == 0 (prevents DivisionByZero)', () {
      const now = 1700000000000;
      final transactions = [
        const TransactionModel(
          id: 'tx_1',
          type: 'INCOME',
          amount: 1000000,
          accountId: 'acc_jago',
          categoryId: 'cat_gaji',
          timestamp: now - (30 * 86400000),
        ),
      ];

      final summary = engine.calculateGrowthProjections(
        currentNetWorth: 0,
        transactions: transactions,
        nowTimestamp: now,
      );

      expect(summary.horizons[12]!.projectedNetWorth, equals(12000000));
      expect(summary.horizons[12]!.growthPermille, isNull);
      expect(summary.monthsToBreakEven, isNull);
    });

    test('returns growthPermille == null and calculates monthsToBreakEven when currentNetWorth < 0 and averageMonthlyNet > 0', () {
      const now = 1700000000000;
      final transactions = [
        const TransactionModel(
          id: 'tx_1',
          type: 'INCOME',
          amount: 1500000,
          accountId: 'acc_jago',
          categoryId: 'cat_gaji',
          timestamp: now - (30 * 86400000),
        ),
        const TransactionModel(
          id: 'tx_2',
          type: 'EXPENSE',
          amount: 500000,
          accountId: 'acc_jago',
          categoryId: 'cat_makan',
          timestamp: now,
        ),
      ];

      // currentNetWorth = -2.500.000, averageMonthlyNet = +1.000.000
      // monthsToBreakEven = ceil(2.500.000 / 1.000.000) = 3 bulan
      final summary = engine.calculateGrowthProjections(
        currentNetWorth: -2500000,
        transactions: transactions,
        nowTimestamp: now,
      );

      expect(summary.averageMonthlyNet, equals(1000000));
      expect(summary.monthsToBreakEven, equals(3));
      expect(summary.horizons[3]!.growthPermille, isNull);
      expect(summary.horizons[3]!.projectedNetWorth, equals(500000));
      expect(summary.horizons[3]!.monthsToBreakEven, equals(3));
    });

    test('handles empty database (0 transactions) gracefully', () {
      const now = 1700000000000;
      const accounts = [
        AccountModel(
          id: 'acc_jago',
          name: 'Bank Jago',
          type: 'LIQUID',
          balance: 0,
        ),
      ];

      final snapshot = engine.buildSnapshot(
        accounts: accounts,
        categories: categories,
        transactions: const [],
        nowTimestamp: now,
        monthsWindow: 6,
      );

      expect(snapshot.currentNetWorth, equals(0));
      expect(snapshot.periodTotalIncome, equals(0));
      expect(snapshot.periodTotalExpense, equals(0));
      expect(snapshot.periodNetCashflow, equals(0));
      expect(snapshot.periodSavingsRatePermille, isNull);
      expect(snapshot.monthlySeries.length, equals(6));
      expect(snapshot.categoryBreakdowns, isEmpty);
      expect(snapshot.averageMonthlyNet, equals(0));
      expect(snapshot.activeDataDays, equals(0));
      expect(snapshot.isEarlyEstimate, isTrue);
      expect(snapshot.hasCashflowHistory, isFalse);
    });
  });

  group('AnalyticsEngine Flexible Time Ranges, Auto-Granularity & Dynamic Horizons', () {
    test('auto-granularity resolves daily (<=14d), weekly (15..45d), and monthly (>45d) with TRANSFER excluded', () {
      final now = DateTime(2026, 11, 20, 12, 0).millisecondsSinceEpoch;
      final transactions = [
        TransactionModel(
          id: 'tx_in_1',
          type: 'INCOME',
          amount: 1000000,
          accountId: 'acc_jago',
          categoryId: 'cat_gaji',
          timestamp: DateTime(2026, 11, 10, 9, 0).millisecondsSinceEpoch,
        ),
        TransactionModel(
          id: 'tx_exp_1',
          type: 'EXPENSE',
          amount: 250000,
          accountId: 'acc_jago',
          categoryId: 'cat_makan',
          timestamp: DateTime(2026, 11, 18, 13, 0).millisecondsSinceEpoch,
        ),
        TransactionModel(
          id: 'tx_trf_ignore',
          type: 'TRANSFER',
          amount: 999999,
          accountId: 'acc_jago',
          categoryId: 'cat_cicilan',
          timestamp: DateTime(2026, 11, 18, 14, 0).millisecondsSinceEpoch,
        ),
      ];

      // 1. <= 14 hari -> Harian (10 Nov..19 Nov = 10 hari)
      final dailyStart = DateTime(2026, 11, 10).millisecondsSinceEpoch;
      final dailyEnd =
          DateTime(2026, 11, 19, 23, 59, 59, 999).millisecondsSinceEpoch;
      expect(
        AnalyticsEngine.resolveGranularityForRange(
          startTimestamp: dailyStart,
          endTimestamp: dailyEnd,
        ),
        CashflowGranularity.daily,
      );
      final dailySeries = engine.calculateCashflowSeriesForRange(
        transactions: transactions,
        startTimestamp: dailyStart,
        endTimestamp: dailyEnd,
        nowTimestamp: now,
      );
      expect(dailySeries.length, 10);
      expect(dailySeries.first.label, '10 Nov');
      expect(dailySeries.first.totalIncome, 1000000);
      expect(dailySeries[8].label, '18 Nov');
      expect(dailySeries[8].totalExpense, 250000);
      expect(dailySeries[8].totalIncome, 0);

      // 2. 15..45 hari (preset 1 Bln = 30 hari terakhir) -> Mingguan (Mgg 1..4 / W1..W4)
      final oneMonthBounds = engine.resolvePeriodBounds(
        query: const AnalyticsPeriodQuery.oneMonth(),
        nowTimestamp: now,
      );
      expect(
        AnalyticsEngine.resolveGranularityForRange(
          startTimestamp: oneMonthBounds.startMs,
          endTimestamp: oneMonthBounds.endMs,
        ),
        CashflowGranularity.weekly,
      );
      final weeklyId = engine.calculateCashflowSeriesForRange(
        transactions: transactions,
        startTimestamp: oneMonthBounds.startMs,
        endTimestamp: oneMonthBounds.endMs,
        nowTimestamp: now,
        isEn: false,
      );
      final weeklyEn = engine.calculateCashflowSeriesForRange(
        transactions: transactions,
        startTimestamp: oneMonthBounds.startMs,
        endTimestamp: oneMonthBounds.endMs,
        nowTimestamp: now,
        isEn: true,
      );
      expect(weeklyId.map((b) => b.label).toList(), ['Mgg 1', 'Mgg 2', 'Mgg 3', 'Mgg 4']);
      expect(weeklyEn.map((b) => b.label).toList(), ['W1', 'W2', 'W3', 'W4']);
      expect(
        weeklyId.fold<int>(0, (sum, b) => sum + b.totalIncome),
        1000000,
      );
      expect(
        weeklyId.fold<int>(0, (sum, b) => sum + b.totalExpense),
        250000,
      );

      // 3. > 45 hari -> Bulanan
      final threeMoBounds = engine.resolvePeriodBounds(
        query: const AnalyticsPeriodQuery.threeMonths(),
        nowTimestamp: now,
      );
      expect(
        AnalyticsEngine.resolveGranularityForRange(
          startTimestamp: threeMoBounds.startMs,
          endTimestamp: threeMoBounds.endMs,
        ),
        CashflowGranularity.monthly,
      );
    });

    test('buildSnapshotForPeriod handles Siklus Ini (currentCycle) and Kustom (custom) consistently across summary, chart, and categories', () {
      final now = DateTime(2026, 11, 20, 12, 0).millisecondsSinceEpoch;
      final cycleStart = DateTime(2026, 11, 10).millisecondsSinceEpoch;
      final cycleEnd =
          cycleStart + (14 * AnalyticsEngine.msPerDay); // 14 hari -> daily

      const accounts = [
        AccountModel(
          id: 'acc_jago',
          name: 'Bank Jago',
          type: 'LIQUID',
          balance: 2000000,
        ),
      ];
      final transactions = [
        // Di luar siklus aktif (Oktober)
        TransactionModel(
          id: 'tx_old_expense',
          type: 'EXPENSE',
          amount: 700000,
          accountId: 'acc_jago',
          categoryId: 'cat_transport',
          timestamp: DateTime(2026, 10, 20, 10, 0).millisecondsSinceEpoch,
        ),
        // Di dalam siklus aktif
        TransactionModel(
          id: 'tx_cycle_income',
          type: 'INCOME',
          amount: 1500000,
          accountId: 'acc_jago',
          categoryId: 'cat_gaji',
          timestamp: DateTime(2026, 11, 12, 10, 0).millisecondsSinceEpoch,
        ),
        TransactionModel(
          id: 'tx_cycle_expense',
          type: 'EXPENSE',
          amount: 300000,
          accountId: 'acc_jago',
          categoryId: 'cat_makan',
          timestamp: DateTime(2026, 11, 15, 10, 0).millisecondsSinceEpoch,
        ),
      ];

      final cycleSnap = engine.buildSnapshotForPeriod(
        accounts: accounts,
        categories: categories,
        transactions: transactions,
        nowTimestamp: now,
        periodQuery: const AnalyticsPeriodQuery.currentCycle(),
        activeCycleStartMs: cycleStart,
        activeCycleEndMs: cycleEnd,
      );

      expect(cycleSnap.cashflowGranularity, CashflowGranularity.daily);
      expect(cycleSnap.cashflowSeries.length, 14);
      expect(cycleSnap.periodTotalIncome, 1500000);
      expect(cycleSnap.periodTotalExpense, 300000);
      expect(cycleSnap.periodNetCashflow, 1200000);
      expect(cycleSnap.categoryBreakdowns.length, 1);
      expect(cycleSnap.categoryBreakdowns.first.categoryId, 'cat_makan');

      // Custom range Oktober saja
      final octSnap = engine.buildSnapshotForPeriod(
        accounts: accounts,
        categories: categories,
        transactions: transactions,
        nowTimestamp: now,
        periodQuery: AnalyticsPeriodQuery.custom(
          startMs: DateTime(2026, 10, 1).millisecondsSinceEpoch,
          endMs: DateTime(2026, 10, 31).millisecondsSinceEpoch,
        ),
      );
      expect(octSnap.cashflowGranularity, CashflowGranularity.weekly);
      expect(octSnap.periodTotalIncome, 0);
      expect(octSnap.periodTotalExpense, 700000);
      expect(octSnap.categoryBreakdowns.length, 1);
      expect(octSnap.categoryBreakdowns.first.categoryId, 'cat_transport');
    });

    test('calculateGrowthProjection supports any dynamic horizon 1..60 months (pure int) and clamps out-of-range inputs', () {
      final p1 = engine.calculateGrowthProjection(
        currentNetWorth: 2000000,
        averageMonthlyNet: 500000,
        horizonMonths: 1,
      );
      expect(p1.months, 1);
      expect(p1.projectedDelta, 500000);
      expect(p1.projectedNetWorth, 2500000);
      expect(p1.growthPermille, 250);

      final p18 = engine.calculateGrowthProjection(
        currentNetWorth: 2000000,
        averageMonthlyNet: 500000,
        horizonMonths: 18,
      );
      expect(p18.months, 18);
      expect(p18.projectedDelta, 9000000);
      expect(p18.projectedNetWorth, 11000000);
      expect(p18.growthPermille, 4500);

      final p60 = engine.calculateGrowthProjection(
        currentNetWorth: -3000000,
        averageMonthlyNet: 1000000,
        horizonMonths: 60,
      );
      expect(p60.months, 60);
      expect(p60.projectedNetWorth, 57000000);
      expect(p60.growthPermille, isNull);
      expect(p60.monthsToBreakEven, 3);

      // Clamp bounds: 0 -> 1, 99 -> 60
      expect(
        engine
            .calculateGrowthProjection(
              currentNetWorth: 1000000,
              averageMonthlyNet: 100000,
              horizonMonths: 0,
            )
            .months,
        1,
      );
      expect(
        engine
            .calculateGrowthProjection(
              currentNetWorth: 1000000,
              averageMonthlyNet: 100000,
              horizonMonths: 99,
            )
            .months,
        60,
      );
    });
  });
}
