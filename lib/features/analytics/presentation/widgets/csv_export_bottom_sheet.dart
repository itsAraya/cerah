import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/providers/finance_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/csv_export_service.dart';

Future<void> showCsvExportBottomSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surfaceCard,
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

  @override
  Widget build(BuildContext context) {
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
                  color: AppColors.surfaceBorder,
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
                    color: AppColors.softContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.table_chart_rounded,
                    color: AppColors.primaryAction,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Ekspor CSV Ramah AI',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        'Siap dianalisis di ChatGPT, Claude, Gemini, atau Excel',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  tooltip: 'Tutup',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const Text(
              'Pilih Rentang Waktu',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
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
                    label: Text(period.label),
                    selected: _selectedPeriod == period,
                    selectedColor: AppColors.primaryAction,
                    backgroundColor: AppColors.softContainer,
                    checkmarkColor: Colors.white,
                    labelStyle: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: _selectedPeriod == period
                          ? Colors.white
                          : AppColors.softContainerText,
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
                    ? AppColors.backgroundCanvas
                    : AppColors.deficitBackground.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(AppRadii.card),
                border: Border.all(
                  color: matchingCount > 0
                      ? AppColors.surfaceBorder
                      : AppColors.deficitBorder,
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
                            ? AppColors.positiveIndicator
                            : AppColors.deficitAlert,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          key: const Key('csv_preview_count_text'),
                          matchingCount > 0
                              ? '$matchingCount transaksi siap diekspor'
                              : 'Belum ada transaksi pada rentang waktu ini',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: matchingCount > 0
                                ? AppColors.textPrimary
                                : AppColors.deficitAlert,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Nama file: $fileName',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Format RFC 4180 • Kolom: date, time, type, amount_idr, signed_cashflow_idr, category, account, account_type, pocket, is_primary_income, merchant_or_note',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.textMuted,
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
                label: const Text('Simpan / Bagikan File .CSV'),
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
                label: const Text('Salin Teks CSV'),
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
          backgroundColor: AppColors.deficitAlert,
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
          backgroundColor: AppColors.deficitAlert,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }
}
