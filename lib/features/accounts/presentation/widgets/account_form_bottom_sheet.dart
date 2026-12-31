import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/models/account_model.dart';
import '../../../../core/preferences/app_preferences_provider.dart';
import '../../../../core/providers/finance_providers.dart';
import '../../../../core/repositories/finance_repository.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/widgets/cerah_snackbar.dart';
import 'reconcile_account_sheet.dart';

Future<void> showAccountFormBottomSheet(
  BuildContext context, {
  AccountModel? account,
}) {
  final palette = AppPalette.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: palette.surfaceCard,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.sheet)),
    ),
    builder: (context) => AccountFormBottomSheet(account: account),
  );
}

class AccountFormBottomSheet extends ConsumerStatefulWidget {
  final AccountModel? account;

  const AccountFormBottomSheet({
    super.key,
    this.account,
  });

  @override
  ConsumerState<AccountFormBottomSheet> createState() =>
      _AccountFormBottomSheetState();
}

class _AccountFormBottomSheetState
    extends ConsumerState<AccountFormBottomSheet> {
  static const _uuid = Uuid();

  late final TextEditingController _nameController;
  late final TextEditingController _balanceController;

  late String _accountType;
  late bool _isDefaultPayment;
  bool _syncInitialDebtToPayLaterPocket = true;
  bool _isSubmitting = false;
  String? _errorMessage;

  bool get _isEditMode => widget.account != null;

  bool get _isLockedDefault =>
      _isEditMode &&
      widget.account!.type == 'LIQUID' &&
      widget.account!.isDefaultPayment;

  @override
  void initState() {
    super.initState();
    final acc = widget.account;
    _nameController = TextEditingController(text: acc?.name ?? '');
    _balanceController = TextEditingController(
      text: acc != null && acc.balance > 0
          ? CurrencyFormatter.formatPlainNumber(acc.balance)
          : '',
    );
    _accountType = acc?.type ?? 'LIQUID';
    _isDefaultPayment = acc?.isDefaultPayment ?? false;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _balanceController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    final strings = AppStrings.of(context);
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _errorMessage = strings.accountNameRequiredError);
      return;
    }

    setState(() {
      _errorMessage = null;
      _isSubmitting = true;
    });

    try {
      final repo = ref.read(financeRepositoryProvider);
      final effectiveDefault =
          _accountType == 'LIQUID' ? _isDefaultPayment : false;

      if (_isEditMode) {
        final existing = widget.account!;
        final updated = existing.copyWith(
          name: name,
          isDefaultPayment: _isLockedDefault ? true : effectiveDefault,
        );
        await repo.updateAccount(updated);
      } else {
        final initialBalance =
            CurrencyFormatter.parseRupiah(_balanceController.text);
        final created = AccountModel(
          id: 'account_${_uuid.v4()}',
          name: name,
          type: _accountType,
          balance: initialBalance,
          isDefaultPayment: effectiveDefault,
        );
        await repo.createAccount(
          created,
          syncPayLaterPocket:
              _accountType == 'LIABILITY' && _syncInitialDebtToPayLaterPocket,
        );
      }

      if (!mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      Navigator.of(context).pop();
      showCerahSnackBar(
        context,
        messenger: messenger,
        message: _isEditMode
            ? strings.accountUpdatedSnackbar(name)
            : strings.accountCreatedSnackbar(name),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
        _isSubmitting = false;
      });
    }
  }

  String _mapDeleteBlockedMessage(
    AccountDeleteBlockedException ex,
    AppStrings strings,
  ) {
    switch (ex.reason) {
      case AccountDeleteBlockReason.hasTransactions:
        return strings.deleteAccountBlockedHasTransactions(ex.transactionCount);
      case AccountDeleteBlockReason.onlyLiquidAccount:
        return strings.deleteAccountBlockedOnlyLiquid;
      case AccountDeleteBlockReason.isDefaultLiquidAccount:
        return strings.deleteAccountBlockedIsDefault;
    }
  }

  Future<void> _handleDelete() async {
    final account = widget.account;
    if (account == null || _isSubmitting) return;
    final strings = AppStrings.of(context);
    final palette = AppPalette.of(context);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.deleteAccountDialogTitle),
        content: Text(strings.deleteAccountDialogBody(account.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(strings.cancelButton),
          ),
          FilledButton(
            key: const Key('btn_confirm_delete_account'),
            style: FilledButton.styleFrom(
              backgroundColor: palette.deficitAlert,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(strings.deleteButton),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _errorMessage = null;
      _isSubmitting = true;
    });

    try {
      await ref.read(financeRepositoryProvider).deleteAccount(account.id);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      Navigator.of(context).pop();
      showCerahSnackBar(
        context,
        messenger: messenger,
        message: strings.accountDeletedSnackbar(account.name),
        tone: CerahSnackBarTone.info,
        icon: Icons.delete_outline_rounded,
      );
    } on AccountDeleteBlockedException catch (ex) {
      if (!mounted) return;
      final msg = _mapDeleteBlockedMessage(ex, strings);
      setState(() {
        _errorMessage = msg;
        _isSubmitting = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
        _isSubmitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appPreferencesProvider);
    final strings = AppStrings.of(context);
    final palette = AppPalette.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final onPrimary = palette.isDark ? const Color(0xFF081E2E) : Colors.white;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Drag handle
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

              // Header
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _isEditMode
                          ? strings.editAccountSheetTitle
                          : strings.addAccountSheetTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: palette.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: strings.closeTooltip,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close_rounded, color: palette.textSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              if (_errorMessage != null) ...[
                Container(
                  key: const Key('account_form_error_banner'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: palette.deficitBackground,
                    borderRadius: BorderRadius.circular(AppRadii.control),
                    border: Border.all(color: palette.deficitBorder),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        size: 18,
                        color: palette.deficitAlert,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: palette.deficitAlert,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // Nama Akun
              Text(
                strings.accountNameLabel,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                key: const Key('input_account_name'),
                controller: _nameController,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  hintText: strings.accountNameHint,
                  prefixIcon: Icon(
                    Icons.account_balance_wallet_outlined,
                    size: 20,
                    color: palette.softContainerText,
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Tipe Akun
              Text(
                strings.accountTypeLabel,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    key: const Key('account_type_liquid'),
                    side: BorderSide.none,
                    showCheckmark: false,
                    label: Text(strings.liquidAccountTypeLabel),
                    selected: _accountType == 'LIQUID',
                    selectedColor: palette.primaryAction,
                    backgroundColor: palette.backgroundCanvas,
                    labelStyle: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: _accountType == 'LIQUID'
                          ? onPrimary
                          : palette.textPrimary,
                    ),
                    onSelected: _isEditMode
                        ? null
                        : (_) {
                            setState(() {
                              _accountType = 'LIQUID';
                            });
                          },
                  ),
                  ChoiceChip(
                    key: const Key('account_type_liability'),
                    side: BorderSide.none,
                    showCheckmark: false,
                    label: Text(strings.liabilityAccountTypeLabel),
                    selected: _accountType == 'LIABILITY',
                    selectedColor: palette.warningIndicator,
                    backgroundColor: palette.backgroundCanvas,
                    labelStyle: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: _accountType == 'LIABILITY'
                          ? onPrimary
                          : palette.textPrimary,
                    ),
                    onSelected: _isEditMode
                        ? null
                        : (_) {
                            setState(() {
                              _accountType = 'LIABILITY';
                              _isDefaultPayment = false;
                            });
                          },
                  ),
                ],
              ),
              if (_isEditMode) ...[
                const SizedBox(height: 6),
                Text(
                  strings.accountTypeLockedHint,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: palette.textSecondary,
                  ),
                ),
              ],
              const SizedBox(height: 16),

              // Saldo Awal (Create) atau Info Saldo + Pintasan Reconcile (Edit)
              if (!_isEditMode) ...[
                Text(
                  _accountType == 'LIABILITY'
                      ? strings.initialDebtLabel
                      : strings.initialBalanceLabel,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  key: const Key('input_account_initial_balance'),
                  controller: _balanceController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    RupiahInputFormatter(),
                  ],
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  decoration: const InputDecoration(
                    prefixText: 'Rp ',
                    hintText: '0',
                  ),
                ),
                const SizedBox(height: 16),
                if (_accountType == 'LIABILITY') ...[
                  Material(
                    color: palette.softContainer.withValues(alpha: 0.55),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.control),
                      side: BorderSide(color: palette.surfaceBorder),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: SwitchListTile.adaptive(
                      key: const Key('switch_initial_debt_sync_paylater'),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      value: _syncInitialDebtToPayLaterPocket,
                      activeThumbColor: palette.primaryAction,
                      onChanged: _isSubmitting
                          ? null
                          : (val) => setState(
                                () => _syncInitialDebtToPayLaterPocket = val,
                              ),
                      title: Text(
                        strings.initialDebtSyncPayLaterTitle,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        strings.initialDebtSyncPayLaterSubtitle,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ] else ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: palette.backgroundCanvas,
                    borderRadius: BorderRadius.circular(AppRadii.control),
                    border: Border.all(color: palette.surfaceBorder),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              strings.currentBalanceReadOnlyLabel,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: palette.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                CurrencyFormatter.formatRupiah(
                                  widget.account!.balance,
                                ),
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: palette.textPrimary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton.icon(
                        key: const Key('btn_edit_open_reconcile'),
                        onPressed: _isSubmitting
                            ? null
                            : () {
                                final targetAccount = widget.account!;
                                final parentContext =
                                    Navigator.of(context).context;
                                Navigator.of(context).pop();
                                showReconcileAccountSheet(
                                  parentContext,
                                  account: targetAccount,
                                );
                              },
                        icon: const Icon(Icons.tune_rounded, size: 16),
                        label: Text(strings.reconcileBalanceButton),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // Switch Akun Utama (khusus LIQUID; terkunci bila sedang menjadi default aktif)
              if (_accountType == 'LIQUID') ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: palette.backgroundCanvas,
                    borderRadius: BorderRadius.circular(AppRadii.control),
                    border: Border.all(color: palette.surfaceBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  strings.setAsDefaultPaymentTitle,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: palette.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _isLockedDefault
                                      ? strings.defaultAccountLockedHint
                                      : strings.setAsDefaultPaymentSubtitle,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: palette.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Switch(
                            key: const Key('switch_account_default'),
                            value: _isLockedDefault ? true : _isDefaultPayment,
                            onChanged: (_isSubmitting || _isLockedDefault)
                                ? null
                                : (val) {
                                    setState(() => _isDefaultPayment = val);
                                  },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
              ],

              // Tombol Simpan
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  key: const Key('btn_save_account'),
                  onPressed: _isSubmitting ? null : _handleSave,
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(strings.saveAccountButton),
                ),
              ),

              if (_isEditMode) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: TextButton.icon(
                    key: const Key('btn_delete_account'),
                    onPressed: _isSubmitting ? null : _handleDelete,
                    style: TextButton.styleFrom(
                      foregroundColor: palette.deficitAlert,
                    ),
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: Text(strings.deleteAccountButton),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
