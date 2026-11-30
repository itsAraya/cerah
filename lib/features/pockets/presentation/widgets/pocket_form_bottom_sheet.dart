import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/models/pocket_model.dart';
import '../../../../core/preferences/app_preferences_provider.dart';
import '../../../../core/providers/finance_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/widgets/cerah_snackbar.dart';
import '../split_bill_screen.dart';
import '../utils/pocket_ui_helpers.dart';
import 'close_pocket_dialog.dart';

Future<void> showPocketFormBottomSheet(
  BuildContext context, {
  PocketModel? pocket,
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
    builder: (context) => PocketFormBottomSheet(pocket: pocket),
  );
}

class PocketFormBottomSheet extends ConsumerStatefulWidget {
  final PocketModel? pocket;

  const PocketFormBottomSheet({
    super.key,
    this.pocket,
  });

  @override
  ConsumerState<PocketFormBottomSheet> createState() =>
      _PocketFormBottomSheetState();
}

class _PocketFormBottomSheetState extends ConsumerState<PocketFormBottomSheet> {
  static const _uuid = Uuid();

  late final TextEditingController _nameController;
  late final TextEditingController _targetController;
  late final TextEditingController _allocatedController;
  late final TextEditingController _customSplitController;
  late final TextEditingController _billingPeriodController;

  late String _selectedIcon;
  late String _behaviorType;
  late String _allocationRule;
  late String _billingPeriodUnit;
  late bool _isRecurring;
  late bool _isHidden;

  String? _errorMessage;
  bool _isSubmitting = false;
  bool _showActionsMenu = false;

  bool get _isEditMode => widget.pocket != null;

  @override
  void initState() {
    super.initState();
    final p = widget.pocket;
    _nameController = TextEditingController(text: p?.name ?? '');
    _targetController = TextEditingController(
      text: p != null && p.targetAmount > 0
          ? CurrencyFormatter.formatPlainNumber(p.targetAmount)
          : '',
    );
    _allocatedController = TextEditingController(
      text: p != null && p.allocatedAmount > 0
          ? CurrencyFormatter.formatPlainNumber(p.allocatedAmount)
          : '',
    );
    _customSplitController = TextEditingController(
      text: p != null && p.customSplitValue > 0
          ? (p.allocationRule == 'FIXED_PER_INCOME'
              ? CurrencyFormatter.formatPlainNumber(p.customSplitValue)
              : p.customSplitValue.toString())
          : '',
    );
    _billingPeriodController = TextEditingController(
      text: (p?.billingPeriodValue ?? 1).clamp(1, 999).toString(),
    );

    _selectedIcon = p?.icon ?? 'family_restroom';
    _behaviorType = p?.behaviorType ?? 'FIXED_COMMITMENT';
    _allocationRule = p?.allocationRule ?? 'AUTO_BY_CYCLE';
    _billingPeriodUnit = p?.billingPeriodUnit ?? PocketModel.periodUnitMonth;
    _isRecurring = p?.isRecurring ?? true;
    _isHidden = p?.isHidden ?? false;

    _targetController.addListener(_onAllocatedChanged);
    _allocatedController.addListener(_onAllocatedChanged);
    _billingPeriodController.addListener(_onAllocatedChanged);
  }

