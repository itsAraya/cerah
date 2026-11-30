import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/models/account_model.dart';
import '../../../../core/models/pocket_model.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';

enum ClosePocketAction {
  releaseFunds,
  recordFinalExpense,
}

class ClosePocketDialogResult {
  final ClosePocketAction action;
  final String? accountId;
  final String? note;

  const ClosePocketDialogResult({
    required this.action,
    this.accountId,
    this.note,
  });
}

/// Menampilkan dialog cerdas untuk menyelesaikan / menutup pocket apa pun:
/// - Jika `allocatedAmount > 0` dan bukan `DEBT_RECEIVABLE`: menawarkan 2 opsi
///   jelas (**Cairkan Sisa ke Safe-to-Spend & Tutup** vs **Catat Pengeluaran
///   Penutup + Tutup** dengan pemilih akun `LIQUID`).
/// - Jika `allocatedAmount == 0` atau `DEBT_RECEIVABLE`: menampilkan konfirmasi
///   penutupan ringkas.
Future<ClosePocketDialogResult?> showClosePocketDialog(
  BuildContext context, {
  required PocketModel pocket,
  required List<AccountModel> liquidAccounts,
}) {
  return showDialog<ClosePocketDialogResult>(
    context: context,
    builder: (_) => _ClosePocketDialog(
      pocket: pocket,
      liquidAccounts: liquidAccounts,
    ),
  );
}

/// Dialog *auto-prompt* opsional yang ramah ketika hutang `DEBT_PAYABLE` lunas
/// atau seluruh peserta Split Bill / piutang `DEBT_RECEIVABLE` sudah melunasi.
Future<bool> showAutoCloseSettledPocketDialog(
  BuildContext context, {
  required PocketModel pocket,
  required bool isReceivable,
}) async {
  final strings = AppStrings.of(context);
  final palette = AppPalette.of(context);

  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      key: const Key('dialog_auto_close_settled_pocket'),
      backgroundColor: palette.surfaceCard,
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: palette.positiveBackground,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.check_circle_outline_rounded,
              size: 20,
              color: palette.positiveIndicator,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isReceivable
                  ? strings.autoCloseReceivableSettledTitle
                  : strings.autoCloseDebtSettledTitle,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: palette.textPrimary,
              ),
            ),
          ),
        ],
      ),
      content: Text(
        isReceivable
            ? strings.autoCloseReceivableSettledBody(pocket.name)
            : strings.autoCloseDebtSettledBody(pocket.name),
        style: TextStyle(
          fontSize: 13.5,
          color: palette.textSecondary,
          height: 1.4,
        ),
      ),
      actions: [
        TextButton(
          key: const Key('btn_auto_close_later'),
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(strings.autoCloseLaterButton),
        ),
        FilledButton(
          key: const Key('btn_auto_close_confirm'),
          style: FilledButton.styleFrom(
            backgroundColor: palette.positiveIndicator,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(strings.confirmClosePocketButton),
        ),
      ],
    ),
  );

  return result == true;
}

class _ClosePocketDialog extends StatefulWidget {
  final PocketModel pocket;
  final List<AccountModel> liquidAccounts;

  const _ClosePocketDialog({
    required this.pocket,
    required this.liquidAccounts,
  });

  @override
  State<_ClosePocketDialog> createState() => _ClosePocketDialogState();
}

class _ClosePocketDialogState extends State<_ClosePocketDialog> {
  ClosePocketAction _selectedAction = ClosePocketAction.releaseFunds;
  late String? _selectedAccountId;
  late final TextEditingController _noteController;

  bool get _isReceivable =>
      widget.pocket.behaviorType == PocketModel.behaviorDebtReceivable;

  bool get _hasClosableBalance =>
      !_isReceivable && widget.pocket.allocatedAmount > 0;

