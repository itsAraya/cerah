import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/providers/finance_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/cerah_snackbar.dart';
import '../data/backup_file_handler.dart';
import '../domain/backup_models.dart';

class BackupRestoreScreen extends ConsumerStatefulWidget {
  const BackupRestoreScreen({super.key});

  @override
  ConsumerState<BackupRestoreScreen> createState() =>
      _BackupRestoreScreenState();
}

class _BackupRestoreScreenState extends ConsumerState<BackupRestoreScreen> {
  bool _isProcessing = false;
  bool _isAwaitingConfirmation = false;
  String? _activeAction; // 'export' | 'import'

  Future<void> _handleExport() async {
    if (_isProcessing) return;
    final strings = AppStrings.of(context);

    setState(() {
      _isProcessing = true;
      _activeAction = 'export';
    });

    try {
      final service = ref.read(backupServiceProvider);
      final handler = ref.read(backupFileHandlerProvider);

      final nowMs = service.clock();
      final fileName = service.buildBackupFileName(timestampMs: nowMs);
      final jsonContent = await service.exportToJson(exportedAtMs: nowMs);
      if (!mounted) return;

      final result = await handler.exportBackupFile(
        fileName: fileName,
        jsonContent: jsonContent,
      );
      if (!mounted) return;

      if (result.isCancelled) return;

      final message = result.sharedViaSheet
          ? strings.backupExportSharedSnackbar(result.fileName ?? fileName)
          : strings.backupExportSavedSnackbar(
              result.filePath ?? result.fileName ?? fileName,
            );

      showCerahSnackBar(
        context,
        message: message,
        tone: CerahSnackBarTone.success,
        icon: Icons.check_circle_outline_rounded,
      );
    } catch (e) {
      if (!mounted) return;
      showCerahSnackBar(
        context,
        message: strings.backupExportFailedSnackbar(e),
        tone: CerahSnackBarTone.error,
        duration: const Duration(seconds: 4),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _activeAction = null;
        });
      }
    }
  }

  Future<void> _handleImport() async {
    if (_isProcessing) return;
    final strings = AppStrings.of(context);

    setState(() {
      _isProcessing = true;
      _activeAction = 'import';
    });

    try {
      final service = ref.read(backupServiceProvider);
      final handler = ref.read(backupFileHandlerProvider);

      final picked = await handler.pickBackupJsonFile();
      if (!mounted) return;
      if (picked == null) return;

      final validation = service.validateBackupJson(picked.content);
      if (!validation.isValid ||
          validation.payload == null ||
          validation.preview == null) {
        showCerahSnackBar(
          context,
          message: _mapValidationError(
            strings,
            validation.errorCode ?? BackupValidationErrorCode.invalidJson,
          ),
          tone: CerahSnackBarTone.error,
          duration: const Duration(seconds: 4),
        );
        return;
      }

      setState(() => _isAwaitingConfirmation = true);
      final confirmed = await _showRestoreConfirmationDialog(
        preview: validation.preview!,
        fileName: picked.fileName,
      );
      if (!mounted) return;
      setState(() => _isAwaitingConfirmation = false);
      if (confirmed != true) return;

      await service.restoreFromBackup(validation.payload!);
      if (!mounted) return;

      invalidateFinanceProviders(ref);

      showCerahSnackBar(
        context,
        message: strings.backupRestoreSuccessSnackbar(
          validation.preview!.transactionCount,
          validation.preview!.pocketCount,
        ),
        tone: CerahSnackBarTone.success,
        icon: Icons.restore_rounded,
      );
    } on BackupFileReadException catch (e) {
      if (!mounted) return;
      showCerahSnackBar(
        context,
        message: _mapFileReadError(strings, e.code),
        tone: CerahSnackBarTone.error,
        duration: const Duration(seconds: 4),
      );
    } catch (e) {
      if (!mounted) return;
      showCerahSnackBar(
        context,
        message: strings.backupRestoreFailedSnackbar(e),
        tone: CerahSnackBarTone.error,
        duration: const Duration(seconds: 4),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _isAwaitingConfirmation = false;
          _activeAction = null;
        });
      }
    }
  }

  String _mapFileReadError(AppStrings strings, BackupFileReadErrorCode code) {
    switch (code) {
      case BackupFileReadErrorCode.fileTooLarge:
        return strings.backupFileTooLargeError;
      case BackupFileReadErrorCode.invalidEncoding:
        return strings.backupFileInvalidEncodingError;
      case BackupFileReadErrorCode.readFailed:
        return strings.backupFileReadError;
    }
  }

  String _mapValidationError(
    AppStrings strings,
    BackupValidationErrorCode code,
  ) {
    switch (code) {
      case BackupValidationErrorCode.invalidJson:
        return strings.backupValidationInvalidJson;
      case BackupValidationErrorCode.invalidApp:
        return strings.backupValidationInvalidApp;
      case BackupValidationErrorCode.unsupportedFormatVersion:
      case BackupValidationErrorCode.unsupportedSchemaVersion:
        return strings.backupValidationUnsupportedVersion;
      case BackupValidationErrorCode.missingTable:
        return strings.backupValidationMissingTable;
      case BackupValidationErrorCode.invalidIntegerValue:
        return strings.backupValidationInvalidNumber;
      case BackupValidationErrorCode.brokenForeignKey:
        return strings.backupValidationBrokenRelation;
      case BackupValidationErrorCode.invalidMetadata:
      case BackupValidationErrorCode.invalidRowStructure:
      case BackupValidationErrorCode.invalidFieldValue:
      case BackupValidationErrorCode.duplicateId:
        return strings.backupValidationInvalidData;
    }
  }

  String _formatBackupTimestamp(int unixMs, {required bool isEn}) {
    final dt = DateTime.fromMillisecondsSinceEpoch(unixMs).toLocal();
    const idMonths = [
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
    const enMonths = [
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
    final month = isEn ? enMonths[dt.month - 1] : idMonths[dt.month - 1];
    final day = dt.day.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$day $month ${dt.year}, $hh:$mm';
  }

  Future<bool?> _showRestoreConfirmationDialog({
    required BackupPreview preview,
    required String fileName,
  }) {
    final palette = AppPalette.of(context);
    final strings = AppStrings.of(context);

    return showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('backup_restore_confirm_dialog'),
          backgroundColor: palette.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.card),
            side: BorderSide(color: palette.surfaceBorder),
          ),
          titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
          contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          actionsPadding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: palette.softContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.restore_page_outlined,
                  color: palette.softContainerText,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  strings.backupConfirmDialogTitle,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: palette.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (fileName.trim().isNotEmpty) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: palette.backgroundCanvas,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      fileName,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: palette.textSecondary,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                _PreviewInfoRow(
                  label: strings.backupPreviewDateLabel,
                  value: _formatBackupTimestamp(
                    preview.exportedAtMs,
                    isEn: strings.isEn,
                  ),
                  palette: palette,
                ),
                _PreviewInfoRow(
                  label: strings.backupPreviewSchemaLabel,
                  value: 'v${preview.schemaVersion}',
                  palette: palette,
                ),
                const SizedBox(height: 8),
                Divider(height: 1, color: palette.surfaceBorder),
                const SizedBox(height: 8),
                _PreviewInfoRow(
                  label: strings.backupStatAccounts,
                  value: preview.accountCount.toString(),
                  palette: palette,
                ),
                _PreviewInfoRow(
                  label: strings.backupStatPockets,
                  value: preview.pocketCount.toString(),
                  palette: palette,
                ),
                _PreviewInfoRow(
                  label: strings.backupStatCategories,
                  value: preview.categoryCount.toString(),
                  palette: palette,
                ),
                _PreviewInfoRow(
                  label: strings.backupStatTransactions,
                  value: preview.transactionCount.toString(),
                  palette: palette,
                ),
                _PreviewInfoRow(
                  label: strings.backupStatParticipants,
                  value: preview.receivableParticipantCount.toString(),
                  palette: palette,
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: palette.deficitBackground,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: palette.deficitBorder),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        color: palette.deficitAlert,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              strings.backupConfirmWarningTitle,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: palette.deficitAlert,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              strings.backupConfirmWarningBody,
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.35,
                                color: palette.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              key: const Key('btn_cancel_restore_backup'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(
                strings.backupConfirmCancelButton,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: palette.textSecondary,
                ),
              ),
            ),
            FilledButton(
              key: const Key('btn_confirm_restore_backup'),
              style: FilledButton.styleFrom(
                backgroundColor: palette.deficitAlert,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(strings.backupConfirmRestoreButton),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final strings = AppStrings.of(context);

    final accountsCount =
        ref.watch(accountsStreamProvider).valueOrNull?.length ?? 0;
    final pocketsCount =
        ref.watch(pocketsStreamProvider).valueOrNull?.length ?? 0;
    final categoriesCount =
        ref.watch(categoriesStreamProvider).valueOrNull?.length ?? 0;
    final transactionsCount =
        ref.watch(allTransactionsStreamProvider).valueOrNull?.length ?? 0;
    final participantsCount = ref
            .watch(allReceivableParticipantsStreamProvider)
            .valueOrNull
            ?.length ??
        0;

    return Scaffold(
      backgroundColor: palette.backgroundCanvas,
      appBar: AppBar(
        title: Text(
          strings.backupScreenAppBarTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildPrivacyBanner(palette: palette, strings: strings),
            const SizedBox(height: 16),
            _buildCurrentDataSummaryCard(
              palette: palette,
              strings: strings,
              accountsCount: accountsCount,
              pocketsCount: pocketsCount,
              categoriesCount: categoriesCount,
              transactionsCount: transactionsCount,
              participantsCount: participantsCount,
            ),
            const SizedBox(height: 16),
            _buildExportCard(palette: palette, strings: strings),
            const SizedBox(height: 16),
            _buildImportCard(palette: palette, strings: strings),
          ],
        ),
      ),
    );
  }

  Widget _buildPrivacyBanner({
    required AppPalette palette,
    required AppStrings strings,
  }) {
    return Container(
      key: const Key('backup_privacy_banner'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.softContainer,
        borderRadius: BorderRadius.circular(AppRadii.card),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: palette.surfaceCard.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Icons.shield_outlined,
              color: palette.softContainerText,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.backupPrivacyTitle,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: palette.softContainerText,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  strings.backupPrivacyBody,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: palette.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentDataSummaryCard({
    required AppPalette palette,
    required AppStrings strings,
    required int accountsCount,
    required int pocketsCount,
    required int categoriesCount,
    required int transactionsCount,
    required int participantsCount,
  }) {
    return Container(
      key: const Key('backup_current_data_card'),
      width: double.infinity,
      padding: const EdgeInsets.all(18),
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
                Icons.storage_rounded,
                size: 18,
                color: palette.softContainerText,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  strings.backupCurrentDataTitle,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: palette.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _StatPill(
                label: strings.backupStatAccounts,
                count: accountsCount,
                palette: palette,
              ),
              _StatPill(
                label: strings.backupStatPockets,
                count: pocketsCount,
                palette: palette,
              ),
              _StatPill(
                label: strings.backupStatCategories,
                count: categoriesCount,
                palette: palette,
              ),
              _StatPill(
                label: strings.backupStatTransactions,
                count: transactionsCount,
                palette: palette,
              ),
              _StatPill(
                label: strings.backupStatParticipants,
                count: participantsCount,
                palette: palette,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildExportCard({
    required AppPalette palette,
    required AppStrings strings,
  }) {
    final isExporting = _isProcessing && _activeAction == 'export';
    final onPrimary = palette.isDark ? const Color(0xFF081E2E) : Colors.white;

    return Container(
      key: const Key('backup_export_card'),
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
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: palette.softContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.file_upload_outlined,
                  color: palette.softContainerText,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  strings.backupExportCardTitle,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: palette.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            strings.backupExportCardDesc,
            style: TextStyle(
              fontSize: 13,
              height: 1.45,
              color: palette.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const Key('btn_export_backup'),
              onPressed: _isProcessing ? null : _handleExport,
              icon: isExporting
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: onPrimary,
                      ),
                    )
                  : const Icon(Icons.download_rounded, size: 20),
              label: Text(
                isExporting
                    ? strings.backupExportProcessing
                    : strings.backupExportButton,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImportCard({
    required AppPalette palette,
    required AppStrings strings,
  }) {
    final isImporting =
        _isProcessing && !_isAwaitingConfirmation && _activeAction == 'import';

    return Container(
      key: const Key('backup_import_card'),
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
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: palette.warningBackground,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.restore_rounded,
                  color: palette.warningText,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  strings.backupImportCardTitle,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: palette.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            strings.backupImportCardDesc,
            style: TextStyle(
              fontSize: 13,
              height: 1.45,
              color: palette.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              key: const Key('btn_import_backup'),
              onPressed: _isProcessing ? null : _handleImport,
              icon: isImporting
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: palette.primaryAction,
                      ),
                    )
                  : const Icon(Icons.upload_file_rounded, size: 20),
              label: Text(
                isImporting
                    ? strings.backupImportProcessing
                    : strings.backupImportButton,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final String label;
  final int count;
  final AppPalette palette;

  const _StatPill({
    required this.label,
    required this.count,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: palette.softContainer,
        borderRadius: BorderRadius.circular(100),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$count',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: palette.softContainerText,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: palette.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewInfoRow extends StatelessWidget {
  final String label;
  final String value;
  final AppPalette palette;

  const _PreviewInfoRow({
    required this.label,
    required this.value,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                color: palette.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: palette.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