  void _onAllocatedChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _targetController.removeListener(_onAllocatedChanged);
    _allocatedController.removeListener(_onAllocatedChanged);
    _billingPeriodController.removeListener(_onAllocatedChanged);
    _nameController.dispose();
    _targetController.dispose();
    _allocatedController.dispose();
    _customSplitController.dispose();
    _billingPeriodController.dispose();
    super.dispose();
  }

  int get _parsedBillingPeriodValue {
    final parsed = int.tryParse(_billingPeriodController.text.trim()) ?? 1;
    return parsed < 1 ? 1 : parsed;
  }

  int _computeProjectedSafeToSpend(int currentSafeToSpend) {
    final newAllocated =
        CurrencyFormatter.parseRupiah(_allocatedController.text);
    final oldPocket = widget.pocket;
    final oldLocked = (oldPocket != null &&
            oldPocket.isActive &&
            oldPocket.behaviorType != PocketModel.behaviorDebtReceivable)
        ? oldPocket.allocatedAmount
        : 0;
    final newLocked = _behaviorType != PocketModel.behaviorDebtReceivable
        ? newAllocated
        : 0;
    return currentSafeToSpend + oldLocked - newLocked;
  }

  void _handleLockFullDebt() {
    final targetVal = CurrencyFormatter.parseRupiah(_targetController.text);
    if (targetVal <= 0) {
      _allocatedController.text = '';
    } else {
      _allocatedController.text =
          CurrencyFormatter.formatPlainNumber(targetVal);
    }
    setState(() {});
  }

  Future<void> _handleSave() async {
    final strings = AppStrings.of(context);
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _errorMessage = strings.pocketNameRequiredError);
      return;
    }

    final isReceivable = _behaviorType == PocketModel.behaviorDebtReceivable;
    final targetAmount = isReceivable
        ? 0
        : CurrencyFormatter.parseRupiah(_targetController.text);
    final allocatedAmount =
        CurrencyFormatter.parseRupiah(_allocatedController.text);
    final effectiveAllocationRule =
        isReceivable ? 'AUTO_BY_CYCLE' : _allocationRule;

    var customSplitValue = 0;
    if (!isReceivable && effectiveAllocationRule == 'CUSTOM_PERCENTAGE') {
      final digits =
          _customSplitController.text.replaceAll(RegExp(r'[^0-9]'), '');
      final pct = int.tryParse(digits) ?? 0;
      if (pct < 1 || pct > 100) {
        setState(
          () => _errorMessage = strings.customPercentageRangeError,
        );
        return;
      }
      customSplitValue = pct;
    } else if (!isReceivable && effectiveAllocationRule == 'FIXED_PER_INCOME') {
      final fixedVal =
          CurrencyFormatter.parseRupiah(_customSplitController.text);
      if (fixedVal <= 0) {
        setState(
          () => _errorMessage = strings.fixedPerIncomeRangeError,
        );
        return;
      }
      customSplitValue = fixedVal;
    }

    setState(() {
      _errorMessage = null;
      _isSubmitting = true;
    });

    try {
      final repo = ref.read(financeRepositoryProvider);
      final billingPeriodVal = isReceivable ? 1 : _parsedBillingPeriodValue;
      final billingPeriodUnit =
          isReceivable ? PocketModel.periodUnitMonth : _billingPeriodUnit;
      final isRecurring = isReceivable ? false : _isRecurring;

      if (_isEditMode) {
        final updated = widget.pocket!.copyWith(
          name: name,
          icon: _selectedIcon,
          behaviorType: _behaviorType,
          targetAmount: targetAmount,
          allocatedAmount: allocatedAmount,
          allocationRule: effectiveAllocationRule,
          customSplitValue: customSplitValue,
          isActive: true,
          billingPeriodValue: billingPeriodVal,
          billingPeriodUnit: billingPeriodUnit,
          isRecurring: isRecurring,
          isHidden: _isHidden,
          isCompleted: false,
        );
        await repo.updatePocket(updated);
      } else {
        final created = PocketModel(
          id: 'pocket_${_uuid.v4()}',
          name: name,
          icon: _selectedIcon,
          behaviorType: _behaviorType,
          targetAmount: targetAmount,
          allocatedAmount: allocatedAmount,
          allocationRule: effectiveAllocationRule,
          customSplitValue: customSplitValue,
          isActive: true,
          billingPeriodValue: billingPeriodVal,
          billingPeriodUnit: billingPeriodUnit,
          isRecurring: isRecurring,
          isHidden: _isHidden,
          isCompleted: false,
        );
        await repo.createPocket(created);
      }

      if (!mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      Navigator.of(context).pop();
      showCerahSnackBar(
        context,
        messenger: messenger,
        message: _isEditMode
            ? strings.pocketUpdatedSnackbar(name)
            : strings.pocketCreatedSnackbar(name),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal menyimpan pocket: $e';
        _isSubmitting = false;
      });
    }
  }

  Future<void> _handleDeactivate() async {
    final pocket = widget.pocket;
    if (pocket == null) return;
    final strings = AppStrings.of(context);

    setState(() => _isSubmitting = true);
    try {
      await ref
          .read(financeRepositoryProvider)
          .setPocketActive(pocket.id, false);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      Navigator.of(context).pop();
      showCerahSnackBar(
        context,
        messenger: messenger,
        message: strings.pocketDeactivatedSnackbar(pocket.name),
        tone: CerahSnackBarTone.info,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal menonaktifkan pocket: $e';
        _isSubmitting = false;
      });
    }
  }

  Future<void> _handleDelete() async {
    final pocket = widget.pocket;
    if (pocket == null) return;
    final strings = AppStrings.of(context);
    final palette = AppPalette.of(context);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.deletePocketDialogTitle),
        content: Text(
          strings.deletePocketDialogBody(
            pocket.name,
            CurrencyFormatter.formatRupiah(pocket.allocatedAmount),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(strings.cancelButton),
          ),
          FilledButton(
            key: const Key('btn_confirm_delete_pocket'),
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

    setState(() => _isSubmitting = true);
    try {
      await ref.read(financeRepositoryProvider).deletePocket(pocket.id);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      Navigator.of(context).pop();
      showCerahSnackBar(
        context,
        messenger: messenger,
        message: strings.pocketDeletedSnackbar(pocket.name),
        tone: CerahSnackBarTone.info,
        icon: Icons.delete_outline_rounded,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal menghapus pocket: $e';
        _isSubmitting = false;
      });
    }
  }

  Future<void> _handleClosePocket() async {
    final pocket = widget.pocket;
    if (pocket == null) return;
    final strings = AppStrings.of(context);
    final accounts = ref.read(accountsStreamProvider).valueOrNull ?? const [];
    final liquidAccounts = accounts.where((a) => a.type == 'LIQUID').toList();

    final choice = await showClosePocketDialog(
      context,
      pocket: pocket,
      liquidAccounts: liquidAccounts,
    );

    if (choice == null || !mounted) return;

    setState(() => _isSubmitting = true);
    try {
      final repo = ref.read(financeRepositoryProvider);
      if (choice.action == ClosePocketAction.recordFinalExpense &&
          choice.accountId != null) {
        final now = ref.read(transactionClockProvider)();
        await repo.closePocketWithFinalExpense(
          pocketId: pocket.id,
          accountId: choice.accountId!,
          timestamp: now,
          note: choice.note,
        );
        if (!mounted) return;
        final messenger = ScaffoldMessenger.maybeOf(context);
        Navigator.of(context).pop();
        showCerahSnackBar(
          context,
          messenger: messenger,
          message: strings.pocketClosedWithExpenseSnackbar(
            pocket.name,
            CurrencyFormatter.formatRupiah(pocket.allocatedAmount),
          ),
          tone: CerahSnackBarTone.success,
          icon: Icons.check_circle_outline_rounded,
        );
      } else {
        await repo.closePocketReleaseFunds(pocket.id);
        if (!mounted) return;
        final messenger = ScaffoldMessenger.maybeOf(context);
        Navigator.of(context).pop();
        showCerahSnackBar(
          context,
          messenger: messenger,
          message: strings.pocketClosedReleaseSnackbar(pocket.name),
          tone: CerahSnackBarTone.success,
          icon: Icons.check_circle_outline_rounded,
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal menutup pocket: $e';
        _isSubmitting = false;
      });
    }
  }

  Future<void> _handleResetPeriod() async {
    final pocket = widget.pocket;
    if (pocket == null) return;
    final strings = AppStrings.of(context);
    final palette = AppPalette.of(context);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.resetPocketPeriodDialogTitle),
        content: Text(
          strings.resetPocketPeriodDialogBody(
            pocket.name,
            CurrencyFormatter.formatRupiah(pocket.allocatedAmount),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(strings.cancelButton),
          ),
          FilledButton(
            key: const Key('btn_confirm_reset_pocket_period'),
            style: FilledButton.styleFrom(
              backgroundColor: palette.primaryAction,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(strings.resetPocketPeriodButton),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isSubmitting = true);
    try {
      await ref.read(financeRepositoryProvider).resetPocketPeriod(pocket.id);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      Navigator.of(context).pop();
      showCerahSnackBar(
        context,
        messenger: messenger,
        message: strings.pocketPeriodResetSnackbar(pocket.name),
        tone: CerahSnackBarTone.info,
        icon: Icons.restart_alt_rounded,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal mereset periode pocket: $e';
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
    final currentSafeToSpend = safeToSpendAsync.value ?? 0;
    final projectedSafeToSpend =
        _computeProjectedSafeToSpend(currentSafeToSpend);
    final isDebtPayable = _behaviorType == PocketModel.behaviorDebtPayable;
    final isDebtReceivable =
        _behaviorType == PocketModel.behaviorDebtReceivable;
    final willBeDeficit = !isDebtReceivable && projectedSafeToSpend < 0;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Drag Handle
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

            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    _isEditMode
                        ? strings.editPocketTitle
                        : strings.addNewPocketTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 20,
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
            const SizedBox(height: 12),

            // Nama Pocket
            _SectionLabel(strings.pocketNameLabel, palette: palette),
            const SizedBox(height: 6),
            TextField(
              key: const Key('pocket_name_field'),
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              style: TextStyle(color: palette.textPrimary),
              decoration: InputDecoration(
                hintText: strings.pocketNameHint,
              ),
            ),
            const SizedBox(height: 16),

            // Pilihan Ikon
            _SectionLabel(strings.chooseIconLabel, palette: palette),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: PocketUiHelpers.iconOptions.map((option) {
                final isSelected = _selectedIcon == option.key;
                final onPrimary =
                    palette.isDark ? const Color(0xFF081E2E) : Colors.white;
                return ChoiceChip(
                  key: Key('pocket_icon_${option.key}'),
                  side: BorderSide.none,
                  avatar: Icon(
                    option.icon,
                    size: 16,
                    color: isSelected
                        ? onPrimary
                        : palette.softContainerText,
                  ),
                  label: Text(
                    strings.pocketIconLabel(option.key, option.label),
                  ),
                  selected: isSelected,
                  selectedColor: palette.primaryAction,
                  backgroundColor: palette.softContainer,
                  labelStyle: TextStyle(
                    color: isSelected
                        ? onPrimary
                        : palette.softContainerText,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                  showCheckmark: false,
                  onSelected: (_) =>
                      setState(() => _selectedIcon = option.key),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            // Tipe Perilaku (behavior_type)
            _SectionLabel(strings.envelopeTypeLabel, palette: palette),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: PocketUiHelpers.behaviorOptions.map((option) {
                final isSelected = _behaviorType == option.value;
                final onPrimary =
                    palette.isDark ? const Color(0xFF081E2E) : Colors.white;
                return ChoiceChip(
                  key: Key('pocket_behavior_${option.value}'),
                  side: BorderSide.none,
                  label: Text(
                    strings.pocketBehaviorLabel(option.value, option.label),
                  ),
                  selected: isSelected,
                  selectedColor: palette.primaryAction,
                  backgroundColor: palette.softContainer,
                  labelStyle: TextStyle(
                    color: isSelected
                        ? onPrimary
                        : palette.softContainerText,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                  showCheckmark: false,
                  onSelected: (_) =>
                      setState(() => _behaviorType = option.value),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            // Target & Dana Terkunci / Piutang
            if (isDebtReceivable) ...[
              // Aksi cepat Patungan / Split Bill (Tiket 3.7)
              InkWell(
                key: const Key('btn_open_split_bill_from_form'),
                onTap: () {
                  final draftTitle = _nameController.text.trim();
                  final navigator = Navigator.of(context);
                  navigator.pop();
                  navigator.push(
                    MaterialPageRoute<void>(
                      builder: (_) => SplitBillScreen(
                        existingPocket: widget.pocket,
                        initialTitle:
                            draftTitle.isNotEmpty ? draftTitle : null,
                      ),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: palette.softContainer.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: palette.primaryAction.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: palette.primaryAction.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.call_split_rounded,
                          size: 20,
                          color: palette.primaryAction,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              strings.splitBillActionTitle,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: palette.softContainerText,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              strings.splitBillActionSubtitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                color: palette.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 14,
                        color: palette.softContainerText,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              _SectionLabel(strings.currentReceivableLabel, palette: palette),
              const SizedBox(height: 6),
              TextField(
                key: const Key('pocket_allocated_field'),
                controller: _allocatedController,
                keyboardType: TextInputType.number,
                inputFormatters: const [RupiahInputFormatter()],
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                decoration: InputDecoration(
                  prefixText: 'Rp ',
                  hintText: strings.receivableHint,
                ),
              ),
            ] else ...[
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _SectionLabel(
                          isDebtPayable
                              ? strings.totalRemainingMyDebtLabel
                              : strings.budgetTargetLabel,
                          palette: palette,
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          key: const Key('pocket_target_field'),
                          controller: _targetController,
                          keyboardType: TextInputType.number,
                          inputFormatters: const [RupiahInputFormatter()],
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                          decoration: const InputDecoration(
                            prefixText: 'Rp ',
                            hintText: '200.000',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _SectionLabel(
                          isDebtPayable
                              ? strings.lockNowLabel
                              : (_isEditMode
                                  ? strings.lockedFundsLabel
                                  : strings.initialLockOptionalLabel),
                          palette: palette,
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          key: const Key('pocket_allocated_field'),
                          controller: _allocatedController,
                          keyboardType: TextInputType.number,
                          inputFormatters: const [RupiahInputFormatter()],
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                          decoration: const InputDecoration(
                            prefixText: 'Rp ',
                            hintText: '0',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (isDebtPayable) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: ActionChip(
                    key: const Key('btn_lock_full_debt'),
                    side: BorderSide.none,
                    avatar: Icon(
                      Icons.lock_rounded,
                      size: 15,
                      color: palette.primaryAction,
                    ),
                    label: Text(strings.lockFullAction),
                    backgroundColor: palette.softContainer,
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: palette.softContainerText,
                    ),
                    onPressed: _handleLockFullDebt,
                  ),
                ),
              ],
            ],

            // Live Deficit Warning Banner
            if (willBeDeficit) ...[
              const SizedBox(height: 12),
              Container(
                key: const Key('pocket_deficit_warning'),
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: palette.deficitBackground,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: palette.deficitBorder),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      size: 18,
                      color: palette.deficitAlert,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        strings.deficitWarningBanner(
                          CurrencyFormatter.formatRupiah(projectedSafeToSpend),
                        ),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: palette.deficitAlert,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Periode Tagihan, Sifat Tagihan, & Aturan Potongan (non-DEBT_RECEIVABLE)
            if (!isDebtReceivable) ...[
              const SizedBox(height: 16),
              _SectionLabel(strings.billingPeriodLabel, palette: palette),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 82,
                    child: TextField(
                      key: const Key('pocket_billing_period_value_field'),
                      controller: _billingPeriodController,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(3),
                      ],
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: palette.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                      decoration: InputDecoration(
                        hintText: '1',
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: const [
                        PocketModel.periodUnitDay,
                        PocketModel.periodUnitWeek,
                        PocketModel.periodUnitMonth,
                        PocketModel.periodUnitYear,
                      ].map((unit) {
                        final isSelected = _billingPeriodUnit == unit;
                        final onPrimary = palette.isDark
                            ? const Color(0xFF081E2E)
                            : Colors.white;
                        return ChoiceChip(
                          key: Key('pocket_period_unit_$unit'),
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          side: BorderSide.none,
                          showCheckmark: false,
                          label: Text(strings.periodUnitChipLabel(unit)),
                          selected: isSelected,
                          selectedColor: palette.primaryAction,
                          backgroundColor: palette.softContainer,
                          labelStyle: TextStyle(
                            color: isSelected
                                ? onPrimary
                                : palette.softContainerText,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                          onSelected: (_) =>
                              setState(() => _billingPeriodUnit = unit),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
              Builder(
                builder: (context) {
                  final cycleAsync = ref.watch(cycleSettingsStreamProvider);
                  final activeCycleDays =
                      cycleAsync.valueOrNull?.cycleDurationDays ?? 14;
                  final engine = ref.watch(recalculationEngineProvider);
                  final draftTarget =
                      CurrencyFormatter.parseRupiah(_targetController.text);
                  var draftSplit = 0;
                  if (_allocationRule == 'CUSTOM_PERCENTAGE') {
                    final digits = _customSplitController.text
                        .replaceAll(RegExp(r'[^0-9]'), '');
                    draftSplit = int.tryParse(digits) ?? 0;
                  } else if (_allocationRule == 'FIXED_PER_INCOME') {
                    draftSplit = CurrencyFormatter.parseRupiah(
                      _customSplitController.text,
                    );
                  }
                  final draftPocket = PocketModel(
                    id: 'draft',
                    name: 'Draft',
                    icon: _selectedIcon,
                    behaviorType: _behaviorType,
                    targetAmount: draftTarget,
                    allocatedAmount: 0,
                    allocationRule: _allocationRule,
                    customSplitValue: draftSplit,
                    billingPeriodValue: _parsedBillingPeriodValue,
                    billingPeriodUnit: _billingPeriodUnit,
                    isRecurring: _isRecurring,
                  );
                  final previewCut = engine.calculatePocketRawCut(
                    draftPocket,
                    activeCycleDays,
                  );
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Container(
                      key: const Key('pocket_cycle_deduction_preview'),
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: palette.softContainer.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        strings.pocketCycleDeductionPreview(
                          activeCycleDays,
                          CurrencyFormatter.formatRupiah(previewCut),
                        ),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: palette.softContainerText,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
              _SectionLabel(strings.billNatureLabel, palette: palette),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    key: const Key('pocket_recurring_true'),
                    side: BorderSide.none,
                    showCheckmark: false,
                    label: Text(strings.billNatureRecurringChip),
                    selected: _isRecurring,
                    selectedColor: palette.primaryAction,
                    backgroundColor: palette.softContainer,
                    labelStyle: TextStyle(
                      color: _isRecurring
                          ? (palette.isDark
                              ? const Color(0xFF081E2E)
                              : Colors.white)
                          : palette.softContainerText,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                    onSelected: (_) => setState(() => _isRecurring = true),
                  ),
                  ChoiceChip(
                    key: const Key('pocket_recurring_false'),
                    side: BorderSide.none,
                    showCheckmark: false,
                    label: Text(strings.billNatureOneTimeChip),
                    selected: !_isRecurring,
                    selectedColor: palette.primaryAction,
                    backgroundColor: palette.softContainer,
                    labelStyle: TextStyle(
                      color: !_isRecurring
                          ? (palette.isDark
                              ? const Color(0xFF081E2E)
                              : Colors.white)
                          : palette.softContainerText,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                    onSelected: (_) => setState(() => _isRecurring = false),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                _isRecurring
                    ? strings.billNatureRecurringDesc
                    : strings.billNatureOneTimeDesc,
                style: TextStyle(
                  fontSize: 11,
                  color: palette.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              _SectionLabel(strings.autoDeductionRuleLabel, palette: palette),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: PocketUiHelpers.allocationRuleOptions.map((option) {
                  final isSelected = _allocationRule == option.value;
                  final onPrimary =
                      palette.isDark ? const Color(0xFF081E2E) : Colors.white;
                  return ChoiceChip(
                    key: Key('pocket_rule_${option.value}'),
                    side: BorderSide.none,
                    label: Text(
                      strings.pocketRuleLabel(option.value, option.label),
                    ),
                    selected: isSelected,
                    selectedColor: palette.primaryAction,
                    backgroundColor: palette.softContainer,
                    labelStyle: TextStyle(
                      color: isSelected
                          ? onPrimary
                          : palette.softContainerText,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                    showCheckmark: false,
                    onSelected: (_) {
                      setState(() {
                        _allocationRule = option.value;
                        _customSplitController.clear();
                        _errorMessage = null;
                      });
                    },
                  );
                }).toList(),
              ),

              if (_allocationRule == 'CUSTOM_PERCENTAGE') ...[
                const SizedBox(height: 12),
                _SectionLabel(strings.customPercentageLabel, palette: palette),
                const SizedBox(height: 6),
                TextField(
                  key: const Key('pocket_custom_split_field'),
                  controller: _customSplitController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(3),
                  ],
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  decoration: InputDecoration(
                    hintText: strings.customPercentageHint,
                    suffixText: '%',
                  ),
                ),
              ] else if (_allocationRule == 'FIXED_PER_INCOME') ...[
                const SizedBox(height: 12),
                _SectionLabel(strings.fixedPerIncomeLabel, palette: palette),
                const SizedBox(height: 6),
                TextField(
                  key: const Key('pocket_custom_split_field'),
                  controller: _customSplitController,
                  keyboardType: TextInputType.number,
                  inputFormatters: const [RupiahInputFormatter()],
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  decoration: InputDecoration(
                    prefixText: 'Rp ',
                    hintText: strings.fixedPerIncomeHint,
                  ),
                ),
              ],
            ],

            const SizedBox(height: 16),

            // Toggle Privasi: Sembunyikan dari Beranda (isHidden)
            Material(
              color: palette.backgroundCanvas,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(color: palette.surfaceBorder),
              ),
              clipBehavior: Clip.antiAlias,
              child: SwitchListTile(
                key: const Key('switch_hide_pocket'),
                value: _isHidden,
                onChanged: _isSubmitting
                    ? null
                    : (val) => setState(() => _isHidden = val),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 4,
                ),
                secondary: Icon(
                  _isHidden
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_outlined,
                  size: 20,
                  color: _isHidden
                      ? palette.primaryAction
                      : palette.textSecondary,
                ),
                title: Text(
                  strings.hideFromHomeTitle,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
                subtitle: Text(
                  strings.hideFromHomeSubtitle,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: palette.textSecondary,
                  ),
                ),
              ),
            ),

            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: palette.deficitAlert,
                ),
              ),
            ],

            const SizedBox(height: 20),

            // Expandable Actions Menu (Edit Mode Only — Reset, Selesai, Jeda, Hapus)
            if (_isEditMode)
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                alignment: Alignment.bottomCenter,
                child: _showActionsMenu
                    ? Container(
                        key: const Key('pocket_edit_actions_menu'),
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: palette.backgroundCanvas,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: palette.surfaceBorder),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (!isDebtReceivable && _isRecurring) ...[
                              _PocketActionMenuItem(
                                buttonKey: const Key('btn_reset_pocket_period'),
                                icon: Icons.restart_alt_rounded,
                                label: strings.resetPocketPeriodButton,
                                iconBackgroundColor: palette.softContainer,
                                iconColor: palette.softContainerText,
                                textColor: palette.textPrimary,
                                onTap: _isSubmitting
                                    ? null
                                    : () {
                                        setState(
                                          () => _showActionsMenu = false,
                                        );
                                        _handleResetPeriod();
                                      },
                              ),
                              Divider(
                                height: 1,
                                thickness: 1,
                                color: palette.surfaceBorder,
                              ),
                            ],
                            _PocketActionMenuItem(
                              buttonKey: const Key('btn_mark_pocket_done'),
                              icon: Icons.check_circle_outline_rounded,
                              label: strings.closePocketButton,
                              iconBackgroundColor: palette.positiveBackground,
                              iconColor: palette.positiveIndicator,
                              textColor: palette.positiveIndicator,
                              onTap: _isSubmitting
                                  ? null
                                  : () {
                                      setState(() => _showActionsMenu = false);
                                      _handleClosePocket();
                                    },
                            ),
                            Divider(
                              height: 1,
                              thickness: 1,
                              color: palette.surfaceBorder,
                            ),
                            _PocketActionMenuItem(
                              buttonKey: const Key('btn_deactivate_pocket'),
                              icon: Icons.pause_circle_outline_rounded,
                              label: strings.pausePocketButton,
                              iconBackgroundColor: palette.surfaceCard,
                              iconColor: palette.textSecondary,
                              textColor: palette.textPrimary,
                              onTap: _isSubmitting
                                  ? null
                                  : () {
                                      setState(() => _showActionsMenu = false);
                                      _handleDeactivate();
                                    },
                            ),
                            Divider(
                              height: 1,
                              thickness: 1,
                              color: palette.surfaceBorder,
                            ),
                            _PocketActionMenuItem(
                              buttonKey: const Key('btn_delete_pocket'),
                              icon: Icons.delete_outline_rounded,
                              label: strings.deletePermanentlyButton,
                              iconBackgroundColor: palette.deficitBackground,
                              iconColor: palette.deficitAlert,
                              textColor: palette.deficitAlert,
                              onTap: _isSubmitting
                                  ? null
                                  : () {
                                      setState(() => _showActionsMenu = false);
                                      _handleDelete();
                                    },
                            ),
                          ],
                        ),
                      )
                    : const SizedBox.shrink(),
              ),

            // Bottom Action Bar: Save (7) : Menu 3 Garis <-> X (3) pada Edit Mode
            if (_isEditMode)
              Row(
                key: const Key('pocket_edit_bottom_bar'),
                children: [
                  Expanded(
                    flex: 7,
                    child: SizedBox(
                      height: 52,
                      child: FilledButton(
                        key: const Key('btn_save_pocket'),
                        onPressed: _isSubmitting ? null : _handleSave,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(strings.saveChangesButton),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 3,
                    child: Tooltip(
                      message: _showActionsMenu
                          ? (strings.isEn ? 'Close Menu' : 'Tutup Menu')
                          : (strings.isEn ? 'More Actions' : 'Aksi Lainnya'),
                      child: Semantics(
                        button: true,
                        enabled: !_isSubmitting,
                        toggled: _showActionsMenu,
                        label: _showActionsMenu
                            ? (strings.isEn ? 'Close Menu' : 'Tutup Menu')
                            : (strings.isEn ? 'More Actions' : 'Aksi Lainnya'),
                        child: Material(
                          color: _showActionsMenu
                              ? palette.backgroundCanvas
                              : palette.softContainer,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              AppRadii.control,
                            ),
                            side: _showActionsMenu
                                ? BorderSide(
                                    color: palette.primaryAction,
                                    width: 1.5,
                                  )
                                : BorderSide.none,
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            key: const Key('btn_pocket_actions_menu'),
                            onTap: _isSubmitting
                                ? null
                                : () => setState(
                                      () => _showActionsMenu = !_showActionsMenu,
                                    ),
                            child: SizedBox(
                              height: 52,
                              child: Center(
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 220),
                                  switchInCurve: Curves.easeOutCubic,
                                  switchOutCurve: Curves.easeInCubic,
                                  transitionBuilder: (child, animation) {
                                    return RotationTransition(
                                      turns: Tween<double>(
                                        begin: 0.75,
                                        end: 1.0,
                                      ).animate(animation),
                                      child: FadeTransition(
                                        opacity: animation,
                                        child: child,
                                      ),
                                    );
                                  },
                                  child: Icon(
                                    _showActionsMenu
                                        ? Icons.close_rounded
                                        : Icons.menu_rounded,
                                    key: ValueKey<bool>(_showActionsMenu),
                                    size: 22,
                                    color: _showActionsMenu
                                        ? palette.primaryAction
                                        : palette.softContainerText,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              )
            else
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  key: const Key('btn_save_pocket'),
                  onPressed: _isSubmitting ? null : _handleSave,
                  child: Text(strings.savePocketButton),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PocketActionMenuItem extends StatelessWidget {
  final Key buttonKey;
  final IconData icon;
  final String label;
  final Color iconBackgroundColor;
  final Color iconColor;
  final Color textColor;
  final VoidCallback? onTap;

  const _PocketActionMenuItem({
    required this.buttonKey,
    required this.icon,
    required this.label,
    required this.iconBackgroundColor,
    required this.iconColor,
    required this.textColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return InkWell(
      key: buttonKey,
      onTap: onTap,
      child: Opacity(
        opacity: enabled ? 1.0 : 0.45,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: iconBackgroundColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  icon,
                  size: 18,
                  color: iconColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  final AppPalette palette;

  const _SectionLabel(this.text, {required this.palette});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: palette.textSecondary,
      ),
    );
  }
}
