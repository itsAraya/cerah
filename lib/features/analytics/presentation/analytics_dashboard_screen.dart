import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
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
  int _selectedCashflowMonths = 6; // 3 | 6 | 12
  int _selectedProjectionHorizon = 12; // 3 | 6 | 12 | 36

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

  @override
  Widget build(BuildContext context) {
    ref.watch(appPreferencesProvider);
    final strings = AppStrings.of(context);
    final palette = AppPalette.of(context);
    final snapshotAsync =
        ref.watch(analyticsSnapshotProvider(_selectedCashflowMonths));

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

  Widget _buildNetWorthAndCashflowHero(
    AnalyticsSnapshot snapshot,
    AppPalette palette,
    AppStrings strings,
  ) {
    final isNegativeNetWorth = snapshot.currentNetWorth < 0;
    final savingsRate = snapshot.periodSavingsRatePermille;
    final isPositiveSavings = (savingsRate ?? 0) >= 0;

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
                  label: strings.periodIncomeLabel(snapshot.monthsWindow),
                  amount: snapshot.periodTotalIncome,
                  color: palette.positiveIndicator,
                  prefix: '+',
                  palette: palette,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildCashflowMetricItem(
                  label: strings.periodExpenseLabel(snapshot.monthsWindow),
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
    final hasAnyDataInWindow = snapshot.monthlySeries.any(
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
          Text(
            strings.monthlyCashflowChartTitle,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            strings.monthlyCashflowChartSubtitle,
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
              for (final months in const [3, 6, 12])
                ChoiceChip(
                  key: Key('cashflow_range_$months'),
                  side: BorderSide.none,
                  label: Text(strings.horizonShortLabel(months)),
                  selected: _selectedCashflowMonths == months,
                  selectedColor: palette.primaryAction,
                  backgroundColor: palette.softContainer,
                  checkmarkColor:
                      palette.isDark ? const Color(0xFF081E2E) : Colors.white,
                  visualDensity: VisualDensity.compact,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _selectedCashflowMonths == months
                        ? (palette.isDark
                            ? const Color(0xFF081E2E)
                            : Colors.white)
                        : palette.softContainerText,
                  ),
                  onSelected: (_) {
                    setState(() {
                      _selectedCashflowMonths = months;
                    });
                  },
                ),
            ],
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
                snapshot.monthlySeries,
                palette,
                strings,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCashflowBarChart(
    List<MonthlyCashflowPoint> series,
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

    final barWidth =
        series.length >= 12 ? 12.0 : (series.length >= 6 ? 18.0 : 26.0);

    return BarChart(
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
              reservedSize: 26,
              getTitlesWidget: (value, meta) {
                final idx = value.round();
                if (!AnalyticsEngine.shouldShowCashflowBottomLabel(
                  index: idx,
                  seriesLength: series.length,
                )) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    AnalyticsEngine.shortMonthLabel(
                      series[idx].month,
                      isEn: strings.isEn,
                    ),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: palette.textSecondary,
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
    final projection =
        snapshot.projectionsByHorizon[_selectedProjectionHorizon] ??
        GrowthProjectionHorizon(
          months: _selectedProjectionHorizon,
          currentNetWorth: snapshot.currentNetWorth,
          averageMonthlyNet: snapshot.averageMonthlyNet,
          projectedDelta:
              snapshot.averageMonthlyNet * _selectedProjectionHorizon,
          projectedNetWorth: snapshot.currentNetWorth +
              (snapshot.averageMonthlyNet * _selectedProjectionHorizon),
          growthPermille: null,
          monthsToBreakEven: snapshot.monthsToBreakEven,
        );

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
              for (final horizon in AnalyticsEngine.defaultHorizons)
                ChoiceChip(
                  key: Key('projection_horizon_$horizon'),
                  side: BorderSide.none,
                  label: Text(strings.horizonShortLabel(horizon)),
                  selected: _selectedProjectionHorizon == horizon,
                  selectedColor: palette.primaryAction,
                  backgroundColor: palette.softContainer,
                  checkmarkColor:
                      palette.isDark ? const Color(0xFF081E2E) : Colors.white,
                  visualDensity: VisualDensity.compact,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _selectedProjectionHorizon == horizon
                        ? (palette.isDark
                            ? const Color(0xFF081E2E)
                            : Colors.white)
                        : palette.softContainerText,
                  ),
                  onSelected: (_) {
                    setState(() {
                      _selectedProjectionHorizon = horizon;
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: palette.backgroundCanvas,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: palette.surfaceBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      strings.estimateAheadLabel(
                        strings.horizonShortLabel(_selectedProjectionHorizon),
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: palette.textSecondary,
                      ),
                    ),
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
    final currentNW = snapshot.currentNetWorth;
    final avgNet = snapshot.averageMonthlyNet;
    final prevMonthNW = currentNW - avgNet;
    final midHorizonMonths = max(1, projection.months ~/ 2);
    final midNW = currentNW + (avgNet * midHorizonMonths);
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
                String label;
                switch (step) {
                  case 0:
                    label = strings.chartPastLabel;
                  case 1:
                    label = strings.chartNowLabel;
                  case 2:
                    label = strings.chartHorizonOffsetLabel(midHorizonMonths);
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
            strings.categoryBreakdownTitle(snapshot.monthsWindow),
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
