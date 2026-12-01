import 'dart:math';

import '../../../core/models/account_model.dart';
import '../../../core/models/category_model.dart';
import '../../../core/models/transaction_model.dart';

enum AnalyticsPeriodPreset {
  currentCycle,
  oneMonth,
  threeMonths,
  sixMonths,
  oneYear,
  custom,
}

enum CashflowGranularity {
  daily,
  weekly,
  monthly,
}

class AnalyticsPeriodQuery {
  final AnalyticsPeriodPreset preset;
  final int? customStartMs;
  final int? customEndMs;

  const AnalyticsPeriodQuery({
    required this.preset,
    this.customStartMs,
    this.customEndMs,
  });

  const AnalyticsPeriodQuery.currentCycle()
      : preset = AnalyticsPeriodPreset.currentCycle,
        customStartMs = null,
        customEndMs = null;

  const AnalyticsPeriodQuery.oneMonth()
      : preset = AnalyticsPeriodPreset.oneMonth,
        customStartMs = null,
        customEndMs = null;

  const AnalyticsPeriodQuery.threeMonths()
      : preset = AnalyticsPeriodPreset.threeMonths,
        customStartMs = null,
        customEndMs = null;

  const AnalyticsPeriodQuery.sixMonths()
      : preset = AnalyticsPeriodPreset.sixMonths,
        customStartMs = null,
        customEndMs = null;

  const AnalyticsPeriodQuery.oneYear()
      : preset = AnalyticsPeriodPreset.oneYear,
        customStartMs = null,
        customEndMs = null;

  const AnalyticsPeriodQuery.custom({
    required int startMs,
    required int endMs,
  })  : preset = AnalyticsPeriodPreset.custom,
        customStartMs = startMs,
        customEndMs = endMs;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AnalyticsPeriodQuery &&
          runtimeType == other.runtimeType &&
          preset == other.preset &&
          customStartMs == other.customStartMs &&
          customEndMs == other.customEndMs;

  @override
  int get hashCode =>
      preset.hashCode ^ customStartMs.hashCode ^ customEndMs.hashCode;
}

class CashflowBucketPoint {
  final String label;
  final int startMs;
  final int endMs;
  final int year;
  final int month; // 1..12
  final int? day;
  final int totalIncome;
  final int totalExpense;

