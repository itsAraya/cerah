import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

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
        return Icons.shopping_bag_rounded;
      case 'cat_keluarga':
        return Icons.group_rounded;
      case 'cat_cicilan':
        return Icons.receipt_long_rounded;
      case 'cat_gaji':
        return Icons.payments_rounded;
      default:
        if (iconName.contains('restaurant')) return Icons.restaurant_rounded;
        if (iconName.contains('commute')) return Icons.commute_rounded;
        if (iconName.contains('shopping')) return Icons.shopping_bag_rounded;
        return Icons.category_rounded;
    }
  }

  String _horizonLabel(int months) {
    switch (months) {
      case 3:
        return '3 Bln';
      case 6:
        return '6 Bln';
      case 12:
        return '1 Thn';
      case 36:
        return '3 Thn';
      default:
        return '$months Bln';
    }
  }

  @override
  Widget build(BuildContext context) {
    final snapshotAsync =
        ref.watch(analyticsSnapshotProvider(_selectedCashflowMonths));

    return Scaffold(
      backgroundColor: AppColors.backgroundCanvas,
      appBar: AppBar(
        title: const Text('Analitik & Proyeksi'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton(
              key: const Key('btn_open_csv_export_sheet'),
              onPressed: () => showCsvExportBottomSheet(context),
              tooltip: 'Ekspor CSV',
              style: IconButton.styleFrom(
                backgroundColor: AppColors.surfaceCard,
                foregroundColor: AppColors.primaryAction,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.control),
                  side: const BorderSide(color: AppColors.surfaceBorder),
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
              _buildNetWorthAndCashflowHero(snapshot),
              const SizedBox(height: 20),
              _buildMonthlyCashflowChartCard(snapshot),
              const SizedBox(height: 20),
              _buildGrowthProjectionCard(snapshot),
              const SizedBox(height: 20),
              _buildCategoryBreakdownSection(snapshot),
              const SizedBox(height: 28),
            ],
          ),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Text('Gagal memuat analitik: $err'),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 1. KARTU RINGKASAN NET WORTH & ARUS KAS
  // ===========================================================================
  Widget _buildNetWorthAndCashflowHero(AnalyticsSnapshot snapshot) {
    final isNegativeNetWorth = snapshot.currentNetWorth < 0;
    final savingsRate = snapshot.periodSavingsRatePermille;
    final isPositiveSavings = (savingsRate ?? 0) >= 0;

    return Container(
      key: const Key('analytics_net_worth_card'),
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppRadii.hero),
        border: Border.all(
          color: isNegativeNetWorth
              ? AppColors.deficitBorder
              : AppColors.surfaceBorder,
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
              const Text(
                'Kekayaan Bersih Saat Ini',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary,
                ),
              ),
              _buildSavingsRatePill(savingsRate, isPositiveSavings),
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
                    ? AppColors.deficitAlert
                    : AppColors.textPrimary,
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
                'Aset Likuid: ${CurrencyFormatter.formatRupiah(snapshot.totalLiquidAssets)}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                'Utang PayLater: ${CurrencyFormatter.formatRupiah(snapshot.totalLiabilityBalance)}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: snapshot.totalLiabilityBalance > 0
                      ? AppColors.deficitAlert
                      : AppColors.textSecondary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Divider(color: AppColors.surfaceBorder, height: 1),
          ),
          Row(
            children: [
              Expanded(
                child: _buildCashflowMetricItem(
                  label: 'Pemasukan (${snapshot.monthsWindow} Bln)',
                  amount: snapshot.periodTotalIncome,
                  color: AppColors.positiveIndicator,
                  prefix: '+',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildCashflowMetricItem(
                  label: 'Pengeluaran (${snapshot.monthsWindow} Bln)',
                  amount: snapshot.periodTotalExpense,
                  color: AppColors.textPrimary,
                  prefix: '-',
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
                  ? AppColors.softContainer
                  : AppColors.deficitBackground,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    snapshot.periodNetCashflow >= 0
                        ? 'Surplus Periode Ini'
                        : 'Defisit Periode Ini',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: snapshot.periodNetCashflow >= 0
                          ? AppColors.softContainerText
                          : AppColors.deficitAlert,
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
                            ? AppColors.softContainerText
                            : AppColors.deficitAlert,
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

  Widget _buildSavingsRatePill(int? savingsRatePermille, bool isPositive) {
    final Color bgColor;
    final Color textColor;
    final String label;

    if (savingsRatePermille == null) {
      bgColor = AppColors.softContainer;
      textColor = AppColors.softContainerText;
      label = 'Savings Rate: —';
    } else if (isPositive) {
      bgColor = const Color(0xFFD1FAE5);
      textColor = AppColors.positiveIndicator;
      label =
          'Savings Rate: ${AnalyticsEngine.formatPermille(savingsRatePermille)}';
    } else {
      bgColor = AppColors.deficitBackground;
      textColor = AppColors.deficitAlert;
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
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppColors.textMuted,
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

  // ===========================================================================
  // 2. DIAGRAM ARUS KAS PLUS / MINUS (BAR CHART)
  // ===========================================================================
  Widget _buildMonthlyCashflowChartCard(AnalyticsSnapshot snapshot) {
    final hasAnyDataInWindow = snapshot.monthlySeries.any(
      (p) => p.totalIncome > 0 || p.totalExpense > 0,
    );

    return Container(
      key: const Key('monthly_cashflow_chart_card'),
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Diagram Arus Kas Bulanan',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Surplus hijau vs defisit merah (tanpa transfer internal)',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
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
                  label: Text(_horizonLabel(months)),
                  selected: _selectedCashflowMonths == months,
                  selectedColor: AppColors.primaryAction,
                  backgroundColor: AppColors.softContainer,
                  checkmarkColor: Colors.white,
                  visualDensity: VisualDensity.compact,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _selectedCashflowMonths == months
                        ? Colors.white
                        : AppColors.softContainerText,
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
              title: 'Belum Ada Data Arus Kas',
              subtitle:
                  'Catat pemasukan atau pengeluaran untuk melihat diagram surplus/defisit bulanan.',
            )
          else
            SizedBox(
              height: 210,
              child: _buildCashflowBarChart(snapshot.monthlySeries),
            ),
        ],
      ),
    );
  }

  Widget _buildCashflowBarChart(List<MonthlyCashflowPoint> series) {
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

    final barWidth = series.length >= 12 ? 12.0 : (series.length >= 6 ? 18.0 : 26.0);

    return BarChart(
      BarChartData(
        minY: paddedMinInt.toDouble(),
        maxY: safeMaxInt.toDouble(),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: intervalInt.toDouble(),
          getDrawingHorizontalLine: (value) => FlLine(
            color: AppColors.surfaceBorder,
            strokeWidth: 1,
          ),
        ),
        extraLinesData: ExtraLinesData(
          horizontalLines: [
            HorizontalLine(
              y: 0,
              color: AppColors.textMuted,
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
                    AnalyticsEngine.formatCompactRupiahAxis(value.round()),
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMuted,
                      fontFeatures: [FontFeature.tabularFigures()],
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
                if (idx < 0 || idx >= series.length) {
                  return const SizedBox.shrink();
                }
                // Untuk 12 bulan di layar 360dp, tampilkan tiap 2 bulan agar tidak berhimpitan
                if (series.length >= 12 && idx.isOdd && idx != series.length - 1) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    series[idx].label,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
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
                      ? AppColors.positiveIndicator
                      : AppColors.deficitAlert,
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

  // ===========================================================================
  // 3. KARTU PROYEKSI PERTUMBUHAN ("JIKA POLA INI BERLANJUT")
  // ===========================================================================
  Widget _buildGrowthProjectionCard(AnalyticsSnapshot snapshot) {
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
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Proyeksi Pertumbuhan',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Jika pola arus kas bersih ini berlanjut ke depan',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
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
                  label: Text(_horizonLabel(horizon)),
                  selected: _selectedProjectionHorizon == horizon,
                  selectedColor: AppColors.primaryAction,
                  backgroundColor: AppColors.softContainer,
                  checkmarkColor: Colors.white,
                  visualDensity: VisualDensity.compact,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _selectedProjectionHorizon == horizon
                        ? Colors.white
                        : AppColors.softContainerText,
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
              color: AppColors.backgroundCanvas,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.surfaceBorder),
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
                      'Estimasi ${_horizonLabel(_selectedProjectionHorizon)} ke Depan',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    _buildGrowthStatusBadge(snapshot, projection),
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
                          ? AppColors.deficitAlert
                          : AppColors.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Rata-rata arus kas bersih: ${snapshot.averageMonthlyNet > 0 ? '+' : ''}${CurrencyFormatter.formatRupiah(snapshot.averageMonthlyNet)} / bln',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 185,
            child: _buildProjectionLineChart(snapshot, projection),
          ),
          if (snapshot.isEarlyEstimate) ...[
            const SizedBox(height: 14),
            Container(
              key: const Key('early_estimate_banner'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.warningIndicator.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.auto_awesome_rounded,
                    size: 16,
                    color: AppColors.warningIndicator,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      snapshot.activeDataDays == 0
                          ? 'Estimasi awal: belum ada histori transaksi. Proyeksi akan menyesuaikan otomatis saat transaksi tercatat.'
                          : 'Estimasi awal (${snapshot.activeDataDays} hari data aktif < 30 hari): rata-rata bulanan dinormalisasi aman agar tidak bias di minggu pertama.',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.warningIndicator,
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
  ) {
    final permille = projection.growthPermille;
    if (permille != null) {
      final isPositive = permille >= 0;
      return Container(
        key: const Key('projection_growth_badge'),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isPositive
              ? const Color(0xFFD1FAE5)
              : AppColors.deficitBackground,
          borderRadius: BorderRadius.circular(100),
        ),
        child: Text(
          AnalyticsEngine.formatPermille(permille),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: isPositive
                ? AppColors.positiveIndicator
                : AppColors.deficitAlert,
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
          color: AppColors.softContainer,
          borderRadius: BorderRadius.circular(100),
        ),
        child: Text(
          'Titik Impas ~${projection.monthsToBreakEven} bln',
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: AppColors.softContainerText,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      );
    }

    final isRecovering = projection.averageMonthlyNet > 0;
    return Container(
      key: const Key('projection_growth_badge'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isRecovering
            ? AppColors.softContainer
            : AppColors.deficitBackground,
        borderRadius: BorderRadius.circular(100),
      ),
      child: Text(
        snapshot.currentNetWorth == 0
            ? 'Basis Awal Rp 0'
            : 'Perlu Surplus Arus Kas',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: isRecovering
              ? AppColors.softContainerText
              : AppColors.deficitAlert,
        ),
      ),
    );
  }

  Widget _buildProjectionLineChart(
    AnalyticsSnapshot snapshot,
    GrowthProjectionHorizon projection,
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

    final projectionColor = avgNet >= 0
        ? AppColors.positiveIndicator
        : AppColors.deficitAlert;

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
            color: AppColors.surfaceBorder,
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
                    AnalyticsEngine.formatCompactRupiahAxis(value.round()),
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMuted,
                      fontFeatures: [FontFeature.tabularFigures()],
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
                    label = 'Lalu';
                  case 1:
                    label = 'Kini';
                  case 2:
                    label = '+${midHorizonMonths}B';
                  case 3:
                    label = '+${projection.months}B';
                  default:
                    return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        lineBarsData: [
          // Garis Aktual (Lalu -> Kini)
          LineChartBarData(
            spots: [
              FlSpot(0, prevMonthNW.toDouble()),
              FlSpot(1, currentNW.toDouble()),
            ],
            isCurved: false,
            color: AppColors.primaryAction,
            barWidth: 3,
            dotData: const FlDotData(show: true),
          ),
          // Garis Proyeksi Putus-Putus (Kini -> Pertengahan -> Horizon Akhir)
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

  // ===========================================================================
  // 4. RINCIAN PENGELUARAN PER KATEGORI
  // ===========================================================================
  Widget _buildCategoryBreakdownSection(AnalyticsSnapshot snapshot) {
    final breakdowns = snapshot.categoryBreakdowns;

    return Container(
      key: const Key('category_breakdown_card'),
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Rincian Pengeluaran per Kategori (${snapshot.monthsWindow} Bln)',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Diurutkan dari porsi pengeluaran terbesar',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          if (breakdowns.isEmpty)
            _buildEmptySectionState(
              key: const Key('category_breakdown_empty_state'),
              icon: Icons.pie_chart_outline_rounded,
              title: 'Belum Ada Pengeluaran',
              subtitle:
                  'Sebaran pengeluaran per kategori akan muncul setelah ada transaksi keluar.',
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
                                  color: AppColors.softContainer,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  _getCategoryIcon(
                                    item.categoryId,
                                    item.categoryIcon,
                                  ),
                                  size: 16,
                                  color: AppColors.softContainerText,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  item.categoryName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    '${CurrencyFormatter.formatRupiah(item.totalAmount)} ($percentText)',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.textPrimary,
                                      fontFeatures: [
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
                              backgroundColor: AppColors.softContainer,
                              valueColor:
                                  const AlwaysStoppedAnimation<Color>(
                                AppColors.primaryAction,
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
  }) {
    return Container(
      key: key,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.backgroundCanvas,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Column(
        children: [
          Icon(icon, size: 32, color: AppColors.textMuted),
          const SizedBox(height: 8),
          Text(
            title,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
