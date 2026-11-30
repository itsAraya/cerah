import 'dart:math';

import '../../../core/models/account_model.dart';
import '../../../core/models/category_model.dart';
import '../../../core/models/transaction_model.dart';

class MonthlyCashflowPoint {
  final int year;
  final int month; // 1..12
  final String label;
  final int totalIncome;
  final int totalExpense;

  const MonthlyCashflowPoint({
    required this.year,
    required this.month,
    required this.label,
    required this.totalIncome,
    required this.totalExpense,
  });

  int get netCashflow => totalIncome - totalExpense;

  int? get savingsRatePermille => totalIncome > 0
      ? ((totalIncome - totalExpense) * 1000) ~/ totalIncome
      : null;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MonthlyCashflowPoint &&
          runtimeType == other.runtimeType &&
          year == other.year &&
          month == other.month &&
          label == other.label &&
          totalIncome == other.totalIncome &&
          totalExpense == other.totalExpense;

  @override
  int get hashCode =>
      year.hashCode ^
      month.hashCode ^
      label.hashCode ^
      totalIncome.hashCode ^
      totalExpense.hashCode;
}

class CategoryExpenseBreakdown {
  final String categoryId;
  final String categoryName;
  final String categoryIcon;
  final int totalAmount;
  final int sharePermille;

