import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/models/account_model.dart';
import '../../../../core/models/category_model.dart';
import '../../../../core/models/pocket_model.dart';
import '../../../../core/models/transaction_model.dart';
import '../../../../core/preferences/app_preferences_provider.dart';
import '../../../../core/providers/finance_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/transaction_time_formatter.dart';
import '../../../../core/widgets/cerah_snackbar.dart';
import 'quick_add_transaction_sheet.dart';
import 'transaction_list_tile.dart';

enum _TransactionDetailAction { edit }

Future<void> showTransactionDetailSheet(
  BuildContext context, {
  required TransactionModel transaction,
}) async {
  final palette = AppPalette.of(context);
  final action = await showModalBottomSheet<_TransactionDetailAction>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: palette.surfaceCard,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.sheet)),
    ),
    builder: (context) => TransactionDetailSheet(transaction: transaction),
  );

  if (action == _TransactionDetailAction.edit && context.mounted) {
    await showQuickAddTransactionSheet(
      context,
      editingTransaction: transaction,
    );
  }
}

class TransactionDetailSheet extends ConsumerStatefulWidget {
  final TransactionModel transaction;

  const TransactionDetailSheet({
    super.key,
    required this.transaction,
  });

  @override
  ConsumerState<TransactionDetailSheet> createState() =>
      _TransactionDetailSheetState();
}

