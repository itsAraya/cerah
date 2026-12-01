import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/preferences/app_preferences_provider.dart';
import '../../../core/providers/finance_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../domain/analytics_engine.dart';
import 'widgets/csv_export_bottom_sheet.dart';

class AnalyticsDashboardScreen extends ConsumerStatefulWidget {
  const AnalyticsDashboardScreen({super.key});

  @override
  ConsumerState<AnalyticsDashboardScreen> createState() =>
      _AnalyticsDashboardScreenState();
}

class _AnalyticsDashboardScreenState
    extends ConsumerState<AnalyticsDashboardScreen> {
  static const List<int> _projectionPresets = [1, 3, 6, 12, 36];

  AnalyticsPeriodQuery _selectedPeriod =
      const AnalyticsPeriodQuery.sixMonths();
  int _selectedProjectionHorizon = 12; // 1..60 bulan

  bool get _isCustomProjectionHorizon =>
      !_projectionPresets.contains(_selectedProjectionHorizon);

  IconData _getCategoryIcon(String categoryId, String iconName) {
    switch (categoryId) {
      case 'cat_makan':
        return Icons.restaurant_rounded;
      case 'cat_transport':
        return Icons.commute_rounded;
      case 'cat_belanja':
      case 'cat_kebutuhan':
        return Icons.shopping_bag_rounded;
      case 'cat_keluarga':
        return Icons.group_rounded;
      case 'cat_cicilan':
      case 'cat_tagihan':
        return Icons.receipt_long_rounded;
      case 'cat_gaji':
      case 'cat_income_lainnya':
        return Icons.payments_rounded;
      case 'cat_olahraga':
        return Icons.sports_tennis_rounded;
      case 'cat_hiburan':
        return Icons.movie_rounded;
      case 'cat_kesehatan':
        return Icons.medical_services_rounded;
      case 'cat_pendidikan':
        return Icons.school_rounded;
      case 'cat_lainnya':
        return Icons.more_horiz_rounded;
      case 'cat_bonus':
        return Icons.card_giftcard_rounded;
      case 'cat_piutang_masuk':
        return Icons.handshake_rounded;
    }
    switch (iconName) {
      case 'restaurant':
        return Icons.restaurant_rounded;
      case 'commute':
        return Icons.commute_rounded;
      case 'shopping_bag':
        return Icons.shopping_bag_rounded;
      case 'group':
        return Icons.group_rounded;
      case 'receipt_long':
        return Icons.receipt_long_rounded;
      case 'payments':
        return Icons.payments_rounded;
      case 'sports_tennis':
        return Icons.sports_tennis_rounded;
      case 'movie':
        return Icons.movie_rounded;
      case 'medical_services':
        return Icons.medical_services_rounded;
      case 'school':
        return Icons.school_rounded;
      case 'more_horiz':
        return Icons.more_horiz_rounded;
      case 'card_giftcard':
        return Icons.card_giftcard_rounded;
      case 'handshake':
        return Icons.handshake_rounded;
      default:
        if (iconName.contains('restaurant')) return Icons.restaurant_rounded;
        if (iconName.contains('commute')) return Icons.commute_rounded;
        if (iconName.contains('shopping')) return Icons.shopping_bag_rounded;
        return Icons.category_rounded;
    }
  }

  String _periodShortTitle(AnalyticsSnapshot snapshot, AppStrings strings) {
    switch (snapshot.periodQuery.preset) {
      case AnalyticsPeriodPreset.currentCycle:
        return strings.analyticsPeriodCurrentCycle;
      case AnalyticsPeriodPreset.oneMonth:
        return strings.analyticsPeriodOneMonth;
      case AnalyticsPeriodPreset.threeMonths:
        return strings.horizonShortLabel(3);
      case AnalyticsPeriodPreset.sixMonths:
        return strings.horizonShortLabel(6);
      case AnalyticsPeriodPreset.oneYear:
        return strings.horizonShortLabel(12);
      case AnalyticsPeriodPreset.custom:
        return strings.analyticsPeriodCustom;
    }
  }

  String _granularityLabel(
    CashflowGranularity granularity,
    AppStrings strings,
  ) {
    switch (granularity) {
      case CashflowGranularity.daily:
        return strings.analyticsGranularityDaily;
      case CashflowGranularity.weekly:
        return strings.analyticsGranularityWeekly;
      case CashflowGranularity.monthly:
        return strings.analyticsGranularityMonthly;
    }
  }

  Future<void> _pickCustomDateRange(AnalyticsSnapshot snapshot) async {
    final nowMs = ref.read(transactionClockProvider)();
    final nowDate = DateTime.fromMillisecondsSinceEpoch(nowMs);
    final today = DateTime(nowDate.year, nowDate.month, nowDate.day);
    final firstDate = DateTime(2020, 1, 1);

    DateTime clampDate(DateTime d) {
      final pure = DateTime(d.year, d.month, d.day);
      if (pure.isAfter(today)) return today;
      if (pure.isBefore(firstDate)) return firstDate;
      return pure;
    }

    final initialStart = snapshot.rangeStartMs > 0
        ? clampDate(DateTime.fromMillisecondsSinceEpoch(snapshot.rangeStartMs))
        : clampDate(today.subtract(const Duration(days: 13)));
    final initialEnd = snapshot.rangeEndMs > 0
        ? clampDate(DateTime.fromMillisecondsSinceEpoch(snapshot.rangeEndMs))
        : today;
    final orderedStart =
        initialStart.isAfter(initialEnd) ? initialEnd : initialStart;

    final picked = await showDateRangePicker(
      context: context,
      firstDate: firstDate,
      lastDate: today,
      initialDateRange: DateTimeRange(start: orderedStart, end: initialEnd),
    );
    if (picked == null || !mounted) return;

    final startMs = DateTime(
      picked.start.year,
      picked.start.month,
      picked.start.day,
    ).millisecondsSinceEpoch;
    final endMs = DateTime(
      picked.end.year,
      picked.end.month,
      picked.end.day,
      23,
      59,
      59,
      999,
    ).millisecondsSinceEpoch;

    setState(() {
      _selectedPeriod = AnalyticsPeriodQuery.custom(
        startMs: startMs,
        endMs: endMs,
      );
    });
  }

  Future<void> _openCustomHorizonSheet() async {
    final selected = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppPalette.of(context).surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.sheet),
        ),
      ),
      builder: (_) => _CustomProjectionHorizonSheet(
        initialMonths: _selectedProjectionHorizon,
      ),
    );
    if (selected == null || !mounted) return;
    setState(() {
      _selectedProjectionHorizon = selected.clamp(
        AnalyticsEngine.minProjectionHorizonMonths,
        AnalyticsEngine.maxProjectionHorizonMonths,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appPreferencesProvider);
    final strings = AppStrings.of(context);
    final palette = AppPalette.of(context);
    final snapshotAsync =
        ref.watch(analyticsSnapshotForPeriodProvider(_selectedPeriod));

    return Scaffold(
      backgroundColor: palette.backgroundCanvas,
      appBar: AppBar(
        title: Text(
          strings.analyticsScreenTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton(
              key: const Key('btn_open_csv_export_sheet'),
              onPressed: () => showCsvExportBottomSheet(context),
              tooltip: strings.exportCsvTooltip,
              style: IconButton.styleFrom(
                backgroundColor: palette.surfaceCard,
                foregroundColor: palette.primaryAction,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.control),
                  side: BorderSide(color: palette.surfaceBorder),
                ),
              ),
              icon: const Icon(Icons.ios_share_rounded, size: 20),
            ),
          ),
        ],
      ),
      body: snapshotAsync.when(
        data: (snapshot) => SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildUnifiedPeriodSelectorCard(snapshot, palette, strings),
              const SizedBox(height: 16),
              _buildNetWorthAndCashflowHero(snapshot, palette, strings),
              const SizedBox(height: 20),
              _buildMonthlyCashflowChartCard(snapshot, palette, strings),
              const SizedBox(height: 20),
              _buildGrowthProjectionCard(snapshot, palette, strings),
              const SizedBox(height: 20),
              _buildCategoryBreakdownSection(snapshot, palette, strings),
              const SizedBox(height: 28),
            ],
          ),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              strings.analyticsLoadError(err.toString()),
              style: TextStyle(color: palette.deficitAlert),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildUnifiedPeriodSelectorCard(
    AnalyticsSnapshot snapshot,
    AppPalette palette,
    AppStrings strings,
  ) {
    final showRangeBadge =
        _selectedPeriod.preset == AnalyticsPeriodPreset.custom ||
            _selectedPeriod.preset == AnalyticsPeriodPreset.currentCycle;
    final rangeText = AnalyticsEngine.formatDateRangeLabel(
      startMs: snapshot.rangeStartMs,
      endMs: snapshot.rangeEndMs,
      isEn: strings.isEn,
    );

    return Container(
      key: const Key('analytics_period_selector_card'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: palette.surfaceCard,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.date_range_rounded,
                size: 16,
                color: palette.primaryAction,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  strings.analyticsPeriodSectionLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: palette.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _SmoothOptionPill(
                pillKey: const Key('period_preset_cycle'),
                label: strings.analyticsPeriodCurrentCycle,
                selected:
                    _selectedPeriod.preset == AnalyticsPeriodPreset.currentCycle,
                palette: palette,
                onTap: () {
                  setState(() {
                    _selectedPeriod =
                        const AnalyticsPeriodQuery.currentCycle();
                  });
                },
              ),
              _SmoothOptionPill(
                pillKey: const Key('period_preset_1m'),
                label: strings.analyticsPeriodOneMonth,
                selected:
                    _selectedPeriod.preset == AnalyticsPeriodPreset.oneMonth,
                palette: palette,
                onTap: () {
                  setState(() {
                    _selectedPeriod = const AnalyticsPeriodQuery.oneMonth();
                  });
                },
              ),
              _SmoothOptionPill(
                pillKey: const Key('cashflow_range_3'),
                label: strings.horizonShortLabel(3),
                selected:
                    _selectedPeriod.preset == AnalyticsPeriodPreset.threeMonths,
                palette: palette,
                onTap: () {
                  setState(() {
                    _selectedPeriod = const AnalyticsPeriodQuery.threeMonths();
                  });
                },
              ),
              _SmoothOptionPill(
                pillKey: const Key('cashflow_range_6'),
                label: strings.horizonShortLabel(6),
                selected:
                    _selectedPeriod.preset == AnalyticsPeriodPreset.sixMonths,
                palette: palette,
                onTap: () {
                  setState(() {
                    _selectedPeriod = const AnalyticsPeriodQuery.sixMonths();
                  });
                },
              ),
              _SmoothOptionPill(
                pillKey: const Key('cashflow_range_12'),
                label: strings.horizonShortLabel(12),
                selected:
                    _selectedPeriod.preset == AnalyticsPeriodPreset.oneYear,
                palette: palette,
                onTap: () {
                  setState(() {
                    _selectedPeriod = const AnalyticsPeriodQuery.oneYear();
                  });
                },
              ),
              _SmoothOptionPill(
                pillKey: const Key('period_preset_custom'),
                label: strings.analyticsPeriodCustom,
                icon: Icons.tune_rounded,
                selected:
                    _selectedPeriod.preset == AnalyticsPeriodPreset.custom,
                palette: palette,
                onTap: () => _pickCustomDateRange(snapshot),
              ),
            ],
          ),
          if (showRangeBadge) ...[
            const SizedBox(height: 10),
            InkWell(
              key: const Key('active_period_range_badge'),
              borderRadius: BorderRadius.circular(999),
              onTap: _selectedPeriod.preset == AnalyticsPeriodPreset.custom
                  ? () => _pickCustomDateRange(snapshot)
                  : null,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: palette.softContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.calendar_today_rounded,
                      size: 12,
                      color: palette.softContainerText,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        rangeText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: palette.softContainerText,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    if (_selectedPeriod.preset ==
                        AnalyticsPeriodPreset.custom) ...[
                      const SizedBox(width: 4),
                      Icon(
                        Icons.edit_rounded,
                        size: 12,
                        color: palette.softContainerText,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildNetWorthAndCashflowHero(
    AnalyticsSnapshot snapshot,
    AppPalette palette,
    AppStrings strings,
  ) {
    final isNegativeNetWorth = snapshot.currentNetWorth < 0;
    final savingsRate = snapshot.periodSavingsRatePermille;
    final isPositiveSavings = (savingsRate ?? 0) >= 0;
    final periodTitle = _periodShortTitle(snapshot, strings);

    return Container(
      key: const Key('analytics_net_worth_card'),
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: palette.surfaceCard,
        borderRadius: BorderRadius.circular(AppRadii.hero),
        border: Border.all(
          color: isNegativeNetWorth
              ? palette.deficitBorder
              : palette.surfaceBorder,
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                strings.currentNetWorthLabel,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: palette.textSecondary,
                ),
              ),
              _buildSavingsRatePill(savingsRate, isPositiveSavings, palette),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              key: const Key('current_net_worth_amount'),
              CurrencyFormatter.formatRupiah(snapshot.currentNetWorth),
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w800,
                color: isNegativeNetWorth
                    ? palette.deficitAlert
                    : palette.textPrimary,
                letterSpacing: -0.5,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              Text(
                strings.liquidAssetsLabel(
                  CurrencyFormatter.formatRupiah(snapshot.totalLiquidAssets),
                ),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: palette.textSecondary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                strings.payLaterDebtLabel(
                  CurrencyFormatter.formatRupiah(
                    snapshot.totalLiabilityBalance,
                  ),
                ),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: snapshot.totalLiabilityBalance > 0
                      ? palette.deficitAlert
                      : palette.textSecondary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Divider(color: palette.surfaceBorder, height: 1),
          ),
          Row(
            children: [
              Expanded(
                child: _buildCashflowMetricItem(
                  label: strings.periodIncomeForLabel(periodTitle),
                  amount: snapshot.periodTotalIncome,
                  color: palette.positiveIndicator,
                  prefix: '+',
                  palette: palette,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildCashflowMetricItem(
                  label: strings.periodExpenseForLabel(periodTitle),
                  amount: snapshot.periodTotalExpense,
                  color: palette.textPrimary,
                  prefix: '-',
                  palette: palette,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: snapshot.periodNetCashflow >= 0
                  ? palette.softContainer
                  : palette.deficitBackground,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    snapshot.periodNetCashflow >= 0
                        ? strings.periodSurplusLabel
                        : strings.periodDeficitLabel,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: snapshot.periodNetCashflow >= 0
                          ? palette.softContainerText
                          : palette.deficitAlert,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${snapshot.periodNetCashflow > 0 ? '+' : ''}${CurrencyFormatter.formatRupiah(snapshot.periodNetCashflow)}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: snapshot.periodNetCashflow >= 0
                            ? palette.softContainerText
                            : palette.deficitAlert,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSavingsRatePill(
    int? savingsRatePermille,
    bool isPositive,
    AppPalette palette,
  ) {
    final Color bgColor;
    final Color textColor;
    final String label;

    if (savingsRatePermille == null) {
      bgColor = palette.softContainer;
      textColor = palette.softContainerText;
      label = 'Savings Rate: —';
    } else if (isPositive) {
      bgColor = palette.positiveBackground;
      textColor = palette.positiveIndicator;
      label =
          'Savings Rate: ${AnalyticsEngine.formatPermille(savingsRatePermille)}';
    } else {
      bgColor = palette.deficitBackground;
      textColor = palette.deficitAlert;
      label =
          'Savings Rate: ${AnalyticsEngine.formatPermille(savingsRatePermille)}';
    }

    return Container(
      key: const Key('savings_rate_pill'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(100),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: textColor,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }

  Widget _buildCashflowMetricItem({
    required String label,
    required int amount,
    required Color color,
    required String prefix,
    required AppPalette palette,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: palette.textMuted,
          ),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            amount == 0
                ? 'Rp 0'
                : '$prefix${CurrencyFormatter.formatRupiah(amount)}',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMonthlyCashflowChartCard(
    AnalyticsSnapshot snapshot,
    AppPalette palette,
    AppStrings strings,
  ) {
    final series = snapshot.cashflowSeries;
    final hasAnyDataInWindow = series.any(
      (p) => p.totalIncome > 0 || p.totalExpense > 0,
    );

    return Container(
      key: const Key('monthly_cashflow_chart_card'),
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: palette.surfaceCard,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  strings.monthlyCashflowChartTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: palette.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                key: const Key('cashflow_granularity_badge'),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: palette.softContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  _granularityLabel(snapshot.cashflowGranularity, strings),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: palette.softContainerText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            strings.monthlyCashflowChartSubtitle,
            style: TextStyle(
              fontSize: 12,
              color: palette.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          if (!hasAnyDataInWindow)
            _buildEmptySectionState(
              key: const Key('cashflow_chart_empty_state'),
              icon: Icons.bar_chart_rounded,
              title: strings.cashflowEmptyTitle,
              subtitle: strings.cashflowEmptySubtitle,
              palette: palette,
            )
          else
            SizedBox(
              height: 210,
              child: _buildCashflowBarChart(
                series,
                snapshot.cashflowGranularity,
                palette,
                strings,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCashflowBarChart(
    List<CashflowBucketPoint> series,
    CashflowGranularity granularity,
    AppPalette palette,
    AppStrings strings,
  ) {
    var maxNet = 0;
    var minNet = 0;
    for (final point in series) {
      if (point.netCashflow > maxNet) maxNet = point.netCashflow;
      if (point.netCashflow < minNet) minNet = point.netCashflow;
    }

    final maxAbs = max(100000, max(maxNet.abs(), minNet.abs()));
    final headroom = max(50000, maxAbs ~/ 5);
    final paddedMaxInt = maxNet > 0 ? maxNet + headroom : headroom;
    final paddedMinInt = minNet < 0 ? minNet - headroom : -headroom ~/ 2;
    final safeMaxInt =
        paddedMaxInt <= paddedMinInt ? paddedMinInt + 100000 : paddedMaxInt;
    final spanInt = max(100000, safeMaxInt - paddedMinInt);
    final intervalInt = max(25000, spanInt ~/ 4);

    final double barWidth;
    if (series.length >= 12) {
      barWidth = 11.0;
    } else if (series.length >= 8) {
      barWidth = 14.0;
    } else if (series.length >= 5) {
      barWidth = 18.0;
    } else {
      barWidth = 26.0;
    }

    return BarChart(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      BarChartData(
        minY: paddedMinInt.toDouble(),
        maxY: safeMaxInt.toDouble(),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: intervalInt.toDouble(),
          getDrawingHorizontalLine: (value) => FlLine(
            color: palette.surfaceBorder,
            strokeWidth: 1,
          ),
        ),
        extraLinesData: ExtraLinesData(
          horizontalLines: [
            HorizontalLine(
              y: 0,
              color: palette.textMuted,
              strokeWidth: 1.2,
              dashArray: [4, 4],
            ),
          ],
        ),
        borderData: FlBorderData(show: false),
        barTouchData: BarTouchData(enabled: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 48,
              interval: intervalInt.toDouble(),
              getTitlesWidget: (value, meta) {
                if (value == meta.min || value == meta.max) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Text(
                    AnalyticsEngine.formatCompactRupiahAxis(
                      value.round(),
                      isEn: strings.isEn,
                    ),
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: palette.textMuted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                );
              },
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              getTitlesWidget: (value, meta) {
                final idx = value.round();
                if ((value - idx).abs() > 0.01) {
                  return const SizedBox.shrink();
                }
                if (!AnalyticsEngine.shouldShowCashflowBottomLabel(
                  index: idx,
                  seriesLength: series.length,
                  granularity: granularity,
                )) {
                  return const SizedBox.shrink();
                }
                final label = granularity == CashflowGranularity.monthly
                    ? AnalyticsEngine.shortMonthLabel(
                        series[idx].month,
                        isEn: strings.isEn,
                      )
                    : series[idx].label;
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.visible,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: palette.textSecondary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < series.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  fromY: 0,
                  toY: series[i].netCashflow.toDouble(),
                  width: barWidth,
                  color: series[i].netCashflow >= 0
                      ? palette.positiveIndicator
                      : palette.deficitAlert,
                  borderRadius: series[i].netCashflow >= 0
                      ? const BorderRadius.vertical(top: Radius.circular(6))
                      : const BorderRadius.vertical(bottom: Radius.circular(6)),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildGrowthProjectionCard(
    AnalyticsSnapshot snapshot,
    AppPalette palette,
    AppStrings strings,
  ) {
    final engine = ref.read(analyticsEngineProvider);
    final projection = engine.calculateGrowthProjection(
      currentNetWorth: snapshot.currentNetWorth,
      averageMonthlyNet: snapshot.averageMonthlyNet,
      horizonMonths: _selectedProjectionHorizon,
      monthsToBreakEven: snapshot.monthsToBreakEven,
    );

    final customPillLabel = _isCustomProjectionHorizon
        ? '${strings.analyticsPeriodCustom} (${strings.horizonShortLabel(_selectedProjectionHorizon)})'
        : strings.analyticsPeriodCustom;

    return Container(
      key: const Key('growth_projection_card'),
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: palette.surfaceCard,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            strings.growthProjectionTitle,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            strings.growthProjectionSubtitle,
            style: TextStyle(
              fontSize: 12,
              color: palette.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final horizon in _projectionPresets)
                _SmoothOptionPill(
                  pillKey: Key('projection_horizon_$horizon'),
                  label: strings.horizonShortLabel(horizon),
                  selected: _selectedProjectionHorizon == horizon,
                  palette: palette,
                  onTap: () {
                    setState(() {
                      _selectedProjectionHorizon = horizon;
                    });
                  },
                ),
              _SmoothOptionPill(
                pillKey: const Key('projection_horizon_custom'),
                label: customPillLabel,
                icon: Icons.tune_rounded,
                selected: _isCustomProjectionHorizon,
                palette: palette,
                onTap: _openCustomHorizonSheet,
              ),
            ],
          ),
          const SizedBox(height: 16),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 108),
            child: Container(
              key: const Key('projection_estimate_summary_box'),
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: palette.backgroundCanvas,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: palette.surfaceBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          strings.estimateAheadLabel(
                            strings.horizonShortLabel(projection.months),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: palette.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _buildGrowthStatusBadge(
                        snapshot,
                        projection,
                        palette,
                        strings,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      key: const Key('projected_net_worth_amount'),
                      CurrencyFormatter.formatRupiah(
                        projection.projectedNetWorth,
                      ),
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: projection.projectedNetWorth < 0
                            ? palette.deficitAlert
                            : palette.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    strings.averageNetCashflowLabel(
                      '${snapshot.averageMonthlyNet > 0 ? '+' : ''}${CurrencyFormatter.formatRupiah(snapshot.averageMonthlyNet)}',
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: palette.textSecondary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 185,
            child: _buildProjectionLineChart(
              snapshot,
              projection,
              palette,
              strings,
            ),
          ),
          if (snapshot.isEarlyEstimate) ...[
            const SizedBox(height: 14),
            Container(
              key: const Key('early_estimate_banner'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: palette.warningBackground,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: palette.warningIndicator.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: palette.warningIndicator,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      snapshot.activeDataDays == 0
                          ? strings.earlyEstimateNoHistory
                          : strings.earlyEstimateShortHistory(
                              snapshot.activeDataDays,
                            ),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: palette.warningIndicator,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildGrowthStatusBadge(
    AnalyticsSnapshot snapshot,
    GrowthProjectionHorizon projection,
    AppPalette palette,
    AppStrings strings,
  ) {
    final permille = projection.growthPermille;
    if (permille != null) {
      final isPositive = permille >= 0;
      return Container(
        key: const Key('projection_growth_badge'),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isPositive
              ? palette.positiveBackground
              : palette.deficitBackground,
          borderRadius: BorderRadius.circular(100),
        ),
        child: Text(
          AnalyticsEngine.formatPermille(permille),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: isPositive ? palette.positiveIndicator : palette.deficitAlert,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      );
    }

    if (snapshot.currentNetWorth < 0 && projection.monthsToBreakEven != null) {
      return Container(
        key: const Key('projection_growth_badge'),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: palette.softContainer,
          borderRadius: BorderRadius.circular(100),
        ),
        child: Text(
          strings.breakEvenBadge(projection.monthsToBreakEven!),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: palette.softContainerText,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      );
    }

    final isRecovering = projection.averageMonthlyNet > 0;
    return Container(
      key: const Key('projection_growth_badge'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isRecovering ? palette.softContainer : palette.deficitBackground,
        borderRadius: BorderRadius.circular(100),
      ),
      child: Text(
        snapshot.currentNetWorth == 0
            ? strings.zeroBaseBadge
            : strings.needSurplusBadge,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: isRecovering ? palette.softContainerText : palette.deficitAlert,
        ),
      ),
    );
  }

  Widget _buildProjectionLineChart(
    AnalyticsSnapshot snapshot,
    GrowthProjectionHorizon projection,
    AppPalette palette,
    AppStrings strings,
  ) {
    // Normalisasi seluruh titik pada ruang X tetap 0..3 agar transisi Y & gradien
    // berjalan halus tanpa loncatan horizontal atau glitch saat horizon berubah.
    final currentNW = snapshot.currentNetWorth;
    final avgNet = snapshot.averageMonthlyNet;
    final prevMonthNW = currentNW - avgNet;
    final isSingleMonth = projection.months == 1;
    final midHorizonMonths = isSingleMonth ? 1 : (projection.months ~/ 2);
    final midNW = isSingleMonth
        ? currentNW + (avgNet ~/ 2)
        : currentNW + (avgNet * midHorizonMonths);
    final endNW = projection.projectedNetWorth;

    final values = [prevMonthNW, currentNW, midNW, endNW];
    var minVal = values.first;
    var maxVal = values.first;
    for (final v in values) {
      if (v < minVal) minVal = v;
      if (v > maxVal) maxVal = v;
    }

    final rawSpan = maxVal - minVal;
    final pad = max(100000, rawSpan ~/ 4);
    final minYInt = minVal - pad;
    final maxYInt = maxVal + pad <= minYInt ? minYInt + 200000 : maxVal + pad;
    final spanInt = max(100000, maxYInt - minYInt);
    final intervalInt = max(25000, spanInt ~/ 4);

    final projectionColor =
        avgNet >= 0 ? palette.positiveIndicator : palette.deficitAlert;

    return LineChart(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      LineChartData(
        minX: 0,
        maxX: 3,
        minY: minYInt.toDouble(),
        maxY: maxYInt.toDouble(),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: intervalInt.toDouble(),
          getDrawingHorizontalLine: (value) => FlLine(
            color: palette.surfaceBorder,
            strokeWidth: 1,
          ),
        ),
        borderData: FlBorderData(show: false),
        lineTouchData: const LineTouchData(enabled: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 48,
              interval: intervalInt.toDouble(),
              getTitlesWidget: (value, meta) {
                if (value == meta.min || value == meta.max) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Text(
                    AnalyticsEngine.formatCompactRupiahAxis(
                      value.round(),
                      isEn: strings.isEn,
                    ),
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: palette.textMuted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                );
              },
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: 1,
              reservedSize: 26,
              getTitlesWidget: (value, meta) {
                final step = value.round();
                if ((value - step).abs() > 0.01) {
                  return const SizedBox.shrink();
                }
                String label;
                switch (step) {
                  case 0:
                    label = strings.chartPastLabel;
                  case 1:
                    label = strings.chartNowLabel;
                  case 2:
                    label = isSingleMonth
                        ? strings.chartHalfMonthOffsetLabel
                        : strings.chartHorizonOffsetLabel(midHorizonMonths);
                  case 3:
                    label = strings.chartHorizonOffsetLabel(projection.months);
                  default:
                    return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: palette.textSecondary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: [
              FlSpot(0, prevMonthNW.toDouble()),
              FlSpot(1, currentNW.toDouble()),
            ],
            isCurved: false,
            color: palette.primaryAction,
            barWidth: 3,
            dotData: const FlDotData(show: true),
          ),
          LineChartBarData(
            spots: [
              FlSpot(1, currentNW.toDouble()),
              FlSpot(2, midNW.toDouble()),
              FlSpot(3, endNW.toDouble()),
            ],
            isCurved: false,
            color: projectionColor,
            barWidth: 3,
            dashArray: [6, 4],
            dotData: const FlDotData(show: true),
            belowBarData: BarAreaData(
              show: true,
              color: projectionColor.withValues(alpha: 0.08),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryBreakdownSection(
    AnalyticsSnapshot snapshot,
    AppPalette palette,
    AppStrings strings,
  ) {
    final breakdowns = snapshot.categoryBreakdowns;
    final periodTitle = _periodShortTitle(snapshot, strings);

    return Container(
      key: const Key('category_breakdown_card'),
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: palette.surfaceCard,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            strings.categoryBreakdownTitleForPeriod(periodTitle),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            strings.categoryBreakdownSubtitle,
            style: TextStyle(
              fontSize: 12,
              color: palette.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          if (breakdowns.isEmpty)
            _buildEmptySectionState(
              key: const Key('category_breakdown_empty_state'),
              icon: Icons.pie_chart_outline_rounded,
              title: strings.noExpenseTitle,
              subtitle: strings.noExpenseSubtitle,
              palette: palette,
            )
          else
            Column(
              children: [
                for (var index = 0; index < breakdowns.length; index++) ...[
                  if (index > 0) const SizedBox(height: 14),
                  Builder(
                    builder: (context) {
                      final item = breakdowns[index];
                      final progress =
                          (item.sharePermille.clamp(0, 1000)) / 1000.0;
                      final percentText = AnalyticsEngine.formatPermille(
                        item.sharePermille,
                        showPlusSign: false,
                      );

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: palette.softContainer,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  _getCategoryIcon(
                                    item.categoryId,
                                    item.categoryIcon,
                                  ),
                                  size: 16,
                                  color: palette.softContainerText,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  strings.categoryDisplayName(
                                    item.categoryId,
                                    item.categoryName,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: palette.textPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    '${CurrencyFormatter.formatRupiah(item.totalAmount)} ($percentText)',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: palette.textPrimary,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(100),
                            child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 7,
                              backgroundColor: palette.softContainer,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                palette.primaryAction,
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildEmptySectionState({
    required Key key,
    required IconData icon,
    required String title,
    required String subtitle,
    required AppPalette palette,
  }) {
    return Container(
      key: key,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
      decoration: BoxDecoration(
        color: palette.backgroundCanvas,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.surfaceBorder),
      ),
      child: Column(
        children: [
          Icon(icon, size: 32, color: palette.textMuted),
          const SizedBox(height: 8),
          Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              color: palette.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Pil pemilih halus tanpa checkmark & tanpa border (`BorderSide.none`) dengan
/// ukuran stabil agar bebas tumpang tindih teks saat transisi pilihan.
class _SmoothOptionPill extends StatelessWidget {
  final Key pillKey;
  final String label;
  final IconData? icon;
  final bool selected;
  final AppPalette palette;
  final VoidCallback onTap;

  const _SmoothOptionPill({
    required this.pillKey,
    required this.label,
    this.icon,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final selectedFg = palette.isDark ? const Color(0xFF081E2E) : Colors.white;
    final fgColor = selected ? selectedFg : palette.softContainerText;
    final bgColor = selected ? palette.primaryAction : palette.softContainer;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: pillKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 14, color: fgColor),
                const SizedBox(width: 5),
              ],
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: fgColor,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                child: Text(label),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CustomProjectionHorizonSheet extends StatefulWidget {
  final int initialMonths;

  const _CustomProjectionHorizonSheet({
    required this.initialMonths,
  });

  @override
  State<_CustomProjectionHorizonSheet> createState() =>
      _CustomProjectionHorizonSheetState();
}

class _CustomProjectionHorizonSheetState
    extends State<_CustomProjectionHorizonSheet> {
  late int _months;
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _months = widget.initialMonths.clamp(
      AnalyticsEngine.minProjectionHorizonMonths,
      AnalyticsEngine.maxProjectionHorizonMonths,
    );
    _controller = TextEditingController(text: _months.toString());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int? get _parsedValidMonths {
    final raw = _controller.text.trim();
    if (raw.isEmpty) return null;
    final parsed = int.tryParse(raw);
    if (parsed == null ||
        parsed < AnalyticsEngine.minProjectionHorizonMonths ||
        parsed > AnalyticsEngine.maxProjectionHorizonMonths) {
      return null;
    }
    return parsed;
  }

  void _updateFromSlider(double value) {
    final next = value.round().clamp(
          AnalyticsEngine.minProjectionHorizonMonths,
          AnalyticsEngine.maxProjectionHorizonMonths,
        );
    setState(() {
      _months = next;
      _controller.text = next.toString();
      _controller.selection = TextSelection.fromPosition(
        TextPosition(offset: _controller.text.length),
      );
    });
  }

  void _updateFromInput(String raw) {
    final parsed = int.tryParse(raw.trim());
    setState(() {
      if (parsed != null &&
          parsed >= AnalyticsEngine.minProjectionHorizonMonths &&
          parsed <= AnalyticsEngine.maxProjectionHorizonMonths) {
        _months = parsed;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final strings = AppStrings.of(context);
    final validMonths = _parsedValidMonths;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        key: const Key('custom_horizon_sheet'),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: palette.surfaceBorder,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    strings.customHorizonSheetTitle,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: palette.textPrimary,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(
                    Icons.close_rounded,
                    color: palette.textSecondary,
                  ),
                  tooltip: strings.closeTooltip,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              strings.customHorizonSheetSubtitle,
              style: TextStyle(
                fontSize: 12.5,
                color: palette.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: palette.softContainer,
                borderRadius: BorderRadius.circular(AppRadii.control),
              ),
              child: Text(
                key: const Key('custom_horizon_summary_text'),
                strings.customHorizonDurationSummary(_months),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: palette.softContainerText,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Slider(
              key: const Key('custom_horizon_slider'),
              value: _months.toDouble(),
              min: AnalyticsEngine.minProjectionHorizonMonths.toDouble(),
              max: AnalyticsEngine.maxProjectionHorizonMonths.toDouble(),
              divisions: AnalyticsEngine.maxProjectionHorizonMonths -
                  AnalyticsEngine.minProjectionHorizonMonths,
              label: strings.horizonShortLabel(_months),
              activeColor: palette.primaryAction,
              onChanged: _updateFromSlider,
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('custom_horizon_input'),
              controller: _controller,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(2),
              ],
              onChanged: _updateFromInput,
              decoration: InputDecoration(
                labelText: strings.customHorizonMonthsInputLabel,
                errorText:
                    validMonths == null ? strings.customHorizonRangeError : null,
                suffixText: strings.isEn ? 'mo' : 'bln',
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(strings.cancelButton),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    key: const Key('btn_apply_custom_horizon'),
                    onPressed: validMonths == null
                        ? null
                        : () => Navigator.of(context).pop(validMonths),
                    child: Text(strings.customHorizonApplyButton),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