  const CashflowBucketPoint({
    required this.label,
    required this.startMs,
    required this.endMs,
    required this.year,
    required this.month,
    this.day,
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
      other is CashflowBucketPoint &&
          runtimeType == other.runtimeType &&
          label == other.label &&
          startMs == other.startMs &&
          endMs == other.endMs &&
          year == other.year &&
          month == other.month &&
          day == other.day &&
          totalIncome == other.totalIncome &&
          totalExpense == other.totalExpense;

  @override
  int get hashCode =>
      label.hashCode ^
      startMs.hashCode ^
      endMs.hashCode ^
      year.hashCode ^
      month.hashCode ^
      day.hashCode ^
      totalIncome.hashCode ^
      totalExpense.hashCode;
}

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
  final AnalyticsPeriodQuery periodQuery;
  final CashflowGranularity cashflowGranularity;
  final int rangeStartMs;
  final int rangeEndMs;
  final int totalLiquidAssets;
  final int totalLiabilityBalance;
  final int currentNetWorth;
  final int periodTotalIncome;
  final int periodTotalExpense;
  final int periodNetCashflow;
  final int? periodSavingsRatePermille;
  final List<MonthlyCashflowPoint> monthlySeries;
  final List<CashflowBucketPoint> cashflowSeries;
  final List<CategoryExpenseBreakdown> categoryBreakdowns;
  final int averageMonthlyNet;
  final int activeDataDays;
  final bool isEarlyEstimate;
  final int? monthsToBreakEven;
  final Map<int, GrowthProjectionHorizon> projectionsByHorizon;
  final bool hasCashflowHistory;

  const AnalyticsSnapshot({
    required this.monthsWindow,
    this.periodQuery = const AnalyticsPeriodQuery.sixMonths(),
    this.cashflowGranularity = CashflowGranularity.monthly,
    this.rangeStartMs = 0,
    this.rangeEndMs = 0,
    required this.totalLiquidAssets,
    required this.totalLiabilityBalance,
    required this.currentNetWorth,
    required this.periodTotalIncome,
    required this.periodTotalExpense,
    required this.periodNetCashflow,
    required this.periodSavingsRatePermille,
    required this.monthlySeries,
    this.cashflowSeries = const [],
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
  static const int minProjectionHorizonMonths = 1;
  static const int maxProjectionHorizonMonths = 60;
  static const List<int> defaultHorizons = [1, 3, 6, 12, 36];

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

  /// Menentukan apakah label sumbu X pada indeks [index] harus ditampilkan
  /// sesuai [granularity] agar bebas tabrakan label di layar sempit (`360dp`).
  ///
  /// - Bulanan (`monthly`): untuk jendela `>= 12` bulan (`1 Thn` / `1 Yr`),
  ///   memakai stride mundur `(seriesLength - 1 - index) % 2 == 0`
  ///   (indeks `1, 3, 5, 7, 9, 11` untuk 12 bulan) tanpa tabrakan `OktNov`.
  /// - Harian (`daily`): tampil semua jika `<= 5` hari, stride 2 untuk `6..9`
  ///   hari, dan stride 3 untuk `10..14` hari.
  /// - Mingguan (`weekly`): tampil semua (`<= 7` minggu).
  static bool shouldShowCashflowBottomLabel({
    required int index,
    required int seriesLength,
    CashflowGranularity granularity = CashflowGranularity.monthly,
  }) {
    if (index < 0 || index >= seriesLength) return false;
    switch (granularity) {
      case CashflowGranularity.daily:
        if (seriesLength <= 5) return true;
        final stride = seriesLength >= 10 ? 3 : 2;
        return (seriesLength - 1 - index) % stride == 0;
      case CashflowGranularity.weekly:
        return true;
      case CashflowGranularity.monthly:
        if (seriesLength <= 6) return true;
        if (seriesLength <= 14) {
          return (seriesLength - 1 - index) % 2 == 0;
        }
        final stride = max(2, (seriesLength + 5) ~/ 6);
        return (seriesLength - 1 - index) % stride == 0;
    }
  }

  /// Menentukan granularitas otomatis berdasarkan jumlah hari kalender inklusif:
  /// - `<= 14 hari` -> Harian (`daily`)
  /// - `15..45 hari` -> Mingguan (`weekly`)
  /// - `> 45 hari` -> Bulanan (`monthly`)
  static CashflowGranularity resolveGranularityForRange({
    required int startTimestamp,
    required int endTimestamp,
  }) {
    final s = DateTime.fromMillisecondsSinceEpoch(
      min(startTimestamp, endTimestamp),
    );
    final e = DateTime.fromMillisecondsSinceEpoch(
      max(startTimestamp, endTimestamp),
    );
    final startUtc = DateTime.utc(s.year, s.month, s.day);
    final endUtc = DateTime.utc(e.year, e.month, e.day);
    final inclusiveDays = max(1, endUtc.difference(startUtc).inDays + 1);
    if (inclusiveDays <= 14) return CashflowGranularity.daily;
    if (inclusiveDays <= 45) return CashflowGranularity.weekly;
    return CashflowGranularity.monthly;
  }

  static String formatShortDayMonth(DateTime date, {bool isEn = false}) {
    return '${date.day} ${shortMonthLabel(date.month, isEn: isEn)}';
  }

  static String formatDateRangeLabel({
    required int startMs,
    required int endMs,
    bool isEn = false,
  }) {
    final s = DateTime.fromMillisecondsSinceEpoch(min(startMs, endMs));
    final e = DateTime.fromMillisecondsSinceEpoch(max(startMs, endMs));
    final startShort = formatShortDayMonth(s, isEn: isEn);
    final endShort = formatShortDayMonth(e, isEn: isEn);
    if (s.year == e.year) {
      return '$startShort – $endShort ${e.year}';
    }
    return '$startShort ${s.year} – $endShort ${e.year}';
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

  /// Menyelesaikan batas timestamp `(startMs, endMs)` dari [AnalyticsPeriodQuery].
  ({int startMs, int endMs}) resolvePeriodBounds({
    required AnalyticsPeriodQuery query,
    required int nowTimestamp,
    int? activeCycleStartMs,
    int? activeCycleEndMs,
  }) {
    final nowDate = DateTime.fromMillisecondsSinceEpoch(nowTimestamp);
    int startOfDayMs(DateTime d) =>
        DateTime(d.year, d.month, d.day).millisecondsSinceEpoch;
    int endOfDayMs(DateTime d) =>
        DateTime(d.year, d.month, d.day, 23, 59, 59, 999)
            .millisecondsSinceEpoch;

    switch (query.preset) {
      case AnalyticsPeriodPreset.currentCycle:
        if (activeCycleStartMs != null && activeCycleEndMs != null) {
          final startDate =
              DateTime.fromMillisecondsSinceEpoch(activeCycleStartMs);
          final endDate = DateTime.fromMillisecondsSinceEpoch(activeCycleEndMs);
          final startMs = startOfDayMs(startDate);
          final isExclusiveCycleBoundary =
              activeCycleEndMs > activeCycleStartMs &&
                  (activeCycleEndMs - activeCycleStartMs) >= msPerDay &&
                  endDate.hour == startDate.hour &&
                  endDate.minute == startDate.minute &&
                  !(endDate.hour == 23 && endDate.minute == 59);
          final inclusiveEndDate = isExclusiveCycleBoundary
              ? DateTime(endDate.year, endDate.month, endDate.day - 1)
              : endDate;
          final rawEndMs = endOfDayMs(inclusiveEndDate);
          return (
            startMs: startMs,
            endMs: rawEndMs < startMs ? endOfDayMs(startDate) : rawEndMs,
          );
        }
        final fallbackStart =
            DateTime(nowDate.year, nowDate.month, nowDate.day - 13);
        return (
          startMs: fallbackStart.millisecondsSinceEpoch,
          endMs: nowTimestamp,
        );
      case AnalyticsPeriodPreset.oneMonth:
        // 30 hari terakhir inklusif (hari ini + 29 hari sebelumnya -> 30 hari -> mingguan)
        final startDate =
            DateTime(nowDate.year, nowDate.month, nowDate.day - 29);
        return (
          startMs: startDate.millisecondsSinceEpoch,
          endMs: nowTimestamp,
        );
      case AnalyticsPeriodPreset.threeMonths:
        final startDate = DateTime(nowDate.year, nowDate.month - 2, 1);
        return (
          startMs: startDate.millisecondsSinceEpoch,
          endMs: nowTimestamp,
        );
      case AnalyticsPeriodPreset.sixMonths:
        final startDate = DateTime(nowDate.year, nowDate.month - 5, 1);
        return (
          startMs: startDate.millisecondsSinceEpoch,
          endMs: nowTimestamp,
        );
      case AnalyticsPeriodPreset.oneYear:
        final startDate = DateTime(nowDate.year, nowDate.month - 11, 1);
        return (
          startMs: startDate.millisecondsSinceEpoch,
          endMs: nowTimestamp,
        );
      case AnalyticsPeriodPreset.custom:
        final rawStart = query.customStartMs ?? nowTimestamp;
        final rawEnd = query.customEndMs ?? nowTimestamp;
        final orderedStart = min(rawStart, rawEnd);
        final orderedEnd = max(rawStart, rawEnd);
        final todayEndMs = endOfDayMs(nowDate);
        final clampedEnd = min(orderedEnd, todayEndMs);
        final clampedStart = min(orderedStart, clampedEnd);
        final startDate = DateTime.fromMillisecondsSinceEpoch(clampedStart);
        final endDate = DateTime.fromMillisecondsSinceEpoch(clampedEnd);
        return (
          startMs: startOfDayMs(startDate),
          endMs: min(todayEndMs, endOfDayMs(endDate)),
        );
    }
  }

  /// Menghasilkan deret arus kas fleksibel dengan auto-granularity (`daily` / `weekly` / `monthly`)
  /// untuk rentang `[startTimestamp..endTimestamp]` (100% `int` murni, mengecualikan `TRANSFER`).
  List<CashflowBucketPoint> calculateCashflowSeriesForRange({
    required List<TransactionModel> transactions,
    required int startTimestamp,
    required int endTimestamp,
    required int nowTimestamp,
    bool isEn = false,
  }) {
    final safeStart = min(startTimestamp, endTimestamp);
    final safeEnd = max(startTimestamp, endTimestamp);
    final effectiveTxEnd = min(safeEnd, nowTimestamp);
    final granularity = resolveGranularityForRange(
      startTimestamp: safeStart,
      endTimestamp: safeEnd,
    );

    final startDate = DateTime.fromMillisecondsSinceEpoch(safeStart);
    final endDate = DateTime.fromMillisecondsSinceEpoch(safeEnd);
    final startUtc = DateTime.utc(startDate.year, startDate.month, startDate.day);
    final endUtc = DateTime.utc(endDate.year, endDate.month, endDate.day);
    final inclusiveDays = max(1, endUtc.difference(startUtc).inDays + 1);

    final buckets = <({
      String label,
      int startMs,
      int endMs,
      int year,
      int month,
      int? day,
    })>[];

    switch (granularity) {
      case CashflowGranularity.daily:
        for (var offset = 0; offset < inclusiveDays; offset++) {
          final dayDate =
              DateTime(startDate.year, startDate.month, startDate.day + offset);
          final bStart = DateTime(dayDate.year, dayDate.month, dayDate.day)
              .millisecondsSinceEpoch;
          final bEnd = DateTime(
            dayDate.year,
            dayDate.month,
            dayDate.day,
            23,
            59,
            59,
            999,
          ).millisecondsSinceEpoch;
          buckets.add((
            label: formatShortDayMonth(dayDate, isEn: isEn),
            startMs: bStart,
            endMs: bEnd,
            year: dayDate.year,
            month: dayDate.month,
            day: dayDate.day,
          ));
        }
      case CashflowGranularity.weekly:
        final bucketCount =
            inclusiveDays <= 31 ? 4 : ((inclusiveDays + 6) ~/ 7);
        for (var i = 0; i < bucketCount; i++) {
          final startOffset = (i * inclusiveDays) ~/ bucketCount;
          final endOffset = max(
            startOffset,
            (((i + 1) * inclusiveDays) ~/ bucketCount) - 1,
          );
          final bStartDate = DateTime(
            startDate.year,
            startDate.month,
            startDate.day + startOffset,
          );
          final bEndDate = DateTime(
            startDate.year,
            startDate.month,
            startDate.day + endOffset,
            23,
            59,
            59,
            999,
          );
          buckets.add((
            label: isEn ? 'W${i + 1}' : 'Mgg ${i + 1}',
            startMs: bStartDate.millisecondsSinceEpoch,
            endMs: bEndDate.millisecondsSinceEpoch,
            year: bStartDate.year,
            month: bStartDate.month,
            day: bStartDate.day,
          ));
        }
      case CashflowGranularity.monthly:
        var cursorYear = startDate.year;
        var cursorMonth = startDate.month;
        while (cursorYear < endDate.year ||
            (cursorYear == endDate.year && cursorMonth <= endDate.month)) {
          final bStart =
              DateTime(cursorYear, cursorMonth, 1).millisecondsSinceEpoch;
          final bEnd = DateTime(
            cursorYear,
            cursorMonth + 1,
            0,
            23,
            59,
            59,
            999,
          ).millisecondsSinceEpoch;
          buckets.add((
            label: shortMonthLabel(cursorMonth, isEn: isEn),
            startMs: bStart,
            endMs: bEnd,
            year: cursorYear,
            month: cursorMonth,
            day: null,
          ));
          cursorMonth++;
          if (cursorMonth > 12) {
            cursorMonth = 1;
            cursorYear++;
          }
        }
    }

    final incomes = List<int>.filled(buckets.length, 0);
    final expenses = List<int>.filled(buckets.length, 0);

    for (final tx in transactions) {
      if (tx.type != 'INCOME' && tx.type != 'EXPENSE') continue;
      if (tx.timestamp < safeStart || tx.timestamp > effectiveTxEnd) continue;

      final bucketIndex = _findBucketIndex(buckets, tx.timestamp);
      if (bucketIndex < 0) continue;

      if (tx.type == 'INCOME') {
        incomes[bucketIndex] += tx.amount;
      } else {
        expenses[bucketIndex] += tx.amount;
      }
    }

    return [
      for (var i = 0; i < buckets.length; i++)
        CashflowBucketPoint(
          label: buckets[i].label,
          startMs: buckets[i].startMs,
          endMs: buckets[i].endMs,
          year: buckets[i].year,
          month: buckets[i].month,
          day: buckets[i].day,
          totalIncome: incomes[i],
          totalExpense: expenses[i],
        ),
    ];
  }

  int _findBucketIndex(
    List<({
      String label,
      int startMs,
      int endMs,
      int year,
      int month,
      int? day,
    })> buckets,
    int timestamp,
  ) {
    var low = 0;
    var high = buckets.length - 1;
    while (low <= high) {
      final mid = (low + high) >> 1;
      final b = buckets[mid];
      if (timestamp < b.startMs) {
        high = mid - 1;
      } else if (timestamp > b.endMs) {
        low = mid + 1;
      } else {
        return mid;
      }
    }
    return -1;
  }

  /// Menghitung proyeksi pertumbuhan dinamis untuk horizon [horizonMonths] (`1..60` bulan, 100% `int` murni).
  GrowthProjectionHorizon calculateGrowthProjection({
    required int currentNetWorth,
    required int averageMonthlyNet,
    required int horizonMonths,
    int? monthsToBreakEven,
  }) {
    final safeMonths = horizonMonths.clamp(
      minProjectionHorizonMonths,
      maxProjectionHorizonMonths,
    );
    final projectedDelta = averageMonthlyNet * safeMonths;
    final projectedNetWorth = currentNetWorth + projectedDelta;
    final int? growthPermille = currentNetWorth > 0
        ? (projectedDelta * 1000) ~/ currentNetWorth
        : null;
    final int? resolvedBreakEven = monthsToBreakEven ??
        ((currentNetWorth < 0 && averageMonthlyNet > 0)
            ? (-currentNetWorth + averageMonthlyNet - 1) ~/ averageMonthlyNet
            : null);

    return GrowthProjectionHorizon(
      months: safeMonths,
      currentNetWorth: currentNetWorth,
      averageMonthlyNet: averageMonthlyNet,
      projectedDelta: projectedDelta,
      projectedNetWorth: projectedNetWorth,
      growthPermille: growthPermille,
      monthsToBreakEven: resolvedBreakEven,
    );
  }

  /// Menghitung rata-rata arus kas bersih bulanan (`averageMonthlyNet`) dan proyeksi pertumbuhan
  /// untuk horizon [horizons] (default: 1, 3, 6, 12, dan 36 bulan).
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
          h: calculateGrowthProjection(
            currentNetWorth: currentNetWorth,
            averageMonthlyNet: 0,
            horizonMonths: h,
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
      horizonMap[months] = calculateGrowthProjection(
        currentNetWorth: currentNetWorth,
        averageMonthlyNet: averageMonthlyNet,
        horizonMonths: months,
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

  /// Membangun snapshot lengkap Analitik & Proyeksi terpadu berdasarkan [periodQuery]
  /// (mendukung `Siklus Ini`, `1 Bln`, `3 Bln`, `6 Bln`, `1 Thn`, & `Kustom` dengan auto-granularity).
  AnalyticsSnapshot buildSnapshotForPeriod({
    required List<AccountModel> accounts,
    required List<CategoryModel> categories,
    required List<TransactionModel> transactions,
    required int nowTimestamp,
    required AnalyticsPeriodQuery periodQuery,
    int? activeCycleStartMs,
    int? activeCycleEndMs,
    bool isEn = false,
  }) {
    final totalLiquidAssets = calculateTotalLiquidAssets(accounts);
    final totalLiabilityBalance = calculateTotalLiabilityBalance(accounts);
    final currentNetWorth = totalLiquidAssets - totalLiabilityBalance;

    final bounds = resolvePeriodBounds(
      query: periodQuery,
      nowTimestamp: nowTimestamp,
      activeCycleStartMs: activeCycleStartMs,
      activeCycleEndMs: activeCycleEndMs,
    );
    final effectiveEndMs = min(bounds.endMs, nowTimestamp);
    final granularity = resolveGranularityForRange(
      startTimestamp: bounds.startMs,
      endTimestamp: bounds.endMs,
    );

    final cashflowSeries = calculateCashflowSeriesForRange(
      transactions: transactions,
      startTimestamp: bounds.startMs,
      endTimestamp: bounds.endMs,
      nowTimestamp: nowTimestamp,
      isEn: isEn,
    );

    var periodTotalIncome = 0;
    var periodTotalExpense = 0;
    for (final point in cashflowSeries) {
      periodTotalIncome += point.totalIncome;
      periodTotalExpense += point.totalExpense;
    }
    final periodNetCashflow = periodTotalIncome - periodTotalExpense;
    final periodSavingsRatePermille = calculateSavingsRatePermille(
      totalIncome: periodTotalIncome,
      totalExpense: periodTotalExpense,
    );

    final categoryBreakdowns = calculateCategoryBreakdowns(
      transactions: transactions,
      categories: categories,
      startTimestamp: bounds.startMs,
      endTimestamp: effectiveEndMs,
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

    final monthlySeries = granularity == CashflowGranularity.monthly
        ? [
            for (final b in cashflowSeries)
              MonthlyCashflowPoint(
                year: b.year,
                month: b.month,
                label: b.label,
                totalIncome: b.totalIncome,
                totalExpense: b.totalExpense,
              ),
          ]
        : const <MonthlyCashflowPoint>[];

    final monthsWindow = switch (periodQuery.preset) {
      AnalyticsPeriodPreset.threeMonths => 3,
      AnalyticsPeriodPreset.sixMonths => 6,
      AnalyticsPeriodPreset.oneYear => 12,
      AnalyticsPeriodPreset.oneMonth => 1,
      _ => max(1, monthlySeries.length),
    };

    return AnalyticsSnapshot(
      monthsWindow: monthsWindow,
      periodQuery: periodQuery,
      cashflowGranularity: granularity,
      rangeStartMs: bounds.startMs,
      rangeEndMs: bounds.endMs,
      totalLiquidAssets: totalLiquidAssets,
      totalLiabilityBalance: totalLiabilityBalance,
      currentNetWorth: currentNetWorth,
      periodTotalIncome: periodTotalIncome,
      periodTotalExpense: periodTotalExpense,
      periodNetCashflow: periodNetCashflow,
      periodSavingsRatePermille: periodSavingsRatePermille,
      monthlySeries: monthlySeries,
      cashflowSeries: cashflowSeries,
      categoryBreakdowns: categoryBreakdowns,
      averageMonthlyNet: growth.averageMonthlyNet,
      activeDataDays: growth.activeDataDays,
      isEarlyEstimate: growth.isEarlyEstimate,
      monthsToBreakEven: growth.monthsToBreakEven,
      projectionsByHorizon: growth.horizons,
      hasCashflowHistory: hasCashflowHistory,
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

    final cashflowSeries = [
      for (final point in monthlySeries)
        CashflowBucketPoint(
          label: point.label,
          startMs: DateTime(point.year, point.month, 1).millisecondsSinceEpoch,
          endMs: DateTime(point.year, point.month + 1, 0, 23, 59, 59, 999)
              .millisecondsSinceEpoch,
          year: point.year,
          month: point.month,
          totalIncome: point.totalIncome,
          totalExpense: point.totalExpense,
        ),
    ];

    final mappedPreset = switch (safeWindow) {
      3 => const AnalyticsPeriodQuery.threeMonths(),
      6 => const AnalyticsPeriodQuery.sixMonths(),
      12 => const AnalyticsPeriodQuery.oneYear(),
      _ => AnalyticsPeriodQuery.custom(
          startMs: windowStartMs,
          endMs: nowTimestamp,
        ),
    };

    return AnalyticsSnapshot(
      monthsWindow: safeWindow,
      periodQuery: mappedPreset,
      cashflowGranularity: CashflowGranularity.monthly,
      rangeStartMs: windowStartMs,
      rangeEndMs: nowTimestamp,
      totalLiquidAssets: totalLiquidAssets,
      totalLiabilityBalance: totalLiabilityBalance,
      currentNetWorth: currentNetWorth,
      periodTotalIncome: periodTotalIncome,
      periodTotalExpense: periodTotalExpense,
      periodNetCashflow: periodNetCashflow,
      periodSavingsRatePermille: periodSavingsRatePermille,
      monthlySeries: monthlySeries,
      cashflowSeries: cashflowSeries,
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
