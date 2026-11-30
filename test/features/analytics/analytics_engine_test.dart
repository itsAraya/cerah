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
}
