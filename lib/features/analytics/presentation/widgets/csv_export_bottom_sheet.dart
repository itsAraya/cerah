import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/preferences/app_preferences_provider.dart';
import '../../../../core/providers/finance_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/csv_export_service.dart';

Future<void> showCsvExportBottomSheet(BuildContext context) {
  final palette = AppPalette.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: palette.surfaceCard,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.sheet)),
    ),
    builder: (context) => const CsvExportBottomSheet(),
  );
}

class CsvExportBottomSheet extends ConsumerStatefulWidget {
  const CsvExportBottomSheet({super.key});

  @override
  ConsumerState<CsvExportBottomSheet> createState() =>
      _CsvExportBottomSheetState();
}

class _CsvExportBottomSheetState extends ConsumerState<CsvExportBottomSheet> {
  CsvExportPeriod _selectedPeriod = CsvExportPeriod.monthly;
  bool _isExporting = false;

  Key _chipKeyForPeriod(CsvExportPeriod period) {
    switch (period) {
      case CsvExportPeriod.weekly:
        return const Key('csv_period_chip_weekly');
      case CsvExportPeriod.monthly:
        return const Key('csv_period_chip_monthly');
      case CsvExportPeriod.yearly:
        return const Key('csv_period_chip_yearly');
      case CsvExportPeriod.all:
        return const Key('csv_period_chip_all');
    }
  }

  String _periodLabel(CsvExportPeriod period, AppStrings strings) {
    if (!strings.isEn) return period.label;
    switch (period) {
      case CsvExportPeriod.weekly:
        return '1 Week';
      case CsvExportPeriod.monthly:
        return '1 Month';
      case CsvExportPeriod.yearly:
        return '1 Year';
      case CsvExportPeriod.all:
        return 'All Data';
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appPreferencesProvider);
    final strings = AppStrings.of(context);
    final palette = AppPalette.of(context);

    final transactionsAsync = ref.watch(allTransactionsStreamProvider);
    final accountsAsync = ref.watch(accountsStreamProvider);
    final pocketsAsync = ref.watch(pocketsStreamProvider);
    final categoriesAsync = ref.watch(categoriesStreamProvider);
    final csvService = ref.watch(csvExportServiceProvider);
    final nowTimestamp = ref.watch(transactionClockProvider)();

    final allTransactions = transactionsAsync.value ?? const [];
    final accounts = accountsAsync.value ?? const [];
    final pockets = pocketsAsync.value ?? const [];
    final categories = categoriesAsync.value ?? const [];

    final filteredTransactions = csvService.filterTransactions(
      transactions: allTransactions,
      period: _selectedPeriod,
      nowTimestamp: nowTimestamp,
    );
    final matchingCount = filteredTransactions.length;
    final fileName = csvService.buildFileName(
      period: _selectedPeriod,
      nowTimestamp: nowTimestamp,
    );
    final canExport = matchingCount > 0 && !_isExporting;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: palette.surfaceBorder,
                  borderRadius: BorderRadius.circular(100),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: palette.softContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.table_chart_rounded,
                    color: palette.primaryAction,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings.csvExportTitle,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: palette.textPrimary,
                        ),
                      ),
                      Text(
                        strings.csvExportSubtitle,
                        style: TextStyle(
                          fontSize: 12,
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  tooltip: strings.closeTooltip,
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    Icons.close_rounded,
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              strings.selectTimeRangeLabel,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final period in CsvExportPeriod.values)
                  ChoiceChip(
                    key: _chipKeyForPeriod(period),
                    side: BorderSide.none,
                    label: Text(_periodLabel(period, strings)),
                    selected: _selectedPeriod == period,
                    selectedColor: palette.primaryAction,
                    backgroundColor: palette.softContainer,
                    checkmarkColor:
                        palette.isDark ? const Color(0xFF081E2E) : Colors.white,
                    labelStyle: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: _selectedPeriod == period
                          ? (palette.isDark
                              ? const Color(0xFF081E2E)
                              : Colors.white)
                          : palette.softContainerText,
                    ),
                    onSelected: (_) {
                      setState(() {
                        _selectedPeriod = period;
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: matchingCount > 0
                    ? palette.backgroundCanvas
                    : palette.deficitBackground.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(AppRadii.card),
                border: Border.all(
                  color: matchingCount > 0
                      ? palette.surfaceBorder
                      : palette.deficitBorder,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        matchingCount > 0
                            ? Icons.check_circle_rounded
                            : Icons.info_outline_rounded,
                        size: 18,
                        color: matchingCount > 0
                            ? palette.positiveIndicator
                            : palette.deficitAlert,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          key: const Key('csv_preview_count_text'),
                          matchingCount > 0
                              ? strings.csvReadyCount(matchingCount)
                              : strings.csvEmptyRangeText,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: matchingCount > 0
                                ? palette.textPrimary
                                : palette.deficitAlert,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    strings.csvFileNameLabel(fileName),
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.textSecondary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Format RFC 4180 • Kolom: date, time, type, amount_idr, signed_cashflow_idr, category, account, account_type, pocket, is_primary_income, merchant_or_note',
                    style: TextStyle(
                      fontSize: 11,
                      color: palette.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('btn_export_csv_file'),
                onPressed: canExport
                    ? () => _handleExportFile(
                          fileName: fileName,
                          csvContent: csvService.generateCsv(
                            transactions: allTransactions,
                            accounts: accounts,
                            pockets: pockets,
                            categories: categories,
                            period: _selectedPeriod,
                            nowTimestamp: nowTimestamp,
                          ),
                        )
                    : null,
                icon: _isExporting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.download_rounded, size: 18),
                label: Text(strings.saveOrShareCsvButton),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                key: const Key('btn_copy_csv_clipboard'),
                onPressed: canExport
                    ? () => _handleCopyClipboard(
                          matchingCount: matchingCount,
                          csvContent: csvService.generateCsv(
                            transactions: allTransactions,
                            accounts: accounts,
                            pockets: pockets,
                            categories: categories,
                            period: _selectedPeriod,
                            nowTimestamp: nowTimestamp,
                          ),
                        )
                    : null,
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: Text(strings.copyCsvTextButton),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleExportFile({
    required String fileName,
    required String csvContent,
  }) async {
    setState(() => _isExporting = true);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final navigator = Navigator.of(context);
    final palette = AppPalette.of(context);
    try {
      final exporter = ref.read(csvFileExporterProvider);
      final result = await exporter.exportCsvFile(
        fileName: fileName,
        csvContent: csvContent,
      );
      if (!mounted) return;
      navigator.pop();
      messenger?.showSnackBar(
        SnackBar(
          content: Text(result.message),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isExporting = false);
      messenger?.showSnackBar(
        SnackBar(
          content: Text('Gagal mengekspor CSV: $e'),
          backgroundColor: palette.deficitAlert,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _handleCopyClipboard({
    required int matchingCount,
    required String csvContent,
  }) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final navigator = Navigator.of(context);
    final palette = AppPalette.of(context);
    try {
      final exporter = ref.read(csvFileExporterProvider);
      await exporter.copyCsvToClipboard(csvContent);
      if (!mounted) return;
      navigator.pop();
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            'Teks CSV ($matchingCount transaksi) berhasil disalin ke Clipboard',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      messenger?.showSnackBar(
        SnackBar(
          content: Text('Gagal menyalin CSV: $e'),
          backgroundColor: palette.deficitAlert,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }
}
