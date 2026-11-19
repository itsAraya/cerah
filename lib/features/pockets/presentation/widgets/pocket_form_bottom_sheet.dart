import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/models/pocket_model.dart';
import '../../../../core/providers/finance_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../utils/pocket_ui_helpers.dart';

Future<void> showPocketFormBottomSheet(
  BuildContext context, {
  PocketModel? pocket,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surfaceCard,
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

  late String _selectedIcon;
  late String _behaviorType;
  late String _allocationRule;

  String? _errorMessage;
  bool _isSubmitting = false;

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

    _selectedIcon = p?.icon ?? 'family_restroom';
    _behaviorType = p?.behaviorType ?? 'FIXED_COMMITMENT';
    _allocationRule = p?.allocationRule ?? 'AUTO_BY_CYCLE';

    _targetController.addListener(_onAllocatedChanged);
    _allocatedController.addListener(_onAllocatedChanged);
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
    _nameController.dispose();
    _targetController.dispose();
    _allocatedController.dispose();
    _customSplitController.dispose();
    super.dispose();
  }

  int _computeProjectedSafeToSpend(int currentSafeToSpend) {
    final newAllocated = CurrencyFormatter.parseRupiah(_allocatedController.text);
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
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _errorMessage = 'Nama pocket wajib diisi.');
      return;
    }

    final isReceivable =
        _behaviorType == PocketModel.behaviorDebtReceivable;
    final targetAmount = isReceivable
        ? 0
        : CurrencyFormatter.parseRupiah(_targetController.text);
    final allocatedAmount = CurrencyFormatter.parseRupiah(_allocatedController.text);
    final effectiveAllocationRule =
        isReceivable ? 'AUTO_BY_CYCLE' : _allocationRule;

    var customSplitValue = 0;
    if (!isReceivable && effectiveAllocationRule == 'CUSTOM_PERCENTAGE') {
      final digits = _customSplitController.text.replaceAll(RegExp(r'[^0-9]'), '');
      final pct = int.tryParse(digits) ?? 0;
      if (pct < 1 || pct > 100) {
        setState(
          () => _errorMessage = 'Persentase kustom harus berada di antara 1 sampai 100%.',
        );
        return;
      }
      customSplitValue = pct;
    } else if (!isReceivable && effectiveAllocationRule == 'FIXED_PER_INCOME') {
      final fixedVal = CurrencyFormatter.parseRupiah(_customSplitController.text);
      if (fixedVal <= 0) {
        setState(
          () => _errorMessage = 'Nominal tetap per pemasukan harus lebih dari Rp 0.',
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
        );
        await repo.createPocket(created);
      }

      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              _isEditMode
                  ? 'Pocket "$name" berhasil diperbarui'
                  : 'Pocket "$name" berhasil ditambahkan',
            ),
            duration: const Duration(seconds: 2),
          ),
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

    setState(() => _isSubmitting = true);
    try {
      await ref.read(financeRepositoryProvider).setPocketActive(pocket.id, false);
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Pocket "${pocket.name}" dinonaktifkan'),
            duration: const Duration(seconds: 2),
          ),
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

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Pocket?'),
        content: Text(
          'Pocket "${pocket.name}" akan dihapus permanen. Dana terkunci sebesar '
          '${CurrencyFormatter.formatRupiah(pocket.allocatedAmount)} akan kembali ke Uang Bebas Pakai.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            key: const Key('btn_confirm_delete_pocket'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.deficitAlert,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isSubmitting = true);
    try {
      await ref.read(financeRepositoryProvider).deletePocket(pocket.id);
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Pocket "${pocket.name}" dihapus'),
            duration: const Duration(seconds: 2),
          ),
        );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal menghapus pocket: $e';
        _isSubmitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final safeToSpendAsync = ref.watch(mainSafeToSpendProvider);
    final currentSafeToSpend = safeToSpendAsync.value ?? 0;
    final projectedSafeToSpend = _computeProjectedSafeToSpend(currentSafeToSpend);
    final isDebtPayable = _behaviorType == PocketModel.behaviorDebtPayable;
    final isDebtReceivable = _behaviorType == PocketModel.behaviorDebtReceivable;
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
                  color: AppColors.surfaceBorder,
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
                    _isEditMode ? 'Edit Pocket' : 'Tambah Pocket Baru',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, color: AppColors.textSecondary),
                  tooltip: 'Tutup',
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Nama Pocket
            const _SectionLabel('Nama Pocket'),
            const SizedBox(height: 6),
            TextField(
              key: const Key('pocket_name_field'),
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                hintText: 'Contoh: Kirim Kakak, Servis Laptop',
              ),
            ),
            const SizedBox(height: 16),

            // Pilihan Ikon
            const _SectionLabel('Pilih Ikon'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: PocketUiHelpers.iconOptions.map((option) {
                final isSelected = _selectedIcon == option.key;
                return ChoiceChip(
                  key: Key('pocket_icon_${option.key}'),
                  avatar: Icon(
                    option.icon,
                    size: 16,
                    color: isSelected
                        ? Colors.white
                        : AppColors.softContainerText,
                  ),
                  label: Text(option.label),
                  selected: isSelected,
                  selectedColor: AppColors.primaryAction,
                  backgroundColor: AppColors.softContainer,
                  labelStyle: TextStyle(
                    color: isSelected
                        ? Colors.white
                        : AppColors.softContainerText,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _selectedIcon = option.key),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            // Tipe Perilaku (behavior_type)
            const _SectionLabel('Jenis Amplop'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: PocketUiHelpers.behaviorOptions.map((option) {
                final isSelected = _behaviorType == option.value;
                return ChoiceChip(
                  key: Key('pocket_behavior_${option.value}'),
                  label: Text(option.label),
                  selected: isSelected,
                  selectedColor: AppColors.primaryAction,
                  backgroundColor: AppColors.softContainer,
                  labelStyle: TextStyle(
                    color: isSelected
                        ? Colors.white
                        : AppColors.softContainerText,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _behaviorType = option.value),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            // Target & Dana Terkunci / Piutang
            if (isDebtReceivable) ...[
              const _SectionLabel('Nominal Piutang / Talangan Saat Ini'),
              const SizedBox(height: 6),
              TextField(
                key: const Key('pocket_allocated_field'),
                controller: _allocatedController,
                keyboardType: TextInputType.number,
                inputFormatters: const [RupiahInputFormatter()],
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
                decoration: const InputDecoration(
                  prefixText: 'Rp ',
                  hintText: '0 (Kosongkan jika baru akan menalangi)',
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
                              ? 'Total / Sisa Hutangku'
                              : 'Target Anggaran',
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          key: const Key('pocket_target_field'),
                          controller: _targetController,
                          keyboardType: TextInputType.number,
                          inputFormatters: const [RupiahInputFormatter()],
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontFeatures: [FontFeature.tabularFigures()],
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
                              ? 'Dana Dikunci Sekarang'
                              : (_isEditMode
                                  ? 'Dana Terkunci'
                                  : 'Kunci Awal (Opsional)'),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          key: const Key('pocket_allocated_field'),
                          controller: _allocatedController,
                          keyboardType: TextInputType.number,
                          inputFormatters: const [RupiahInputFormatter()],
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontFeatures: [FontFeature.tabularFigures()],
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
                    avatar: const Icon(
                      Icons.lock_rounded,
                      size: 15,
                      color: AppColors.primaryAction,
                    ),
                    label: const Text('Kunci Penuh'),
                    backgroundColor: AppColors.softContainer,
                    side: BorderSide(
                      color: AppColors.primaryAction.withValues(alpha: 0.3),
                    ),
                    labelStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.softContainerText,
                    ),
                    onPressed: _handleLockFullDebt,
                  ),
                ),
              ],
            ],

            // Live Deficit Warning Banner (Delta-aware untuk mode Edit, disembunyikan untuk DEBT_RECEIVABLE)
            if (willBeDeficit) ...[
              const SizedBox(height: 12),
              Container(
                key: const Key('pocket_deficit_warning'),
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.deficitBackground,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.deficitBorder),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      size: 18,
                      color: AppColors.deficitAlert,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Perhatian: Uang Bebas Pakai akan menjadi '
                        '${CurrencyFormatter.formatRupiah(projectedSafeToSpend)} (Defisit).',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.deficitAlert,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Aturan Potongan (allocation_rule — disembunyikan untuk DEBT_RECEIVABLE)
            if (!isDebtReceivable) ...[
              const SizedBox(height: 16),
              const _SectionLabel('Aturan Potongan Otomatis'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: PocketUiHelpers.allocationRuleOptions.map((option) {
                  final isSelected = _allocationRule == option.value;
                  return ChoiceChip(
                    key: Key('pocket_rule_${option.value}'),
                    label: Text(option.label),
                    selected: isSelected,
                    selectedColor: AppColors.primaryAction,
                    backgroundColor: AppColors.softContainer,
                    labelStyle: TextStyle(
                      color: isSelected
                          ? Colors.white
                          : AppColors.softContainerText,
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
                const _SectionLabel('Persentase Potongan per Pemasukan (1–100%)'),
                const SizedBox(height: 6),
                TextField(
                  key: const Key('pocket_custom_split_field'),
                  controller: _customSplitController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(3),
                  ],
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                  decoration: const InputDecoration(
                    hintText: 'Contoh: 50',
                    suffixText: '%',
                  ),
                ),
              ] else if (_allocationRule == 'FIXED_PER_INCOME') ...[
                const SizedBox(height: 12),
                const _SectionLabel('Nominal Tetap per Pemasukan Utama'),
                const SizedBox(height: 6),
                TextField(
                  key: const Key('pocket_custom_split_field'),
                  controller: _customSplitController,
                  keyboardType: TextInputType.number,
                  inputFormatters: const [RupiahInputFormatter()],
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                  decoration: const InputDecoration(
                    prefixText: 'Rp ',
                    hintText: 'Contoh: 100.000',
                  ),
                ),
              ],
            ],

            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.deficitAlert,
                ),
              ),
            ],

            const SizedBox(height: 20),

            // Submit Button
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                key: const Key('btn_save_pocket'),
                onPressed: _isSubmitting ? null : _handleSave,
                child: Text(_isEditMode ? 'Simpan Perubahan' : 'Simpan Pocket'),
              ),
            ),

            // Secondary Actions (Edit Mode Only)
            if (_isEditMode) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('btn_deactivate_pocket'),
                      onPressed: _isSubmitting ? null : _handleDeactivate,
                      icon: const Icon(Icons.visibility_off_outlined, size: 18),
                      label: const Text('Nonaktifkan'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('btn_delete_pocket'),
                      onPressed: _isSubmitting ? null : _handleDelete,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.deficitAlert,
                        side: const BorderSide(color: AppColors.deficitBorder),
                      ),
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: const Text('Hapus'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;

  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: AppColors.textSecondary,
      ),
    );
  }
}
