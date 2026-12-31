import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/models/account_model.dart';
import '../../../../core/preferences/app_preferences_provider.dart';
import '../../../../core/providers/finance_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/widgets/cerah_snackbar.dart';

Future<void> showReconcileAccountSheet(
  BuildContext context, {
  required AccountModel account,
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
    builder: (context) => ReconcileAccountSheet(account: account),
  );
}

class ReconcileAccountSheet extends ConsumerStatefulWidget {
  final AccountModel account;

  const ReconcileAccountSheet({
    super.key,
    required this.account,
  });

  @override
  ConsumerState<ReconcileAccountSheet> createState() =>
      _ReconcileAccountSheetState();
}

class _ReconcileAccountSheetState extends ConsumerState<ReconcileAccountSheet> {
  late final TextEditingController _actualBalanceController;
  late final TextEditingController _merchantController;
  late final TextEditingController _noteController;

  late bool _recordAdjustmentTransaction;
  late bool _syncPayLaterPocket;
  bool _isSubmitting = false;
  String? _errorMessage;

  bool get _isLiability => widget.account.type == 'LIABILITY';

  @override
  void initState() {
    super.initState();
    // Jika saldo tercatat negatif (khusus LIQUID), prefills '0' sementara
    // saldo tercatat negatif tetap ditampilkan jujur dan delta dihitung akurat
    // (actualBalance - previousBalance).
    final initialText = widget.account.balance > 0
        ? CurrencyFormatter.formatPlainNumber(widget.account.balance)
        : '0';
    _actualBalanceController = TextEditingController(text: initialText);
    _merchantController = TextEditingController();
    _noteController = TextEditingController();
    _recordAdjustmentTransaction = _isLiability;
    _syncPayLaterPocket = _isLiability;
    _actualBalanceController.addListener(_onInputChanged);
  }

  void _onInputChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _actualBalanceController.removeListener(_onInputChanged);
    _actualBalanceController.dispose();
    _merchantController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  int get _parsedActualBalance =>
      CurrencyFormatter.parseRupiah(_actualBalanceController.text);

  int get _delta => _parsedActualBalance - widget.account.balance;

  String _formatSignedDelta(int delta, AppStrings strings) {
    if (delta == 0) return strings.balanceAlreadyMatchesLabel;
    if (delta > 0) return '+${CurrencyFormatter.formatRupiah(delta)}';
    return CurrencyFormatter.formatRupiah(delta);
  }