  const CategoryExpenseBreakdown({
    required this.categoryId,
    required this.categoryName,
    required this.categoryIcon,
    required this.totalAmount,
    required this.sharePermille,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CategoryExpenseBreakdown &&
          runtimeType == other.runtimeType &&
          categoryId == other.categoryId &&
          categoryName == other.categoryName &&
          categoryIcon == other.categoryIcon &&
          totalAmount == other.totalAmount &&
          sharePermille == other.sharePermille;

  @override
  int get hashCode =>
      categoryId.hashCode ^
      categoryName.hashCode ^
      categoryIcon.hashCode ^
      totalAmount.hashCode ^
      sharePermille.hashCode;
}

class GrowthProjectionHorizon {
  final int months;
  final int currentNetWorth;
  final int averageMonthlyNet;
  final int projectedDelta;
  final int projectedNetWorth;
  final int? growthPermille;
  final int? monthsToBreakEven;

  const GrowthProjectionHorizon({
    required this.months,
    required this.currentNetWorth,
    required this.averageMonthlyNet,
    required this.projectedDelta,
    required this.projectedNetWorth,
    required this.growthPermille,
    required this.monthsToBreakEven,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GrowthProjectionHorizon &&
          runtimeType == other.runtimeType &&
          months == other.months &&
          currentNetWorth == other.currentNetWorth &&
          averageMonthlyNet == other.averageMonthlyNet &&
          projectedDelta == other.projectedDelta &&
          projectedNetWorth == other.projectedNetWorth &&
          growthPermille == other.growthPermille &&
          monthsToBreakEven == other.monthsToBreakEven;

  @override
  int get hashCode =>
      months.hashCode ^
      currentNetWorth.hashCode ^
      averageMonthlyNet.hashCode ^
      projectedDelta.hashCode ^
      projectedNetWorth.hashCode ^
      growthPermille.hashCode ^
      monthsToBreakEven.hashCode;
}

class GrowthProjectionSummary {
  final int currentNetWorth;
  final int averageMonthlyNet;
  final int activeDataDays;
  final bool isEarlyEstimate;
  final int? monthsToBreakEven;
  final Map<int, GrowthProjectionHorizon> horizons;

  const GrowthProjectionSummary({
    required this.currentNetWorth,
    required this.averageMonthlyNet,
    required this.activeDataDays,
    required this.isEarlyEstimate,
    required this.monthsToBreakEven,
    required this.horizons,
  });
}

class AnalyticsSnapshot {
  final int monthsWindow;
  final int totalLiquidAssets;
  final int totalLiabilityBalance;
  final int currentNetWorth;
  final int periodTotalIncome;
  final int periodTotalExpense;
  final int periodNetCashflow;
  final int? periodSavingsRatePermille;
  final List<MonthlyCashflowPoint> monthlySeries;
  final List<CategoryExpenseBreakdown> categoryBreakdowns;
  final int averageMonthlyNet;
  final int activeDataDays;
  final bool isEarlyEstimate;
  final int? monthsToBreakEven;
  final Map<int, GrowthProjectionHorizon> projectionsByHorizon;
  final bool hasCashflowHistory;

  const AnalyticsSnapshot({
    required this.monthsWindow,
    required this.totalLiquidAssets,
    required this.totalLiabilityBalance,
    required this.currentNetWorth,
    required this.periodTotalIncome,
    required this.periodTotalExpense,
    required this.periodNetCashflow,
    required this.periodSavingsRatePermille,
    required this.monthlySeries,
    required this.categoryBreakdowns,
    required this.averageMonthlyNet,
    required this.activeDataDays,
    required this.isEarlyEstimate,
    required this.monthsToBreakEven,
    required this.projectionsByHorizon,
    required this.hasCashflowHistory,
  });
}

class AnalyticsEngine {
  static const int msPerDay = 86400000;
  static const List<int> defaultHorizons = [3, 6, 12, 36];

  static const List<String> _indonesianShortMonths = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  static const List<String> _englishShortMonths = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  const AnalyticsEngine();

  /// Menentukan apakah label sumbu X bulan pada indeks [index] harus ditampilkan.
  /// Untuk jendela >= 12 bulan (`1 Thn` / `1 Yr`), menggunakan stride mundur dari
  /// bulan terakhir `(seriesLength - 1 - index) % 2 == 0` agar berjarak seragam
  /// 2 batang hingga bulan aktif (indeks `1, 3, 5, 7, 9, 11` untuk 12 bulan) tanpa
  /// tabrakan dua label bersebelahan seperti `OktNov`.
  static bool shouldShowCashflowBottomLabel({
    required int index,
    required int seriesLength,
  }) {
    if (index < 0 || index >= seriesLength) return false;
    if (seriesLength >= 12) {
      return (seriesLength - 1 - index) % 2 == 0;
    }
    return true;
  }

  /// Format integer permille (per-1000) menjadi string persentase 1 desimal (misal: 185 -> "+18,5%", -5 -> "-0,5%").
  /// Mengecek `permille < 0` secara langsung agar nilai antara -1 s.d. -9 tetap memiliki tanda minus "-0,X%".
  static String formatPermille(int permille, {bool showPlusSign = true}) {
    final absVal = permille.abs();
    final whole = absVal ~/ 10;
    final decimal = absVal % 10;
    final prefix = permille < 0
        ? '-'
        : (permille > 0 && showPlusSign ? '+' : '');
    return '$prefix$whole,$decimal%';
  }

  /// Format nominal integer Rupiah menjadi label sumbu Y ringkas berbasis integer murni (`int`).
  /// - Indonesia (`isEn: false`): `500rb`, `1,5jt`, `2,5M`, `-200rb`, `0`
  /// - English (`isEn: true`): `500k`, `1.5M`, `2.5B`, `-200k`, `0`
  static String formatCompactRupiahAxis(int amount, {bool isEn = false}) {
    if (amount == 0) return '0';
    final sign = amount < 0 ? '-' : '';
    final absVal = amount.abs();
    final decimalSep = isEn ? '.' : ',';

    if (absVal >= 1000000000) {
      final whole = absVal ~/ 1000000000;
      final tenth = (absVal % 1000000000) ~/ 100000000;
      final suffix = isEn ? 'B' : 'M';
      return tenth > 0
          ? '$sign$whole$decimalSep$tenth$suffix'
          : '$sign$whole$suffix';
    }
    if (absVal >= 1000000) {
      final whole = absVal ~/ 1000000;
      final tenth = (absVal % 1000000) ~/ 100000;
      final suffix = isEn ? 'M' : 'jt';
      return tenth > 0
          ? '$sign$whole$decimalSep$tenth$suffix'
          : '$sign$whole$suffix';
    }
    if (absVal >= 1000) {
      final whole = absVal ~/ 1000;
      final suffix = isEn ? 'k' : 'rb';
      return '$sign$whole$suffix';
    }
    return '$sign$absVal';
  }

  static String shortMonthLabel(int month, {bool isEn = false}) {
    final clamped = month.clamp(1, 12);
    return isEn
        ? _englishShortMonths[clamped - 1]
        : _indonesianShortMonths[clamped - 1];
  }

  int calculateTotalLiquidAssets(List<AccountModel> accounts) {
    var total = 0;
    for (final account in accounts) {
      if (account.type == 'LIQUID') {
        total += account.balance;
      }
    }
    return total;
  }

  int calculateTotalLiabilityBalance(List<AccountModel> accounts) {
    var total = 0;
    for (final account in accounts) {
      if (account.type == 'LIABILITY') {
        total += account.balance;
      }
    }
    return total;
  }

  /// Net Worth saat ini = SUM(LIQUID.balance) - SUM(LIABILITY.balance).
  int calculateCurrentNetWorth(List<AccountModel> accounts) {
    return calculateTotalLiquidAssets(accounts) -
        calculateTotalLiabilityBalance(accounts);
  }

  /// Savings rate dalam skala permille: `((income - expense) * 1000) ~/ income`, atau `null` jika `income <= 0`.
  int? calculateSavingsRatePermille({
    required int totalIncome,
    required int totalExpense,
  }) {
    if (totalIncome <= 0) return null;
    return ((totalIncome - totalExpense) * 1000) ~/ totalIncome;
  }

  /// Menghasilkan deret arus kas bulanan berurutan sebanyak [monthsCount] bulan kalender terakhir
  /// yang berakhir pada bulan dari [nowTimestamp] (termasuk bulan Rp0 & transisi lintas tahun).
  /// Hanya menghitung `INCOME` dan `EXPENSE` (mengecualikan `TRANSFER`).
  List<MonthlyCashflowPoint> calculateMonthlyCashflowSeries({
    required List<TransactionModel> transactions,
    required int nowTimestamp,
    int monthsCount = 6,
    bool isEn = false,
  }) {
    final safeCount = max(1, monthsCount);
    final nowDate = DateTime.fromMillisecondsSinceEpoch(nowTimestamp);

    // Siapkan bucket bulan kalender berurutan dari tertua -> bulan berjalan
    final monthKeys = <(int, int)>[];
    final incomeByMonth = <(int, int), int>{};
    final expenseByMonth = <(int, int), int>{};

    for (var offset = safeCount - 1; offset >= 0; offset--) {
      final bucketDate = DateTime(nowDate.year, nowDate.month - offset, 1);
      final key = (bucketDate.year, bucketDate.month);
      monthKeys.add(key);
      incomeByMonth[key] = 0;
      expenseByMonth[key] = 0;
    }

    for (final tx in transactions) {
      if (tx.timestamp > nowTimestamp) continue;
      if (tx.type != 'INCOME' && tx.type != 'EXPENSE') continue;

      final txDate = DateTime.fromMillisecondsSinceEpoch(tx.timestamp);
      final key = (txDate.year, txDate.month);
      if (!incomeByMonth.containsKey(key)) continue;

      if (tx.type == 'INCOME') {
        incomeByMonth[key] = (incomeByMonth[key] ?? 0) + tx.amount;
      } else if (tx.type == 'EXPENSE') {
        expenseByMonth[key] = (expenseByMonth[key] ?? 0) + tx.amount;
      }
    }

    return [
      for (final key in monthKeys)
        MonthlyCashflowPoint(
          year: key.$1,
          month: key.$2,
          label: shortMonthLabel(key.$2, isEn: isEn),
          totalIncome: incomeByMonth[key] ?? 0,
          totalExpense: expenseByMonth[key] ?? 0,
        ),
    ];
  }

  /// Menghitung distribusi pengeluaran per Category (hanya transaksi `EXPENSE`),
  /// diurutkan dari nominal terbesar ke terkecil.
  List<CategoryExpenseBreakdown> calculateCategoryBreakdowns({
    required List<TransactionModel> transactions,
    required List<CategoryModel> categories,
    int? startTimestamp,
    int? endTimestamp,
  }) {
    final categoriesById = <String, CategoryModel>{
      for (final cat in categories) cat.id: cat,
    };

    final totalsByCategoryId = <String, int>{};
    var totalExpenses = 0;

    for (final tx in transactions) {
      if (tx.type != 'EXPENSE' || tx.amount <= 0) continue;
      if (startTimestamp != null && tx.timestamp < startTimestamp) continue;
      if (endTimestamp != null && tx.timestamp > endTimestamp) continue;

      totalsByCategoryId[tx.categoryId] =
          (totalsByCategoryId[tx.categoryId] ?? 0) + tx.amount;
      totalExpenses += tx.amount;
    }

    if (totalExpenses <= 0 || totalsByCategoryId.isEmpty) {
      return const [];
    }

    final breakdowns = <CategoryExpenseBreakdown>[];
    totalsByCategoryId.forEach((categoryId, amount) {
      final category = categoriesById[categoryId];
      final name = category?.name ?? 'Lainnya';
      final icon = category?.icon ?? 'category';
      final sharePermille = (amount * 1000) ~/ totalExpenses;

      breakdowns.add(
        CategoryExpenseBreakdown(
          categoryId: categoryId,
          categoryName: name,
          categoryIcon: icon,
          totalAmount: amount,
          sharePermille: sharePermille,
        ),
      );
    });

    breakdowns.sort((a, b) {
      final cmp = b.totalAmount.compareTo(a.totalAmount);
      if (cmp != 0) return cmp;
      return a.categoryName.compareTo(b.categoryName);
    });

    return breakdowns;
  }

  /// Menghitung rata-rata arus kas bersih bulanan (`averageMonthlyNet`) dan proyeksi pertumbuhan
  /// untuk horizon [horizons] (default: 3, 6, 12, dan 36 bulan).
  /// - Mengecualikan transaksi `TRANSFER`.
  /// - Normalisasi aman untuk histori `< 30` hari: memakai `effectiveDays = max(30, activeDataDays)`
  ///   agar pemasukan di minggu pertama tidak meledak 30x lipat, disertai `isEarlyEstimate = true`.
  GrowthProjectionSummary calculateGrowthProjections({
    required int currentNetWorth,
    required List<TransactionModel> transactions,
    required int nowTimestamp,
    List<int> horizons = defaultHorizons,
  }) {
    var totalIncome = 0;
    var totalExpense = 0;
    int? minTimestamp;
    var cashflowTxCount = 0;

    for (final tx in transactions) {
      if (tx.timestamp > nowTimestamp) continue;
      if (tx.type != 'INCOME' && tx.type != 'EXPENSE') continue;

      cashflowTxCount++;
      if (tx.type == 'INCOME') {
        totalIncome += tx.amount;
      } else {
        totalExpense += tx.amount;
      }

      if (minTimestamp == null || tx.timestamp < minTimestamp) {
        minTimestamp = tx.timestamp;
      }
    }

    if (cashflowTxCount == 0 || minTimestamp == null) {
      final emptyHorizons = <int, GrowthProjectionHorizon>{
        for (final h in horizons)
          h: GrowthProjectionHorizon(
            months: h,
            currentNetWorth: currentNetWorth,
            averageMonthlyNet: 0,
            projectedDelta: 0,
            projectedNetWorth: currentNetWorth,
            growthPermille: currentNetWorth > 0 ? 0 : null,
            monthsToBreakEven: null,
          ),
      };
      return GrowthProjectionSummary(
        currentNetWorth: currentNetWorth,
        averageMonthlyNet: 0,
        activeDataDays: 0,
        isEarlyEstimate: true,
        monthsToBreakEven: null,
        horizons: emptyHorizons,
      );
    }

    final diffMs = max(0, nowTimestamp - minTimestamp);
    final activeDataDays =
        diffMs == 0 ? 1 : ((diffMs + msPerDay - 1) ~/ msPerDay);
    final isEarlyEstimate = activeDataDays < 30;
    final effectiveDays = max(30, activeDataDays);

    final totalNet = totalIncome - totalExpense;
    final averageMonthlyNet = (totalNet * 30) ~/ effectiveDays;

    final int? monthsToBreakEven =
        (currentNetWorth < 0 && averageMonthlyNet > 0)
            ? (-currentNetWorth + averageMonthlyNet - 1) ~/ averageMonthlyNet
            : null;

    final horizonMap = <int, GrowthProjectionHorizon>{};
    for (final months in horizons) {
      final projectedDelta = averageMonthlyNet * months;
      final projectedNetWorth = currentNetWorth + projectedDelta;
      final int? growthPermille = currentNetWorth > 0
          ? (projectedDelta * 1000) ~/ currentNetWorth
          : null;

      horizonMap[months] = GrowthProjectionHorizon(
        months: months,
        currentNetWorth: currentNetWorth,
        averageMonthlyNet: averageMonthlyNet,
        projectedDelta: projectedDelta,
        projectedNetWorth: projectedNetWorth,
        growthPermille: growthPermille,
        monthsToBreakEven: monthsToBreakEven,
      );
    }

    return GrowthProjectionSummary(
      currentNetWorth: currentNetWorth,
      averageMonthlyNet: averageMonthlyNet,
      activeDataDays: activeDataDays,
      isEarlyEstimate: isEarlyEstimate,
      monthsToBreakEven: monthsToBreakEven,
      horizons: horizonMap,
    );
  }

  /// Membangun snapshot lengkap Analitik & Proyeksi yang selaras dengan jendela [monthsWindow] bulan.
  AnalyticsSnapshot buildSnapshot({
    required List<AccountModel> accounts,
    required List<CategoryModel> categories,
    required List<TransactionModel> transactions,
    required int nowTimestamp,
    int monthsWindow = 6,
    bool isEn = false,
  }) {
    final safeWindow = max(1, monthsWindow);
    final totalLiquidAssets = calculateTotalLiquidAssets(accounts);
    final totalLiabilityBalance = calculateTotalLiabilityBalance(accounts);
    final currentNetWorth = totalLiquidAssets - totalLiabilityBalance;

    final monthlySeries = calculateMonthlyCashflowSeries(
      transactions: transactions,
      nowTimestamp: nowTimestamp,
      monthsCount: safeWindow,
      isEn: isEn,
    );

    var periodTotalIncome = 0;
    var periodTotalExpense = 0;
    for (final point in monthlySeries) {
      periodTotalIncome += point.totalIncome;
      periodTotalExpense += point.totalExpense;
    }
    final periodNetCashflow = periodTotalIncome - periodTotalExpense;
    final periodSavingsRatePermille = calculateSavingsRatePermille(
      totalIncome: periodTotalIncome,
      totalExpense: periodTotalExpense,
    );

    // Awal bulan pertama pada monthlySeries agar categoryBreakdowns selaras dengan rentang bulan terpilih
    final nowDate = DateTime.fromMillisecondsSinceEpoch(nowTimestamp);
    final windowStartDate =
        DateTime(nowDate.year, nowDate.month - (safeWindow - 1), 1);
    final windowStartMs = windowStartDate.millisecondsSinceEpoch;

    final categoryBreakdowns = calculateCategoryBreakdowns(
      transactions: transactions,
      categories: categories,
      startTimestamp: windowStartMs,
      endTimestamp: nowTimestamp,
    );

    final growth = calculateGrowthProjections(
      currentNetWorth: currentNetWorth,
      transactions: transactions,
      nowTimestamp: nowTimestamp,
    );

    final hasCashflowHistory = transactions.any(
      (tx) =>
          tx.timestamp <= nowTimestamp &&
          (tx.type == 'INCOME' || tx.type == 'EXPENSE'),
    );

    return AnalyticsSnapshot(
      monthsWindow: safeWindow,
      totalLiquidAssets: totalLiquidAssets,
      totalLiabilityBalance: totalLiabilityBalance,
      currentNetWorth: currentNetWorth,
      periodTotalIncome: periodTotalIncome,
      periodTotalExpense: periodTotalExpense,
      periodNetCashflow: periodNetCashflow,
      periodSavingsRatePermille: periodSavingsRatePermille,
      monthlySeries: monthlySeries,
      categoryBreakdowns: categoryBreakdowns,
      averageMonthlyNet: growth.averageMonthlyNet,
      activeDataDays: growth.activeDataDays,
      isEarlyEstimate: growth.isEarlyEstimate,
      monthsToBreakEven: growth.monthsToBreakEven,
      projectionsByHorizon: growth.horizons,
      hasCashflowHistory: hasCashflowHistory,
    );
  }
}