class _TransactionDetailSheetState
    extends ConsumerState<TransactionDetailSheet> {
  bool _isDeleting = false;

  Future<void> _confirmAndDelete({
    required bool hasSplitBillParticipants,
  }) async {
    final strings = AppStrings.of(context);
    final palette = AppPalette.of(context);
    final tx = widget.transaction;
    final formattedAmount = CurrencyFormatter.formatRupiah(tx.amount);
    final isLegacyTransfer = tx.type == 'TRANSFER' &&
        tx.destinationAccountId == null &&
        !tx.isBalanceAdjustment;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('dialog_confirm_delete_transaction'),
          backgroundColor: palette.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            strings.deleteTransactionDialogTitle,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: palette.textPrimary,
            ),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.deleteTransactionDialogBody(formattedAmount),
                  style: TextStyle(
                    fontSize: 13.5,
                    color: palette.textSecondary,
                    height: 1.4,
                  ),
                ),
                if (tx.isPrimaryIncome) ...[
                  const SizedBox(height: 12),
                  _DetailNoticeBox(
                    key: const Key('dialog_notice_primary_income'),
                    icon: Icons.warning_amber_rounded,
                    message: strings.primaryIncomeDeleteNotice,
                    palette: palette,
                  ),
                ],
                if (isLegacyTransfer) ...[
                  const SizedBox(height: 12),
                  _DetailNoticeBox(
                    key: const Key('dialog_notice_legacy_transfer'),
                    icon: Icons.info_outline_rounded,
                    message: strings.legacyTransferRollbackNotice,
                    palette: palette,
                  ),
                ],
                if (hasSplitBillParticipants) ...[
                  const SizedBox(height: 12),
                  _DetailNoticeBox(
                    key: const Key('dialog_notice_split_bill'),
                    icon: Icons.handshake_outlined,
                    message: strings.splitBillReceivableNotice,
                    palette: palette,
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(strings.cancelButton),
            ),
            FilledButton(
              key: const Key('btn_confirm_delete_transaction'),
              style: FilledButton.styleFrom(
                backgroundColor: palette.deficitAlert,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(strings.deleteTransactionButton),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isDeleting = true);
    try {
      await ref.read(financeRepositoryProvider).deleteTransaction(tx.id);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      Navigator.of(context).pop();
      showCerahSnackBar(
        context,
        messenger: messenger,
        message: strings.transactionDeletedSnackbar(formattedAmount),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isDeleting = false);
      showCerahSnackBar(
        context,
        message: strings.transactionDeleteFailed(e),
        tone: CerahSnackBarTone.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appPreferencesProvider);
    final strings = AppStrings.of(context);
    final palette = AppPalette.of(context);

    final tx = widget.transaction;
    final accounts = ref.watch(accountsStreamProvider).value ?? const <AccountModel>[];
    final categories =
        ref.watch(categoriesStreamProvider).value ?? const <CategoryModel>[];
    final pockets = ref.watch(pocketsStreamProvider).value ?? const <PocketModel>[];
    final nowTimestamp = ref.watch(currentTimeProvider);

    AccountModel? sourceAccount;
    AccountModel? destAccount;
    for (final a in accounts) {
      if (a.id == tx.accountId) sourceAccount = a;
      if (tx.destinationAccountId != null && a.id == tx.destinationAccountId) {
        destAccount = a;
      }
    }

    CategoryModel? category;
    for (final c in categories) {
      if (c.id == tx.categoryId) {
        category = c;
        break;
      }
    }

    PocketModel? pocket;
    if (tx.pocketId != null) {
      for (final p in pockets) {
        if (p.id == tx.pocketId) {
          pocket = p;
          break;
        }
      }
    }

    final hasSplitBillParticipants = pocket != null &&
        pocket.behaviorType == PocketModel.behaviorDebtReceivable &&
        (ref.watch(receivableParticipantsByPocketProvider(pocket.id)).value ??
                const [])
            .isNotEmpty;

    final isIncome = tx.type == 'INCOME';
    final isTransfer = tx.type == 'TRANSFER';
    final isBalanceAdjustmentTransfer =
        isTransfer && tx.destinationAccountId == null && tx.isBalanceAdjustment;
    final isLegacyTransfer =
        isTransfer && tx.destinationAccountId == null && !tx.isBalanceAdjustment;

    final Color amountColor;
    final String prefix;
    final String typeLabel;
    if (isIncome) {
      amountColor = palette.positiveIndicator;
      prefix = '+';
      typeLabel = strings.tabIncome;
    } else if (isTransfer) {
      amountColor = palette.primaryAction;
      prefix = '⇄ ';
      typeLabel = strings.tabTransfer;
    } else {
      amountColor = palette.textPrimary;
      prefix = '-';
      typeLabel = strings.tabExpense;
    }

    final fallbackTitle = isIncome
        ? strings.fallbackIncome
        : (isTransfer ? strings.fallbackTransfer : strings.fallbackExpense);
    final displayTitle = tx.merchantOrNote?.trim().isNotEmpty == true
        ? tx.merchantOrNote!.trim()
        : fallbackTitle;

    final sourceName = sourceAccount?.name ?? strings.fallbackAccount;
    final accountDisplay = isBalanceAdjustmentTransfer
        ? sourceName
        : isTransfer
            ? (destAccount != null
                ? '$sourceName → ${destAccount.name}'
                : '$sourceName → ${strings.legacyTransferUnknownDest}')
            : sourceName;

    final formattedDateTime =
        TransactionTimeFormatter.formatTransactionTimestamp(
      timestampMs: tx.timestamp,
      nowTimestampMs: nowTimestamp,
      isEn: strings.isEn,
    );

    final pocketDisplay = pocket != null
        ? (!pocket.isActive
            ? '${pocket.name} (${strings.archivedPocketSuffix})'
            : pocket.name)
        : 'Main Pocket';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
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
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  strings.transactionDetailTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: palette.textPrimary,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.close_rounded, color: palette.textSecondary),
                tooltip: strings.closeTooltip,
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Header Nominal & Tipe
          Center(
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isIncome
                        ? palette.positiveBackground
                        : palette.softContainer,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Icon(
                    resolveTransactionCategoryIcon(
                      tx.categoryId,
                      category?.icon,
                      txType: tx.type,
                    ),
                    size: 28,
                    color: isIncome
                        ? palette.positiveIndicator
                        : palette.softContainerText,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: palette.softContainer,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        typeLabel,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: palette.softContainerText,
                        ),
                      ),
                    ),
                    if (tx.isPrimaryIncome)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: palette.positiveBackground,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          strings.primaryIncomeBadge,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: palette.positiveIndicator,
                          ),
                        ),
                      ),
                    if (tx.isBalanceAdjustment)
                      Container(
                        key: const Key('detail_badge_balance_adjustment'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: palette.warningBackground,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          strings.balanceAdjustmentBadge,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: palette.warningText,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '$prefix${CurrencyFormatter.formatRupiah(tx.amount)}',
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      color: amountColor,
                      letterSpacing: -0.5,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  displayTitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // Rincian Metadata
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: palette.backgroundCanvas,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: palette.surfaceBorder),
            ),
            child: Column(
              children: [
                _DetailInfoRow(
                  label: strings.transactionDetailDateLabel,
                  value: formattedDateTime,
                  tabular: true,
                  palette: palette,
                ),
                Divider(height: 18, color: palette.surfaceBorder),
                _DetailInfoRow(
                  label: (isTransfer && !isBalanceAdjustmentTransfer)
                      ? strings.transactionDetailTransferFlowLabel
                      : strings.transactionDetailAccountLabel,
                  value: accountDisplay,
                  palette: palette,
                ),
                if (!isTransfer && category != null) ...[
                  Divider(height: 18, color: palette.surfaceBorder),
                  _DetailInfoRow(
                    label: strings.transactionDetailCategoryLabel,
                    value: strings.categoryDisplayName(
                      category.id,
                      category.name,
                    ),
                    palette: palette,
                  ),
                ],
                if (!isTransfer || pocket != null) ...[
                  Divider(height: 18, color: palette.surfaceBorder),
                  _DetailInfoRow(
                    label: strings.transactionDetailPocketLabel,
                    value: pocketDisplay,
                    palette: palette,
                  ),
                ],
                if (tx.note?.trim().isNotEmpty == true) ...[
                  Divider(height: 18, color: palette.surfaceBorder),
                  _DetailInfoRow(
                    label: strings.transactionDetailDescriptionLabel,
                    value: tx.note!.trim(),
                    palette: palette,
                  ),
                ],
                if (tx.location?.trim().isNotEmpty == true) ...[
                  Divider(height: 18, color: palette.surfaceBorder),
                  _DetailInfoRow(
                    label: strings.transactionDetailLocationLabel,
                    value: tx.location!.trim(),
                    palette: palette,
                  ),
                ],
              ],
            ),
          ),

          if (tx.isPrimaryIncome) ...[
            const SizedBox(height: 12),
            _DetailNoticeBox(
              key: const Key('detail_notice_primary_income'),
              icon: Icons.info_outline_rounded,
              message: strings.primaryIncomeDeleteNotice,
              palette: palette,
            ),
          ],
          if (isLegacyTransfer) ...[
            const SizedBox(height: 12),
            _DetailNoticeBox(
              key: const Key('detail_notice_legacy_transfer'),
              icon: Icons.info_outline_rounded,
              message: strings.legacyTransferRollbackNotice,
              palette: palette,
            ),
          ],
          if (hasSplitBillParticipants) ...[
            const SizedBox(height: 12),
            _DetailNoticeBox(
              key: const Key('detail_notice_split_bill'),
              icon: Icons.handshake_outlined,
              message: strings.splitBillReceivableNotice,
              palette: palette,
            ),
          ],

          const SizedBox(height: 20),

          // Tombol Edit & Hapus
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    key: const Key('btn_delete_transaction'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: palette.deficitAlert,
                      side: BorderSide(
                        color: palette.deficitAlert.withValues(alpha: 0.45),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadii.control),
                      ),
                    ),
                    onPressed: _isDeleting
                        ? null
                        : () => _confirmAndDelete(
                              hasSplitBillParticipants:
                                  hasSplitBillParticipants,
                            ),
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: Text(
                      strings.deleteTransactionButton,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    key: const Key('btn_edit_transaction'),
                    onPressed: _isDeleting
                        ? null
                        : () => Navigator.of(context)
                            .pop(_TransactionDetailAction.edit),
                    icon: const Icon(Icons.edit_rounded, size: 18),
                    label: Text(
                      strings.editTransactionButton,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DetailInfoRow extends StatelessWidget {
  final String label;
  final String value;
  final bool tabular;
  final AppPalette palette;

  const _DetailInfoRow({
    required this.label,
    required this.value,
    this.tabular = false,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: palette.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 3,
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
              fontFeatures:
                  tabular ? const [FontFeature.tabularFigures()] : null,
            ),
          ),
        ),
      ],
    );
  }
}

class _DetailNoticeBox extends StatelessWidget {
  final IconData icon;
  final String message;
  final AppPalette palette;

  const _DetailNoticeBox({
    super.key,
    required this.icon,
    required this.message,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: palette.warningBackground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: palette.warningIndicator.withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: palette.warningText),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: palette.warningText,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