  Future<void> _handleConfirm() async {
    if (_isSubmitting) return;
    final strings = AppStrings.of(context);
    final actualBalance = _parsedActualBalance;
    final delta = actualBalance - widget.account.balance;

    if (delta == 0) {
      final messenger = ScaffoldMessenger.maybeOf(context);
      Navigator.of(context).pop();
      showCerahSnackBar(
        context,
        messenger: messenger,
        message: strings.reconcileNoChangeSnackbar,
        tone: CerahSnackBarTone.info,
      );
      return;
    }

    setState(() {
      _errorMessage = null;
      _isSubmitting = true;
    });

    try {
      final repo = ref.read(financeRepositoryProvider);
      final nowMs = ref.read(transactionClockProvider)();
      await repo.reconcileAccountBalance(
        accountId: widget.account.id,
        actualBalance: actualBalance,
        recordAdjustmentTransaction: _recordAdjustmentTransaction,
        syncPayLaterPocket: _isLiability && _syncPayLaterPocket,
        timestamp: nowMs,
        merchant: _recordAdjustmentTransaction && _isLiability
            ? _merchantController.text.trim()
            : null,
        note: _recordAdjustmentTransaction ? _noteController.text.trim() : null,
      );

      if (!mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      Navigator.of(context).pop();
      showCerahSnackBar(
        context,
        messenger: messenger,
        message: strings.reconcileSuccessSnackbar(
          widget.account.name,
          CurrencyFormatter.formatRupiah(actualBalance),
        ),
      );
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
    final safeToSpendAsync = ref.watch(mainSafeToSpendProvider);
    final currentSafeToSpend = safeToSpendAsync.valueOrNull;

    final isLiability = _isLiability;
    final delta = _delta;
    final int? projectedSafeToSpend;
    if (currentSafeToSpend == null) {
      projectedSafeToSpend = null;
    } else if (!isLiability) {
      projectedSafeToSpend = currentSafeToSpend + delta;
    } else if (_syncPayLaterPocket) {
      // Kenaikan utang PayLater mengunci kas di Pocket PayLater -> Main Safe-to-Spend berkurang
      projectedSafeToSpend = currentSafeToSpend - delta;
    } else {
      projectedSafeToSpend = null;
    }

    final Color deltaColor;
    if (delta == 0) {
      deltaColor = palette.textSecondary;
    } else if (!isLiability) {
      deltaColor = delta > 0 ? palette.positiveIndicator : palette.deficitAlert;
    } else {
      deltaColor = delta > 0 ? palette.deficitAlert : palette.positiveIndicator;
    }

    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.90,
        ),
        child: SingleChildScrollView(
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

              // Header
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          strings.reconcileSheetTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: palette.textPrimary,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.account.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: palette.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: strings.closeTooltip,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close_rounded, color: palette.textSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              if (_errorMessage != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: palette.deficitBackground,
                    borderRadius: BorderRadius.circular(AppRadii.control),
                    border: Border.all(color: palette.deficitBorder),
                  ),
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

              // Ringkasan Saldo Tercatat
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: palette.backgroundCanvas,
                  borderRadius: BorderRadius.circular(AppRadii.control),
                  border: Border.all(color: palette.surfaceBorder),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        isLiability
                            ? strings.recordedDebtLabel
                            : strings.recordedBalanceLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        CurrencyFormatter.formatRupiah(widget.account.balance),
                        key: const Key('reconcile_recorded_balance'),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: widget.account.balance < 0
                              ? palette.deficitAlert
                              : palette.textPrimary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Input Saldo Aktual
              Text(
                isLiability
                    ? strings.actualDebtInputLabel
                    : strings.actualBalanceInputLabel,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                key: const Key('input_reconcile_balance'),
                controller: _actualBalanceController,
                autofocus: true,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  RupiahInputFormatter(),
                ],
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: palette.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                decoration: const InputDecoration(
                  prefixText: 'Rp ',
                  hintText: '0',
                ),
              ),
              const SizedBox(height: 12),

              // Live Preview Selisih & Proyeksi Safe-to-Spend
              Container(
                key: const Key('reconcile_delta_preview'),
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: delta == 0
                      ? palette.backgroundCanvas
                      : palette.softContainer.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(AppRadii.control),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          strings.balanceDifferenceLabel,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: palette.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(
                              _formatSignedDelta(delta, strings),
                              key: const Key('reconcile_delta_value'),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: deltaColor,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (projectedSafeToSpend != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        strings.projectedSafeToSpendAfterReconcile(
                          CurrencyFormatter.formatRupiah(projectedSafeToSpend),
                        ),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: projectedSafeToSpend < 0
                              ? palette.deficitAlert
                              : palette.softContainerText,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Toggle Sinkronisasi Pocket PayLater & Main Safe-to-Spend (khusus LIABILITY)
              if (isLiability) ...[
                Material(
                  color: palette.softContainer.withValues(alpha: 0.55),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.control),
                    side: BorderSide(color: palette.surfaceBorder),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: SwitchListTile.adaptive(
                    key: const Key('switch_reconcile_sync_paylater'),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 4,
                    ),
                    value: _syncPayLaterPocket,
                    activeThumbColor: palette.primaryAction,
                    onChanged: _isSubmitting
                        ? null
                        : (val) => setState(() => _syncPayLaterPocket = val),
                    title: Text(
                      strings.reconcileSyncPayLaterTitle,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      strings.reconcileSyncPayLaterSubtitle,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: palette.textSecondary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // Pilihan Metode Penyesuaian (Tanpa border pada chip/option)
              Text(
                strings.reconcileModeLabel,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              _buildModeOptionCard(
                key: const Key('reconcile_mode_direct'),
                selected: !_recordAdjustmentTransaction,
                title: strings.reconcileDirectOptionTitle,
                subtitle: strings.reconcileDirectOptionSubtitle,
                icon: Icons.bolt_rounded,
                palette: palette,
                onTap: () =>
                    setState(() => _recordAdjustmentTransaction = false),
              ),
              const SizedBox(height: 8),
              _buildModeOptionCard(
                key: const Key('reconcile_mode_tx'),
                selected: _recordAdjustmentTransaction,
                title: strings.reconcileRecordTxOptionTitle,
                subtitle: strings.reconcileRecordTxOptionSubtitle,
                icon: Icons.receipt_long_rounded,
                palette: palette,
                onTap: () =>
                    setState(() => _recordAdjustmentTransaction = true),
              ),

              if (_recordAdjustmentTransaction) ...[
                if (isLiability) ...[
                  const SizedBox(height: 12),
                  Text(
                    strings.reconcilePayLaterMerchantLabel,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    key: const Key('input_reconcile_merchant'),
                    controller: _merchantController,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      hintText: strings.reconcilePayLaterMerchantHint,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  strings.reconcileNoteLabel,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  key: const Key('input_reconcile_note'),
                  controller: _noteController,
                  decoration: InputDecoration(
                    hintText: strings.reconcileNoteHint,
                  ),
                ),
              ],
              const SizedBox(height: 18),

              // CTA Simpan
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  key: const Key('btn_confirm_reconcile'),
                  onPressed: _isSubmitting ? null : _handleConfirm,
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(strings.confirmReconcileButton),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModeOptionCard({
    required Key key,
    required bool selected,
    required String title,
    required String subtitle,
    required IconData icon,
    required AppPalette palette,
    required VoidCallback onTap,
  }) {
    return Material(
      color: selected ? palette.softContainer : palette.backgroundCanvas,
      borderRadius: BorderRadius.circular(AppRadii.control),
      child: InkWell(
        key: key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.control),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                icon,
                size: 18,
                color: selected
                    ? palette.softContainerText
                    : palette.textSecondary,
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
                        color: selected
                            ? palette.softContainerText
                            : palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 20,
                color: selected ? palette.primaryAction : palette.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