  @override
  void initState() {
    super.initState();
    final defaultAcc = widget.liquidAccounts
            .where((a) => a.isDefaultPayment)
            .firstOrNull ??
        widget.liquidAccounts.firstOrNull;
    _selectedAccountId = defaultAcc?.id;
    _noteController = TextEditingController();
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  void _confirm() {
    if (!_hasClosableBalance ||
        _selectedAction == ClosePocketAction.releaseFunds) {
      Navigator.of(context).pop(
        const ClosePocketDialogResult(action: ClosePocketAction.releaseFunds),
      );
      return;
    }

    if (_selectedAccountId == null) return;
    final trimmedNote = _noteController.text.trim();
    Navigator.of(context).pop(
      ClosePocketDialogResult(
        action: ClosePocketAction.recordFinalExpense,
        accountId: _selectedAccountId,
        note: trimmedNote.isNotEmpty ? trimmedNote : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final palette = AppPalette.of(context);
    final formattedLocked =
        CurrencyFormatter.formatRupiah(widget.pocket.allocatedAmount);

    if (!_hasClosableBalance) {
      return AlertDialog(
        key: const Key('dialog_close_pocket'),
        backgroundColor: palette.surfaceCard,
        title: Text(
          strings.closePocketDialogTitle,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: palette.textPrimary,
          ),
        ),
        content: Text(
          _isReceivable
              ? strings.closePocketReceivableBody(
                  widget.pocket.name,
                  widget.pocket.allocatedAmount,
                  formattedLocked,
                )
              : strings.closePocketZeroBody(widget.pocket.name),
          style: TextStyle(
            fontSize: 13.5,
            color: palette.textSecondary,
            height: 1.4,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(strings.cancelButton),
          ),
          FilledButton(
            key: const Key('btn_confirm_close_pocket'),
            style: FilledButton.styleFrom(
              backgroundColor: palette.positiveIndicator,
              foregroundColor: Colors.white,
            ),
            onPressed: _confirm,
            child: Text(strings.confirmClosePocketButton),
          ),
        ],
      );
    }

    final onPrimary = palette.isDark ? const Color(0xFF081E2E) : Colors.white;
    final canRecordExpense = widget.liquidAccounts.isNotEmpty;

    return AlertDialog(
      key: const Key('dialog_close_pocket'),
      backgroundColor: palette.surfaceCard,
      title: Text(
        strings.closePocketDialogTitle,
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
              strings.closePocketSmartSubtitle(
                widget.pocket.name,
                formattedLocked,
              ),
              style: TextStyle(
                fontSize: 13,
                color: palette.textSecondary,
                height: 1.4,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 14),

            // Option 1: Release Funds to Safe-to-Spend & Close
            _CloseOptionTile(
              key: const Key('close_option_release'),
              palette: palette,
              selected: _selectedAction == ClosePocketAction.releaseFunds,
              icon: Icons.account_balance_wallet_outlined,
              accentColor: palette.positiveIndicator,
              title: strings.closeOptionReleaseTitle,
              subtitle: strings.closeOptionReleaseSubtitle(formattedLocked),
              onTap: () => setState(
                () => _selectedAction = ClosePocketAction.releaseFunds,
              ),
            ),
            const SizedBox(height: 10),

            // Option 2: Record Closing Expense + Close
            _CloseOptionTile(
              key: const Key('close_option_expense'),
              palette: palette,
              selected: _selectedAction == ClosePocketAction.recordFinalExpense,
              icon: Icons.receipt_long_rounded,
              accentColor: palette.primaryAction,
              title: strings.closeOptionExpenseTitle,
              subtitle: strings.closeOptionExpenseSubtitle(formattedLocked),
              onTap: canRecordExpense
                  ? () => setState(
                        () => _selectedAction =
                            ClosePocketAction.recordFinalExpense,
                      )
                  : null,
            ),

            if (_selectedAction == ClosePocketAction.recordFinalExpense &&
                canRecordExpense) ...[
              const SizedBox(height: 14),
              Text(
                strings.closeExpenseAccountLabel,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: palette.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: widget.liquidAccounts.map((acc) {
                  final isSelected = acc.id == _selectedAccountId;
                  return ChoiceChip(
                    key: Key('close_expense_account_${acc.id}'),
                    side: BorderSide.none,
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    label: Text(acc.name),
                    selected: isSelected,
                    selectedColor: palette.primaryAction,
                    backgroundColor: palette.softContainer,
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isSelected ? onPrimary : palette.softContainerText,
                    ),
                    onSelected: (_) =>
                        setState(() => _selectedAccountId = acc.id),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              Text(
                strings.closeExpenseNoteLabel,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: palette.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                key: const Key('close_expense_note_field'),
                controller: _noteController,
                style: TextStyle(
                  fontSize: 13,
                  color: palette.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: widget.pocket.name,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.cancelButton),
        ),
        FilledButton(
          key: const Key('btn_confirm_close_pocket'),
          style: FilledButton.styleFrom(
            backgroundColor: _selectedAction == ClosePocketAction.releaseFunds
                ? palette.positiveIndicator
                : palette.primaryAction,
            foregroundColor: Colors.white,
          ),
          onPressed: (_selectedAction == ClosePocketAction.recordFinalExpense &&
                  _selectedAccountId == null)
              ? null
              : _confirm,
          child: Text(
            _selectedAction == ClosePocketAction.releaseFunds
                ? strings.confirmCloseReleaseButton
                : strings.confirmCloseExpenseButton,
          ),
        ),
      ],
    );
  }
}

class _CloseOptionTile extends StatelessWidget {
  final AppPalette palette;
  final bool selected;
  final IconData icon;
  final Color accentColor;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  const _CloseOptionTile({
    super.key,
    required this.palette,
    required this.selected,
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? accentColor.withValues(alpha: palette.isDark ? 0.16 : 0.08)
          : palette.backgroundCanvas,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? accentColor : palette.surfaceBorder,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 18,
                color: selected ? accentColor : palette.textMuted,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: palette.textSecondary,
                        height: 1.35,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
