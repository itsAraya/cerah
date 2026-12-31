import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/models/account_model.dart';
import '../../../../core/models/category_model.dart';
import '../../../../core/models/pocket_item_model.dart';
import '../../../../core/models/pocket_model.dart';
import '../../../../core/models/receivable_participant_model.dart';
import '../../../../core/models/transaction_model.dart';
import '../../../../core/preferences/app_preferences_provider.dart';
import '../../../../core/providers/finance_providers.dart';
import '../../../../core/services/device_location_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/transaction_time_formatter.dart';
import '../../../../core/widgets/cerah_snackbar.dart';
import '../../../pockets/domain/split_bill_calculator.dart';
import '../../../pockets/presentation/split_bill_screen.dart';
import '../../../pockets/presentation/widgets/close_pocket_dialog.dart';

Future<void> showQuickAddTransactionSheet(
  BuildContext context, {
  int? initialAmount,
  String? initialMerchantOrNote,
  String? initialNote,
  String? initialLocation,
  String? initialAccountId,
  String? initialPocketId,
  String? initialType,
  int? initialTimestamp,
  TransactionModel? editingTransaction,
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
    builder: (context) => QuickAddTransactionSheet(
      initialAmount: initialAmount,
      initialMerchantOrNote: initialMerchantOrNote,
      initialNote: initialNote,
      initialLocation: initialLocation,
      initialAccountId: initialAccountId,
      initialPocketId: initialPocketId,
      initialType: initialType,
      initialTimestamp: initialTimestamp,
      editingTransaction: editingTransaction,
    ),
  );
}

class QuickAddTransactionSheet extends ConsumerStatefulWidget {
  final int? initialAmount;
  final String? initialMerchantOrNote;
  final String? initialNote;
  final String? initialLocation;
  final String? initialAccountId;
  final String? initialPocketId;
  final String? initialType;
  final int? initialTimestamp;
  final TransactionModel? editingTransaction;

  const QuickAddTransactionSheet({
    super.key,
    this.initialAmount,
    this.initialMerchantOrNote,
    this.initialNote,
    this.initialLocation,
    this.initialAccountId,
    this.initialPocketId,
    this.initialType,
    this.initialTimestamp,
    this.editingTransaction,
  });

  @override
  ConsumerState<QuickAddTransactionSheet> createState() =>
      _QuickAddTransactionSheetState();
}

class _QuickAddTransactionSheetState
    extends ConsumerState<QuickAddTransactionSheet> {
  static const _uuid = Uuid();

  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _splitTitleController = TextEditingController();
  final TextEditingController _splitDiscountController =
      TextEditingController();
  final TextEditingController _splitAddFriendController =
      TextEditingController();
  final FocusNode _amountFocusNode = FocusNode();

  String _selectedType = 'EXPENSE'; // 'EXPENSE' | 'INCOME' | 'TRANSFER'
  bool _isPrimaryIncome = true;

  String? _selectedCategoryId;
  String? _selectedAccountId;
  String? _selectedDestinationAccountId;
  String? _selectedPocketId; // null = Main Pocket
  final Set<String> _selectedRestockItemIds = <String>{};
  final Set<String> _selectedSettleParticipantIds = <String>{};
  int? _customTimestamp; // null = pakai waktu aktual saat simpan (Create mode)

  // State Inline Split Bill (khusus EXPENSE create mode)
  bool _isSplitBillMode = false;
  bool _splitIncludeMe = true;
  bool _splitCustomMode = false;
  bool _splitDiscountIsPercent = true;
  SplitCustomDiscountMode _splitCustomDiscountMode =
      SplitCustomDiscountMode.equalPerPerson;
  late List<SplitParticipantInput> _splitParticipants;
  final Map<String, TextEditingController> _splitCustomControllers = {};

  // State Lokasi GPS
  bool _isFetchingLocation = false;

  String? _errorMessage;
  bool _isSubmitting = false;

  bool get _isEditing => widget.editingTransaction != null;

  /// Guardrail 1: True jika transaksi yang sedang diedit adalah TRANSFER lawas
  /// (`destinationAccountId == null`). Kunci akun tujuan tetap null agar tidak
  /// mengkredit akun tujuan dua kali secara diam-diam.
  bool get _isEditingLegacyNullTransfer =>
      _isEditing &&
      widget.editingTransaction!.type == 'TRANSFER' &&
      widget.editingTransaction!.destinationAccountId == null;

  bool get _hasPrefilledValidAmount =>
      _isEditing || (widget.initialAmount != null && widget.initialAmount! > 0);

  @override
  void initState() {
    super.initState();
    // Mulai hanya dengan "Aku" tanpa dummy "Teman 1" agar user bebas tambah/rename/hapus
    _splitParticipants = [
      const SplitParticipantInput(id: 'sp_me', name: 'Aku', isMe: true),
    ];
    _amountController.addListener(_onLiveInputChanged);
    _splitDiscountController.addListener(_onLiveInputChanged);

    final editing = widget.editingTransaction;
    if (editing != null) {
      _selectedType = editing.type;
      _amountController.text =
          CurrencyFormatter.formatPlainNumber(editing.amount);
      final existingMerchant = editing.merchantOrNote?.trim();
      if (existingMerchant != null && existingMerchant.isNotEmpty) {
        _noteController.text = existingMerchant;
      }
      final existingDesc = editing.note?.trim();
      if (existingDesc != null && existingDesc.isNotEmpty) {
        _descriptionController.text = existingDesc;
      }
      final existingLoc = editing.location?.trim();
      if (existingLoc != null && existingLoc.isNotEmpty) {
        _locationController.text = existingLoc;
      }
      _selectedCategoryId = editing.categoryId;
      _selectedAccountId = editing.accountId;
      _selectedDestinationAccountId = editing.destinationAccountId;
      _selectedPocketId = editing.pocketId;
      // Guardrail 4: Lestarikan persis timestamp & isPrimaryIncome asli
      _isPrimaryIncome = editing.isPrimaryIncome;
      _customTimestamp = editing.timestamp;
      return;
    }

    final initType = widget.initialType;
    if (initType == 'EXPENSE' ||
        initType == 'INCOME' ||
        initType == 'TRANSFER') {
      _selectedType = initType!;
    }

    if (widget.initialAmount != null && widget.initialAmount! > 0) {
      _amountController.text =
          CurrencyFormatter.formatPlainNumber(widget.initialAmount!);
    }

    final initMerchant = widget.initialMerchantOrNote?.trim();
    if (initMerchant != null && initMerchant.isNotEmpty) {
      _noteController.text = initMerchant;
    }

    final initNote = widget.initialNote?.trim();
    if (initNote != null && initNote.isNotEmpty) {
      _descriptionController.text = initNote;
    }

    final initLoc = widget.initialLocation?.trim();
    if (initLoc != null && initLoc.isNotEmpty) {
      _locationController.text = initLoc;
    }

    final initAccount = widget.initialAccountId?.trim();
    if (initAccount != null && initAccount.isNotEmpty) {
      _selectedAccountId = initAccount;
    }

    final initPocket = widget.initialPocketId?.trim();
    if (initPocket != null && initPocket.isNotEmpty) {
      _selectedPocketId = initPocket;
    }

    if (widget.initialTimestamp != null && widget.initialTimestamp! > 0) {
      final nowMs = ref.read(transactionClockProvider)();
      _customTimestamp = widget.initialTimestamp! > nowMs
          ? nowMs
          : widget.initialTimestamp;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!_hasPrefilledValidAmount) {
        _amountFocusNode.requestFocus();
      }
      if (_locationController.text.trim().isEmpty) {
        unawaited(_trySilentAutoFillLocation());
      }
    });
  }

  void _onLiveInputChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _trySilentAutoFillLocation() async {
    if (!mounted || _isEditing) return;
    final locService = ref.read(deviceLocationServiceProvider);
    if (!locService.isAndroidSupported) return;
    final hasPerm = await locService.hasLocationPermission();
    if (!hasPerm || !mounted || _locationController.text.trim().isNotEmpty) {
      return;
    }
    final res =
        await locService.fetchCurrentLocationName(requestPermission: false);
    if (!mounted || _locationController.text.trim().isNotEmpty) return;
    if (res.hasLocation) {
      setState(() {
        _locationController.text = res.locationName!;
      });
    }
  }

  Future<void> _handleDetectGpsLocation() async {
    if (_isFetchingLocation) return;
    final strings = AppStrings.of(context);
    final locService = ref.read(deviceLocationServiceProvider);

    setState(() => _isFetchingLocation = true);
    try {
      final res =
          await locService.fetchCurrentLocationName(requestPermission: true);
      if (!mounted) return;
      if (res.hasLocation) {
        setState(() {
          _locationController.text = res.locationName!;
        });
      } else if (res.status == DeviceLocationStatus.unsupportedPlatform) {
        showCerahSnackBar(
          context,
          message: strings.locationGpsDesktopSnackbar,
          tone: CerahSnackBarTone.info,
          icon: Icons.location_on_outlined,
        );
      } else if (res.status == DeviceLocationStatus.permissionDenied) {
        showCerahSnackBar(
          context,
          message: strings.locationGpsPermissionDeniedSnackbar,
          tone: CerahSnackBarTone.error,
        );
      } else {
        showCerahSnackBar(
          context,
          message: strings.locationGpsUnavailableSnackbar,
          tone: CerahSnackBarTone.info,
          icon: Icons.location_off_outlined,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isFetchingLocation = false);
      }
    }
  }

  TextEditingController _controllerForSplitParticipant(String id) {
    return _splitCustomControllers.putIfAbsent(id, () {
      final c = TextEditingController();
      c.addListener(_onLiveInputChanged);
      return c;
    });
  }

  List<SplitParticipantInput> get _activeSplitParticipants {
    if (_splitIncludeMe) {
      return _splitParticipants;
    }
    return _splitParticipants.where((p) => !p.isMe).toList();
  }

  void _addInlineSplitFriend() {
    final name = _splitAddFriendController.text.trim();
    final friendsCount = _splitParticipants.where((p) => !p.isMe).length;
    final strings = AppStrings.of(context);
    final resolvedName =
        name.isNotEmpty ? name : strings.splitFriendDefaultName(friendsCount + 1);
    setState(() {
      _splitParticipants = [
        ..._splitParticipants,
        SplitParticipantInput(
          id: 'sp_${_uuid.v4()}',
          name: resolvedName,
        ),
      ];
      _splitAddFriendController.clear();
      _errorMessage = null;
    });
  }

  void _removeInlineSplitFriend(String id) {
    setState(() {
      _splitParticipants =
          _splitParticipants.where((p) => p.id != id).toList();
      final ctrl = _splitCustomControllers.remove(id);
      ctrl?.removeListener(_onLiveInputChanged);
      ctrl?.dispose();
      _errorMessage = null;
    });
  }

  Future<void> _renameInlineSplitParticipant(
    SplitParticipantInput participant,
  ) async {
    final strings = AppStrings.of(context);
    final palette = AppPalette.of(context);
    var draftName = participant.name;

    final updatedName = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: palette.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            strings.renameParticipantDialogTitle,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: palette.textPrimary,
            ),
          ),
          content: TextFormField(
            key: const Key('input_rename_split_participant'),
            initialValue: participant.name,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            style: TextStyle(color: palette.textPrimary),
            onChanged: (v) => draftName = v,
            onFieldSubmitted: (_) {
              final trimmed = draftName.trim();
              if (trimmed.isNotEmpty) {
                Navigator.of(dialogContext).pop(trimmed);
              }
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(strings.cancelButton),
            ),
            FilledButton(
              key: const Key('btn_confirm_rename_split_participant'),
              onPressed: () {
                final trimmed = draftName.trim();
                if (trimmed.isNotEmpty) {
                  Navigator.of(dialogContext).pop(trimmed);
                }
              },
              child: Text(strings.savePocketButton),
            ),
          ],
        );
      },
    );

    if (updatedName == null || !mounted) return;
    setState(() {
      _splitParticipants = _splitParticipants
          .map((p) => p.id == participant.id ? p.copyWith(name: updatedName) : p)
          .toList();
    });
  }

  int _parseSplitDiscountRaw() {
    if (_splitDiscountIsPercent) {
      final digits =
          _splitDiscountController.text.replaceAll(RegExp(r'[^0-9]'), '');
      return (int.tryParse(digits) ?? 0).clamp(0, 100);
    }
    return CurrencyFormatter.parseRupiah(_splitDiscountController.text);
  }

  @override
  void dispose() {
    _amountController.removeListener(_onLiveInputChanged);
    _splitDiscountController.removeListener(_onLiveInputChanged);
    _amountFocusNode.dispose();
    _amountController.dispose();
    _noteController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    _splitTitleController.dispose();
    _splitDiscountController.dispose();
    _splitAddFriendController.dispose();
    for (final ctrl in _splitCustomControllers.values) {
      ctrl.removeListener(_onLiveInputChanged);
      ctrl.dispose();
    }
    _splitCustomControllers.clear();
    super.dispose();
  }

  AccountModel? _findDefaultLiquidAccount(List<AccountModel> accounts) {
    final liquid = accounts.where((a) => a.type == 'LIQUID').toList();
    if (liquid.isEmpty) return null;
    for (final a in liquid) {
      if (a.isDefaultPayment) return a;
    }
    return liquid.first;
  }

  AccountModel? _findDefaultAccount(List<AccountModel> accounts) {
    if (accounts.isEmpty) return null;
    for (final a in accounts) {
      if (a.isDefaultPayment) return a;
    }
    return accounts.first;
  }

  PocketModel? _findActivePayLaterPocket(List<PocketModel> pockets) {
    for (final p in pockets) {
      if (p.isActive && p.behaviorType == 'INSTALLMENT_RESERVE') {
        return p;
      }
    }
    return null;
  }

  List<PocketModel> _selectablePockets(List<PocketModel> allPockets) {
    final active = allPockets.where((p) => p.isActive).toList();
    final editingPocketId = widget.editingTransaction?.pocketId;
    if (editingPocketId != null && !active.any((p) => p.id == editingPocketId)) {
      for (final p in allPockets) {
        if (p.id == editingPocketId) {
          return [...active, p];
        }
      }
    }
    return active;
  }

  void _syncSelections({
    required List<AccountModel> accounts,
    required List<CategoryModel> categories,
    required List<PocketModel> pockets,
  }) {
    if (accounts.isEmpty) return;

    final liquidAccounts = accounts.where((a) => a.type == 'LIQUID').toList();
    final selectablePockets = _selectablePockets(pockets);

    if (_selectedType == 'INCOME') {
      final validSource = liquidAccounts.any((a) => a.id == _selectedAccountId);
      if (!validSource) {
        _selectedAccountId = _findDefaultLiquidAccount(accounts)?.id;
      }
      _selectedDestinationAccountId = null;

      final isValidReceivable = _selectedPocketId != null &&
          selectablePockets.any(
            (p) =>
                p.id == _selectedPocketId &&
                p.behaviorType == PocketModel.behaviorDebtReceivable,
          );
      if (!isValidReceivable) {
        _selectedPocketId = null;
      } else {
        _isPrimaryIncome = false;
      }
    } else if (_selectedType == 'TRANSFER') {
      final validSource = liquidAccounts.any((a) => a.id == _selectedAccountId);
      if (!validSource) {
        // Izinkan akun LIABILITY jika merupakan transaksi penyesuaian lawas (destination == null)
        final allowExistingSource = _isEditingLegacyNullTransfer &&
            accounts.any((a) => a.id == _selectedAccountId);
        if (!allowExistingSource) {
          _selectedAccountId = _findDefaultLiquidAccount(accounts)?.id;
        }
      }

      if (_isEditingLegacyNullTransfer) {
        // Guardrail 1: Jangan paksa memilih akun tujuan baru pada edit TRANSFER lawas
        _selectedDestinationAccountId = null;
      } else {
        final destinationCandidates =
            accounts.where((a) => a.id != _selectedAccountId).toList();
        final validDest = destinationCandidates
            .any((a) => a.id == _selectedDestinationAccountId);
        if (!validDest && destinationCandidates.isNotEmpty) {
          final liabilityDest = destinationCandidates
              .where((a) => a.type == 'LIABILITY')
              .toList();
          _selectedDestinationAccountId = liabilityDest.isNotEmpty
              ? liabilityDest.first.id
              : destinationCandidates.first.id;

          final chosenDest = accounts.firstWhere(
            (a) => a.id == _selectedDestinationAccountId,
          );
          if (chosenDest.type == 'LIABILITY') {
            _selectedPocketId =
                _findActivePayLaterPocket(selectablePockets)?.id;
          } else {
            _selectedPocketId = null;
          }
        }
      }
    } else {
      final validSource = accounts.any((a) => a.id == _selectedAccountId);
      if (!validSource) {
        _selectedAccountId = _findDefaultAccount(accounts)?.id;
      }
      _selectedDestinationAccountId = null;

      final chosenSource = accounts.where((a) => a.id == _selectedAccountId);
      if (chosenSource.isNotEmpty && chosenSource.first.type == 'LIABILITY') {
        _selectedPocketId = null;
      }
    }

    if (_selectedPocketId != null &&
        !selectablePockets.any((p) => p.id == _selectedPocketId)) {
      _selectedPocketId = null;
    }

    if (_selectedType != 'TRANSFER') {
      final matchingCats =
          categories.where((c) => c.type == _selectedType).toList();
      if (matchingCats.isNotEmpty &&
          !matchingCats.any((c) => c.id == _selectedCategoryId)) {
        _selectedCategoryId = matchingCats.first.id;
      }
    }
  }

  void _onTypeChanged(
    String newType, {
    required List<AccountModel> accounts,
    required List<CategoryModel> categories,
    required List<PocketModel> pockets,
  }) {
    if (_selectedType == newType) return;
    setState(() {
      _selectedType = newType;
      _errorMessage = null;
      _selectedPocketId = null;
      _selectedRestockItemIds.clear();
      _selectedSettleParticipantIds.clear();
      if (newType != 'EXPENSE') {
        _isSplitBillMode = false;
      }

      if (newType == 'INCOME') {
        final liquidAccounts =
            accounts.where((a) => a.type == 'LIQUID').toList();
        if (!liquidAccounts.any((a) => a.id == _selectedAccountId)) {
          _selectedAccountId = _findDefaultLiquidAccount(accounts)?.id;
        }
        final incomeCats = categories.where((c) => c.type == 'INCOME').toList();
        if (incomeCats.isNotEmpty) {
          _selectedCategoryId = incomeCats.first.id;
        }
        // Guardrail 4: Pada mode Edit, jangan menimpa ke default true milik mode Create
        _isPrimaryIncome =
            _isEditing ? widget.editingTransaction!.isPrimaryIncome : true;
      } else if (newType == 'EXPENSE') {
        if (!accounts.any((a) => a.id == _selectedAccountId)) {
          _selectedAccountId = _findDefaultAccount(accounts)?.id;
        }
        final expenseCats =
            categories.where((c) => c.type == 'EXPENSE').toList();
        if (expenseCats.isNotEmpty) {
          _selectedCategoryId = expenseCats.first.id;
        }
      } else if (newType == 'TRANSFER') {
        final liquidAccounts =
            accounts.where((a) => a.type == 'LIQUID').toList();
        if (!liquidAccounts.any((a) => a.id == _selectedAccountId)) {
          _selectedAccountId = _findDefaultLiquidAccount(accounts)?.id;
        }
        if (_isEditingLegacyNullTransfer) {
          _selectedDestinationAccountId = null;
          _selectedPocketId = widget.editingTransaction?.pocketId;
        } else {
          final destCandidates =
              accounts.where((a) => a.id != _selectedAccountId).toList();
          if (destCandidates.isNotEmpty) {
            final liabilityDest =
                destCandidates.where((a) => a.type == 'LIABILITY').toList();
            final chosenDest = liabilityDest.isNotEmpty
                ? liabilityDest.first
                : destCandidates.first;
            _selectedDestinationAccountId = chosenDest.id;
            if (chosenDest.type == 'LIABILITY') {
              _selectedPocketId = _findActivePayLaterPocket(pockets)?.id;
            } else {
              _selectedPocketId = null;
            }
          }
        }
      }
    });
  }

  String _resolveTransferCategoryId(
    List<CategoryModel> categories,
    AccountModel? destAccount,
  ) {
    if (destAccount?.type == 'LIABILITY') {
      final cicilan = categories.where((c) => c.id == 'cat_cicilan').toList();
      if (cicilan.isNotEmpty) return cicilan.first.id;
    }
    return categories.isNotEmpty ? categories.first.id : 'cat_cicilan';
  }

  String _merchantHint(AppStrings strings) {
    switch (_selectedType) {
      case 'INCOME':
        return strings.merchantHintIncome;
      case 'TRANSFER':
        return strings.merchantHintTransfer;
      default:
        return strings.merchantHintExpense;
    }
  }

  String _buildPocketChipLabel(PocketModel pocket, AppStrings strings) {
    final archivedTag =
        !pocket.isActive ? ' (${strings.archivedPocketSuffix})' : '';
    if (_selectedType == 'EXPENSE') {
      if (pocket.behaviorType == PocketModel.behaviorDebtReceivable) {
        return '${strings.pocketChipAdvance(pocket.name, CurrencyFormatter.formatRupiah(pocket.allocatedAmount))}$archivedTag';
      }
      if (pocket.behaviorType == PocketModel.behaviorDebtPayable) {
        return '${strings.pocketChipPayDebt(pocket.name, CurrencyFormatter.formatRupiah(pocket.targetAmount))}$archivedTag';
      }
    }
    return '${pocket.name} (${CurrencyFormatter.formatRupiah(pocket.allocatedAmount)})$archivedTag';
  }

  static const List<(String, IconData)> _customCategoryIconOptions = [
    ('sports_tennis', Icons.sports_tennis_rounded),
    ('movie', Icons.movie_rounded),
    ('shopping_bag', Icons.shopping_bag_rounded),
    ('receipt_long', Icons.receipt_long_rounded),
    ('medical_services', Icons.medical_services_rounded),
    ('school', Icons.school_rounded),
    ('restaurant', Icons.restaurant_rounded),
    ('commute', Icons.commute_rounded),
    ('group', Icons.group_rounded),
    ('card_giftcard', Icons.card_giftcard_rounded),
    ('handshake', Icons.handshake_rounded),
    ('payments', Icons.payments_rounded),
    ('more_horiz', Icons.more_horiz_rounded),
  ];

  Future<void> _showAddCustomCategoryDialog() async {
    final strings = AppStrings.of(context);
    final palette = AppPalette.of(context);
    final activeType = _selectedType == 'INCOME' ? 'INCOME' : 'EXPENSE';
    var draftIcon =
        activeType == 'INCOME' ? 'card_giftcard' : 'sports_tennis';
    var draftName = '';
    String? dialogError;

    final createdCategory = await showDialog<CategoryModel>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            final onPrimary =
                palette.isDark ? const Color(0xFF081E2E) : Colors.white;
            return AlertDialog(
              backgroundColor: palette.surfaceCard,
              title: Text(
                strings.addCategoryDialogTitle,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: palette.textPrimary,
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      key: const Key('input_custom_category_name'),
                      autofocus: true,
                      textCapitalization: TextCapitalization.words,
                      style: TextStyle(color: palette.textPrimary),
                      decoration: InputDecoration(
                        labelText: strings.categoryNameLabel,
                        hintText: strings.categoryNameHint,
                        errorText: dialogError,
                      ),
                      onChanged: (val) {
                        draftName = val;
                        if (dialogError != null) {
                          setDialogState(() => dialogError = null);
                        }
                      },
                    ),
                    const SizedBox(height: 14),
                    Text(
                      strings.chooseIconLabel,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: palette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _customCategoryIconOptions.map((opt) {
                        final (iconKey, iconData) = opt;
                        final isSelected = draftIcon == iconKey;
                        return ChoiceChip(
                          key: Key('custom_cat_icon_$iconKey'),
                          side: BorderSide.none,
                          showCheckmark: false,
                          selected: isSelected,
                          selectedColor: palette.primaryAction,
                          backgroundColor: palette.softContainer,
                          label: Icon(
                            iconData,
                            size: 18,
                            color: isSelected
                                ? onPrimary
                                : palette.softContainerText,
                          ),
                          onSelected: (_) =>
                              setDialogState(() => draftIcon = iconKey),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(strings.cancelButton),
                ),
                FilledButton(
                  key: const Key('btn_save_custom_category'),
                  onPressed: () {
                    final trimmed = draftName.trim();
                    if (trimmed.isEmpty) {
                      setDialogState(
                        () => dialogError = strings.categoryNameRequiredError,
                      );
                      return;
                    }
                    final model = CategoryModel(
                      id: 'cat_custom_${_uuid.v4()}',
                      name: trimmed,
                      type: activeType,
                      icon: draftIcon,
                    );
                    Navigator.of(dialogContext).pop(model);
                  },
                  child: Text(strings.saveCategoryButton),
                ),
              ],
            );
          },
        );
      },
    );

    if (createdCategory == null || !mounted) return;
    await ref.read(financeRepositoryProvider).createCategory(createdCategory);
    if (!mounted) return;
    setState(() {
      _selectedCategoryId = createdCategory.id;
    });
    showCerahSnackBar(
      context,
      message: strings.categoryCreatedSnackbar(createdCategory.name),
    );
  }

  Future<void> _pickTransactionDateTime() async {
    FocusScope.of(context).unfocus();
    final nowMs = ref.read(transactionClockProvider)();
    final now = DateTime.fromMillisecondsSinceEpoch(nowMs);
    final firstDate = DateTime(2020);
    final lastDate = DateTime(now.year, now.month, now.day);

    final current = DateTime.fromMillisecondsSinceEpoch(
      _customTimestamp ?? nowMs,
    );
    var initialDate = DateTime(current.year, current.month, current.day);
    if (initialDate.isAfter(lastDate)) {
      initialDate = lastDate;
    } else if (initialDate.isBefore(firstDate)) {
      initialDate = firstDate;
    }

    final pickedDate = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (pickedDate == null || !mounted) return;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current.hour, minute: current.minute),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        );
      },
    );
    if (pickedTime == null || !mounted) return;

    final combined = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime.hour,
      pickedTime.minute,
    );

    // Anti-Future Guard: clamp ke waktu sekarang jika melebihi now agar tetap
    // terbaca oleh AnalyticsEngine & CsvExportService (tx.timestamp <= now).
    final latestNowMs = ref.read(transactionClockProvider)();
    final clampedMs = combined.millisecondsSinceEpoch > latestNowMs
        ? latestNowMs
        : combined.millisecondsSinceEpoch;

    setState(() => _customTimestamp = clampedMs);
  }

  Future<void> _handleSubmit({
    required List<AccountModel> accounts,
    required List<CategoryModel> categories,
    required List<PocketModel> pockets,
  }) async {
    final strings = AppStrings.of(context);
    final amount = CurrencyFormatter.parseRupiah(_amountController.text);
    if (amount <= 0) {
      setState(() => _errorMessage = strings.amountRequiredError);
      return;
    }

    if (_selectedAccountId == null) {
      setState(() => _errorMessage = strings.selectAccountError);
      return;
    }

    AccountModel? sourceAccount;
    for (final a in accounts) {
      if (a.id == _selectedAccountId) {
        sourceAccount = a;
        break;
      }
    }
    if (sourceAccount == null) {
      setState(() => _errorMessage = strings.accountNotFoundError);
      return;
    }

    AccountModel? destAccount;
    if (_selectedType == 'TRANSFER' && !_isEditingLegacyNullTransfer) {
      if (_selectedDestinationAccountId == null ||
          _selectedDestinationAccountId == _selectedAccountId) {
        setState(
          () => _errorMessage = strings.sameTransferAccountError,
        );
        return;
      }
      for (final a in accounts) {
        if (a.id == _selectedDestinationAccountId) {
          destAccount = a;
          break;
        }
      }
      if (destAccount == null) {
        setState(() => _errorMessage = strings.destAccountNotFoundError);
        return;
      }
    }

    final categoryId = _selectedType == 'TRANSFER'
        ? (_isEditing && widget.editingTransaction!.type == 'TRANSFER'
            ? widget.editingTransaction!.categoryId
            : _resolveTransferCategoryId(categories, destAccount))
        : (_selectedCategoryId ??
            (categories.isNotEmpty ? categories.first.id : 'cat_makan'));

    String? effectivePocketId;
    var effectiveIsPrimaryIncome = false;
    final selectablePockets = _selectablePockets(pockets);

    if (_selectedType == 'INCOME' && sourceAccount.type == 'LIQUID') {
      final isReceivablePocket = _selectedPocketId != null &&
          selectablePockets.any(
            (p) =>
                p.id == _selectedPocketId &&
                p.behaviorType == PocketModel.behaviorDebtReceivable,
          );
      if (isReceivablePocket) {
        effectivePocketId = _selectedPocketId;
        effectiveIsPrimaryIncome = false;
      } else {
        effectivePocketId = null;
        effectiveIsPrimaryIncome = _isPrimaryIncome;
      }
    } else if (_selectedType == 'EXPENSE' && sourceAccount.type == 'LIQUID') {
      effectivePocketId = _selectedPocketId;
    } else if (_selectedType == 'TRANSFER' &&
        (destAccount?.type == 'LIABILITY' || _isEditingLegacyNullTransfer)) {
      effectivePocketId = _selectedPocketId;
    } else {
      effectivePocketId = null;
    }

    final rawMerchant = _noteController.text.trim();
    final merchantOrNote = rawMerchant.isNotEmpty ? rawMerchant : null;
    final rawDesc = _descriptionController.text.trim();
    final noteText = rawDesc.isNotEmpty ? rawDesc : null;
    final rawLoc = _locationController.text.trim();
    final locationText = rawLoc.isNotEmpty ? rawLoc : null;

    final txTimestamp = _customTimestamp ?? ref.read(transactionClockProvider)();

    // Mode Split Bill inline (EXPENSE create mode): simpan atomik via saveSplitBillReceivable
    if (!_isEditing && _selectedType == 'EXPENSE' && _isSplitBillMode) {
      final activeParticipants = _activeSplitParticipants;
      final friends = activeParticipants.where((p) => !p.isMe).toList();
      if (friends.isEmpty) {
        setState(() => _errorMessage = strings.inlineSplitNeedFriendsError);
        return;
      }

      final liquidAccount = sourceAccount.type == 'LIQUID'
          ? sourceAccount
          : _findDefaultLiquidAccount(accounts);
      if (liquidAccount == null) {
        setState(() => _errorMessage = strings.selectAccountError);
        return;
      }

      final calculator = ref.read(splitBillCalculatorProvider);
      final rawDiscount = _parseSplitDiscountRaw();
      if (!_splitDiscountIsPercent && rawDiscount > amount) {
        setState(
          () => _errorMessage = strings.splitFinalTotalExceedsSubtotalError(
            CurrencyFormatter.formatRupiah(amount),
          ),
        );
        return;
      }
      final discountAmount = _splitDiscountIsPercent
          ? calculator.calculateDiscountAmount(
              baseAmount: amount,
              rawValue: rawDiscount,
              isPercentage: true,
            )
          : calculator.calculateDiscountFromFinalTotal(
              baseAmount: amount,
              finalTotalAfterDiscount: rawDiscount,
            );
      final netTotalAmount = max(0, amount - discountAmount);
      if (netTotalAmount <= 0) {
        setState(() => _errorMessage = strings.amountRequiredError);
        return;
      }

      final List<ReceivableParticipantModel> participantModels;
      if (_splitCustomMode) {
        var customSum = 0;
        final rawSharesById = <String, int>{};
        for (final p in activeParticipants) {
          final share = CurrencyFormatter.parseRupiah(
            _controllerForSplitParticipant(p.id).text,
          );
          rawSharesById[p.id] = share;
          customSum += share;
        }
        if (customSum != amount) {
          setState(
            () => _errorMessage = discountAmount > 0
                ? strings.splitCustomSubtotalMismatchWithDiscountError(
                    CurrencyFormatter.formatRupiah(amount),
                  )
                : strings.inlineSplitCustomTotalMismatchError,
          );
          return;
        }
        final customResult = calculator.calculateCustomSplitWithDiscount(
          participants: activeParticipants,
          rawSharesByParticipantId: rawSharesById,
          discountAmount: discountAmount,
          baseSubtotal: amount,
          discountMode: _splitCustomDiscountMode,
        );
        participantModels = [
          for (var i = 0; i < customResult.shares.length; i++)
            ReceivableParticipantModel(
              id: 'rp_${_uuid.v4()}',
              pocketId: '',
              name: customResult.shares[i].name,
              shareAmount: customResult.shares[i].finalAmount,
              paidAmount: 0,
              isMe: customResult.shares[i].isMe,
              createdAt: txTimestamp + i,
            ),
        ];
      } else {
        final splitResult = calculator.calculateEqualSplit(
          totalAmount: netTotalAmount,
          participants: activeParticipants,
        );
        participantModels = [
          for (var i = 0; i < splitResult.shares.length; i++)
            ReceivableParticipantModel(
              id: 'rp_${_uuid.v4()}',
              pocketId: '',
              name: splitResult.shares[i].name,
              shareAmount: splitResult.shares[i].finalAmount,
              paidAmount: 0,
              isMe: splitResult.shares[i].isMe,
              createdAt: txTimestamp + i,
            ),
        ];
      }

      final customSplitTitle = _splitTitleController.text.trim();
      final splitTitle = customSplitTitle.isNotEmpty
          ? customSplitTitle
          : (merchantOrNote ?? strings.splitBillChipLabel);
      final totalReceivable = participantModels
          .where((p) => !p.isMe)
          .fold<int>(0, (sum, p) => sum + p.remainingAmount);

      setState(() {
        _errorMessage = null;
        _isSubmitting = true;
      });

      try {
        await ref.read(financeRepositoryProvider).saveSplitBillReceivable(
              title: splitTitle,
              icon: 'handshake',
              participants: participantModels,
              recordExpenseNow: true,
              paymentAccountId: liquidAccount.id,
              expenseCategoryId: categoryId,
              totalBillAmount: netTotalAmount,
              timestamp: txTimestamp,
              note: noteText,
              location: locationText,
            );
        if (!mounted) return;
        final messenger = ScaffoldMessenger.maybeOf(context);
        Navigator.of(context).pop();
        showCerahSnackBar(
          context,
          messenger: messenger,
          message: strings.splitBillRecordSavedSnackbar(
            splitTitle,
            CurrencyFormatter.formatRupiah(totalReceivable),
          ),
        );
        return;
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _errorMessage = strings.transactionSaveFailed(e);
          _isSubmitting = false;
        });
        return;
      }
    }

    final resolvedDestId =
        (_selectedType == 'TRANSFER' && !_isEditingLegacyNullTransfer)
            ? destAccount?.id
            : null;

    // Validasi nominal minimum terhadap tagihan PayLater & rincian barang terpilih
    if (!_isEditing) {
      if (_selectedType == 'TRANSFER' &&
          destAccount != null &&
          destAccount.type == 'LIABILITY' &&
          destAccount.balance > 0 &&
          amount < destAccount.balance) {
        setState(
          () => _errorMessage = strings.recordAmountLessThanPayLaterError(
            destAccount!.name,
            CurrencyFormatter.formatRupiah(amount),
            CurrencyFormatter.formatRupiah(destAccount.balance),
          ),
        );
        return;
      }

      if (effectivePocketId != null) {
        final selectedPocket =
            pockets.where((p) => p.id == effectivePocketId).firstOrNull;
        if (selectedPocket != null &&
            selectedPocket.behaviorType ==
                PocketModel.behaviorInstallmentReserve &&
            selectedPocket.allocatedAmount > 0 &&
            amount < selectedPocket.allocatedAmount) {
          setState(
            () => _errorMessage = strings.recordAmountLessThanPayLaterError(
              selectedPocket.name,
              CurrencyFormatter.formatRupiah(amount),
              CurrencyFormatter.formatRupiah(selectedPocket.allocatedAmount),
            ),
          );
          return;
        }
      }

      if (_selectedType == 'INCOME' &&
          effectivePocketId != null &&
          _selectedSettleParticipantIds.isNotEmpty) {
        final participants = await ref
            .read(financeRepositoryProvider)
            .getReceivableParticipants(effectivePocketId);
        if (!mounted) return;
        final selectedUnpaid = participants
            .where(
              (p) =>
                  !p.isMe &&
                  !p.isSettled &&
                  _selectedSettleParticipantIds.contains(p.id),
            )
            .toList();
        final requiredParticipantsTotal = selectedUnpaid.fold<int>(
          0,
          (sum, p) => sum + p.remainingAmount,
        );
        if (requiredParticipantsTotal > 0 &&
            amount < requiredParticipantsTotal) {
          setState(() {
            _errorMessage =
                strings.recordAmountLessThanSelectedParticipantsError(
              CurrencyFormatter.formatRupiah(amount),
              CurrencyFormatter.formatRupiah(requiredParticipantsTotal),
            );
          });
          return;
        }
      }

      if (_selectedType == 'EXPENSE' &&
          effectivePocketId != null &&
          _selectedRestockItemIds.isNotEmpty) {
        final pocketItems = await ref
            .read(financeRepositoryProvider)
            .getPocketItems(effectivePocketId);
        if (!mounted) return;
        final selectedItems = pocketItems
            .where((item) => _selectedRestockItemIds.contains(item.id))
            .toList();
        final requiredItemsTotal =
            selectedItems.fold<int>(0, (sum, item) => sum + item.amount);
        if (requiredItemsTotal > 0 && amount < requiredItemsTotal) {
          setState(() {
            _errorMessage = selectedItems.length == 1
                ? strings.recordAmountLessThanItemError(
                    selectedItems.first.name,
                    CurrencyFormatter.formatRupiah(amount),
                    CurrencyFormatter.formatRupiah(selectedItems.first.amount),
                  )
                : strings.recordAmountLessThanSelectedItemsError(
                    CurrencyFormatter.formatRupiah(amount),
                    CurrencyFormatter.formatRupiah(requiredItemsTotal),
                  );
          });
          return;
        }
      }
    }

    final tx = TransactionModel(
      id: _isEditing ? widget.editingTransaction!.id : 'tx_${_uuid.v4()}',
      type: _selectedType,
      amount: amount,
      accountId: sourceAccount.id,
      destinationAccountId: resolvedDestId,
      pocketId: effectivePocketId,
      categoryId: categoryId,
      merchantOrNote: merchantOrNote,
      note: noteText,
      location: locationText,
      isPrimaryIncome: effectiveIsPrimaryIncome,
      timestamp: txTimestamp,
    );

    setState(() {
      _errorMessage = null;
      _isSubmitting = true;
    });

    try {
      final repo = ref.read(financeRepositoryProvider);
      PocketModel? pocketBeforeTx;
      if (!_isEditing && effectivePocketId != null) {
        for (final p in pockets) {
          if (p.id == effectivePocketId) {
            pocketBeforeTx = p;
            break;
          }
        }
      }

      if (_isEditing) {
        await repo.updateTransaction(
          tx,
          destinationAccountId: resolvedDestId,
        );
      } else {
        await repo.recordTransaction(
          tx,
          destinationAccountId: resolvedDestId,
          restockPocketItemIds: _selectedType == 'EXPENSE'
              ? _selectedRestockItemIds.toList()
              : const [],
          settleReceivableParticipantIds: _selectedType == 'INCOME'
              ? _selectedSettleParticipantIds.toList()
              : const [],
        );
      }

      if (!mounted) return;

      // Auto-prompt ramah opsional bila pembayaran melunasi hutang DEBT_PAYABLE
      // (targetAmount == 0 && allocatedAmount == 0) atau piutang DEBT_RECEIVABLE
      // (allocatedAmount == 0) dari saldo sebelumnya > 0.
      var closedSettledPocketName = '';
      if (!_isEditing && pocketBeforeTx != null && pocketBeforeTx.isActive) {
        final latestPockets = await repo.getPockets();
        final updatedPocket = latestPockets
            .where((p) => p.id == pocketBeforeTx!.id)
            .firstOrNull;
        if (updatedPocket != null && updatedPocket.isActive) {
          final debtJustSettled =
              updatedPocket.behaviorType == PocketModel.behaviorDebtPayable &&
              (pocketBeforeTx.targetAmount > 0 ||
                  pocketBeforeTx.allocatedAmount > 0) &&
              updatedPocket.targetAmount == 0 &&
              updatedPocket.allocatedAmount == 0;
          final receivableJustSettled =
              _selectedType == 'INCOME' &&
              updatedPocket.behaviorType ==
                  PocketModel.behaviorDebtReceivable &&
              pocketBeforeTx.allocatedAmount > 0 &&
              updatedPocket.allocatedAmount == 0;

          if ((debtJustSettled || receivableJustSettled) && mounted) {
            final shouldClose = await showAutoCloseSettledPocketDialog(
              context,
              pocket: updatedPocket,
              isReceivable: receivableJustSettled,
            );
            if (shouldClose && mounted) {
              await repo.closePocketReleaseFunds(updatedPocket.id);
              closedSettledPocketName = updatedPocket.name;
            }
          }
        }
      }

      if (!mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      Navigator.of(context).pop();
      showCerahSnackBar(
        context,
        messenger: messenger,
        message: closedSettledPocketName.isNotEmpty
            ? strings.pocketClosedReleaseSnackbar(closedSettledPocketName)
            : (_isEditing
                ? strings.transactionUpdatedSnackbar(
                    CurrencyFormatter.formatRupiah(amount),
                  )
                : strings.transactionSavedSnackbar(
                    CurrencyFormatter.formatRupiah(amount),
                  )),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = strings.transactionSaveFailed(e);
        _isSubmitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appPreferencesProvider);
    final strings = AppStrings.of(context);
    final palette = AppPalette.of(context);

    final accountsAsync = ref.watch(accountsStreamProvider);
    final categoriesAsync = ref.watch(categoriesStreamProvider);
    final pocketsAsync = ref.watch(pocketsStreamProvider);
    final recentLocations = ref.watch(recentLocationsProvider);

    final accounts = accountsAsync.value ?? const <AccountModel>[];
    final categories = categoriesAsync.value ?? const <CategoryModel>[];
    final pockets = pocketsAsync.value ?? const <PocketModel>[];
    final activePockets = _selectablePockets(pockets);

    _syncSelections(
      accounts: accounts,
      categories: categories,
      pockets: pockets,
    );

    final liquidAccounts = accounts.where((a) => a.type == 'LIQUID').toList();
    final visibleSourceAccounts = (_selectedType == 'EXPENSE' && !_isSplitBillMode)
        ? accounts
        : (_isEditingLegacyNullTransfer &&
                !liquidAccounts.any((a) => a.id == _selectedAccountId)
            ? accounts
            : liquidAccounts);

    AccountModel? selectedSourceAccount;
    for (final a in accounts) {
      if (a.id == _selectedAccountId) {
        selectedSourceAccount = a;
        break;
      }
    }

    AccountModel? selectedDestAccount;
    for (final a in accounts) {
      if (a.id == _selectedDestinationAccountId) {
        selectedDestAccount = a;
        break;
      }
    }

    final destinationAccounts =
        accounts.where((a) => a.id != _selectedAccountId).toList();

    final filteredCategories =
        categories.where((c) => c.type == _selectedType).toList();

    final isPayLaterExpense =
        _selectedType == 'EXPENSE' && selectedSourceAccount?.type == 'LIABILITY';
    final showPocketSelector =
        (_selectedType == 'EXPENSE' && selectedSourceAccount?.type == 'LIQUID') ||
            (_selectedType == 'TRANSFER' &&
                (selectedDestAccount?.type == 'LIABILITY' ||
                    (_isEditingLegacyNullTransfer &&
                        widget.editingTransaction?.pocketId != null)));
    final activeReceivablePockets = activePockets
        .where((p) => p.behaviorType == PocketModel.behaviorDebtReceivable)
        .toList();
    final showIncomeReceivableSelector =
        _selectedType == 'INCOME' &&
        selectedSourceAccount?.type == 'LIQUID' &&
        activeReceivablePockets.isNotEmpty;
    final isIncomeReceivableSelected =
        _selectedType == 'INCOME' &&
        _selectedPocketId != null &&
        activeReceivablePockets.any((p) => p.id == _selectedPocketId);

    // Guardrail 3: Cek apakah transaksi merujuk pocket DEBT_RECEIVABLE yang
    // memiliki baris di receivable_participants (Split Bill).
    final editingPocketId = widget.editingTransaction?.pocketId;
    PocketModel? editingPocket;
    if (_isEditing && editingPocketId != null) {
      for (final p in pockets) {
        if (p.id == editingPocketId) {
          editingPocket = p;
          break;
        }
      }
    }
    final hasSplitBillParticipants = _isEditing &&
        editingPocket != null &&
        editingPocket.behaviorType == PocketModel.behaviorDebtReceivable &&
        (ref
                .watch(receivableParticipantsByPocketProvider(editingPocket.id))
                .value ??
            const [])
            .isNotEmpty;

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
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    _isEditing
                        ? strings.editTransactionTitle
                        : strings.quickAddTitle,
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
            const SizedBox(height: 10),

            // Transaction Type Tabs (EXPENSE / INCOME / TRANSFER)
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: palette.backgroundCanvas,
                borderRadius: BorderRadius.circular(AppRadii.control),
                border: Border.all(color: palette.surfaceBorder),
              ),
              child: Row(
                children: [
                  _buildTypeTab(
                    key: const Key('tab_type_expense'),
                    label: strings.tabExpense,
                    type: 'EXPENSE',
                    palette: palette,
                    accounts: accounts,
                    categories: categories,
                    pockets: activePockets,
                  ),
                  _buildTypeTab(
                    key: const Key('tab_type_income'),
                    label: strings.tabIncome,
                    type: 'INCOME',
                    palette: palette,
                    accounts: accounts,
                    categories: categories,
                    pockets: activePockets,
                  ),
                  _buildTypeTab(
                    key: const Key('tab_type_transfer'),
                    label: strings.tabTransfer,
                    type: 'TRANSFER',
                    palette: palette,
                    accounts: accounts,
                    categories: categories,
                    pockets: activePockets,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // STEP 1: Nominal Rupiah Besar (auto-focus)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: palette.backgroundCanvas,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: palette.surfaceBorder),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    'Rp',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: palette.primaryAction,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      key: const Key('quick_add_amount_field'),
                      controller: _amountController,
                      focusNode: _amountFocusNode,
                      autofocus: !_hasPrefilledValidAmount,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.next,
                      inputFormatters: const [RupiahInputFormatter()],
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        color: palette.textPrimary,
                        letterSpacing: -0.5,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                      decoration: InputDecoration(
                        hintText: '0',
                        hintStyle: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          color: palette.textMuted,
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // STEP 2A: Merchant / Nama Transaksi
            TextField(
              key: const Key('quick_add_note_field'),
              controller: _noteController,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              style: TextStyle(color: palette.textPrimary),
              decoration: InputDecoration(
                labelText: strings.merchantFieldLabel,
                hintText: _merchantHint(strings),
                prefixIcon: Icon(
                  Icons.storefront_outlined,
                  color: palette.textSecondary,
                ),
              ),
            ),
            const SizedBox(height: 10),

            // STEP 2B: Catatan / Deskripsi terpisah (Opsional)
            TextField(
              key: const Key('quick_add_description_field'),
              controller: _descriptionController,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              style: TextStyle(color: palette.textPrimary),
              decoration: InputDecoration(
                labelText: strings.descriptionFieldLabel,
                hintText: strings.descriptionFieldHint,
                prefixIcon: Icon(
                  Icons.edit_note_rounded,
                  color: palette.textSecondary,
                ),
              ),
            ),
            const SizedBox(height: 10),

            // STEP 2C: Lokasi (Opsional + GPS Auto-Fill + Chip Lokasi Terakhir)
            TextField(
              key: const Key('quick_add_location_field'),
              controller: _locationController,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              style: TextStyle(color: palette.textPrimary),
              decoration: InputDecoration(
                labelText: strings.locationFieldLabel,
                hintText: strings.locationFieldHint,
                prefixIcon: Icon(
                  Icons.location_on_outlined,
                  color: palette.textSecondary,
                ),
                suffixIcon: IconButton(
                  key: const Key('btn_detect_gps_location'),
                  tooltip: strings.detectGpsLocationTooltip,
                  onPressed:
                      _isFetchingLocation ? null : _handleDetectGpsLocation,
                  icon: _isFetchingLocation
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: palette.primaryAction,
                          ),
                        )
                      : Icon(
                          Icons.my_location_rounded,
                          size: 19,
                          color: palette.primaryAction,
                        ),
                ),
              ),
            ),
            if (recentLocations.isNotEmpty) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var i = 0; i < recentLocations.take(6).length; i++)
                    ActionChip(
                      key: Key('chip_recent_location_$i'),
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      side: BorderSide.none,
                      backgroundColor: palette.backgroundCanvas,
                      avatar: Icon(
                        Icons.place_outlined,
                        size: 14,
                        color: palette.textSecondary,
                      ),
                      label: Text(
                        recentLocations[i],
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: palette.textSecondary,
                        ),
                      ),
                      onPressed: () => setState(() {
                        _locationController.text = recentLocations[i];
                      }),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 10),

            // Pemilih Tanggal & Jam Opsional (1 baris ringkas, tidak mengganggu alur 3 langkah)
            Builder(
              builder: (context) {
                final displayNowMs = ref.read(transactionClockProvider)();
                final isCustomTime = _customTimestamp != null;
                final formattedDateTime = isCustomTime
                    ? TransactionTimeFormatter.formatPickerDateTime(
                        timestampMs: _customTimestamp!,
                        isEn: strings.isEn,
                        nowTimestampMs: displayNowMs,
                      )
                    : '${strings.transactionTimeNowPrefix} • '
                        '${TransactionTimeFormatter.formatPickerDateTime(timestampMs: displayNowMs, isEn: strings.isEn)}';
                final fgColor = isCustomTime
                    ? palette.softContainerText
                    : palette.textSecondary;

                return Row(
                  children: [
                    Expanded(
                      child: Material(
                        color: isCustomTime
                            ? palette.softContainer
                            : palette.backgroundCanvas,
                        borderRadius: BorderRadius.circular(AppRadii.control),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          key: const Key('btn_pick_transaction_time'),
                          onTap: _pickTransactionDateTime,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.schedule_rounded,
                                  size: 16,
                                  color: fgColor,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    formattedDateTime,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: isCustomTime
                                          ? palette.softContainerText
                                          : palette.textPrimary,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Icon(
                                  Icons.edit_calendar_rounded,
                                  size: 15,
                                  color: fgColor,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (isCustomTime &&
                        (!_isEditing ||
                            _customTimestamp !=
                                widget.editingTransaction!.timestamp)) ...[
                      const SizedBox(width: 8),
                      Material(
                        color: palette.backgroundCanvas,
                        borderRadius: BorderRadius.circular(AppRadii.control),
                        clipBehavior: Clip.antiAlias,
                        child: IconButton(
                          key: const Key('btn_reset_transaction_time'),
                          tooltip: strings.transactionTimeResetTooltip,
                          visualDensity: VisualDensity.compact,
                          onPressed: () => setState(
                            () => _customTimestamp = _isEditing
                                ? widget.editingTransaction!.timestamp
                                : null,
                          ),
                          icon: Icon(
                            Icons.restart_alt_rounded,
                            size: 18,
                            color: palette.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),

            // Banner info transparan pada mode Edit: Pemasukan Utama / Split Bill
            if (_isEditing &&
                widget.editingTransaction!.isPrimaryIncome &&
                _selectedType == 'INCOME') ...[
              const SizedBox(height: 10),
              _QuickAddInfoBanner(
                key: const Key('banner_edit_primary_income_notice'),
                icon: Icons.info_outline_rounded,
                message: strings.primaryIncomeEditNotice,
                palette: palette,
              ),
            ],
            if (hasSplitBillParticipants) ...[
              const SizedBox(height: 10),
              _QuickAddInfoBanner(
                key: const Key('banner_edit_split_bill_notice'),
                icon: Icons.handshake_outlined,
                message: strings.splitBillReceivableNotice,
                palette: palette,
              ),
            ],

            // Toggle Pemasukan Utama / Reset Siklus (khusus INCOME)
            if (_selectedType == 'INCOME') ...[
              const SizedBox(height: 12),
              Material(
                color: palette.softContainer.withValues(alpha: 0.45),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.control),
                  side: BorderSide(color: palette.surfaceBorder),
                ),
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  child: SwitchListTile.adaptive(
                    key: const Key('switch_primary_income'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      strings.primaryIncomeSwitchTitle,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      isIncomeReceivableSelected
                          ? strings.primaryIncomeReceivableSub
                          : (_isPrimaryIncome
                              ? strings.primaryIncomeActiveSub
                              : strings.primaryIncomeInactiveSub),
                      style: TextStyle(
                        fontSize: 11,
                        color: palette.textSecondary,
                      ),
                    ),
                    value:
                        isIncomeReceivableSelected ? false : _isPrimaryIncome,
                    activeThumbColor: palette.primaryAction,
                    onChanged: isIncomeReceivableSelected
                        ? null
                        : (val) => setState(() => _isPrimaryIncome = val),
                  ),
                ),
              ),
            ],

            const SizedBox(height: 16),

            // STEP 3A: Kategori (untuk EXPENSE & INCOME)
            if (_selectedType != 'TRANSFER' &&
                filteredCategories.isNotEmpty) ...[
              _QuickAddLabel(strings.categoryLabel, palette: palette),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  ...filteredCategories.map((cat) {
                    final isSelected = _selectedCategoryId == cat.id;
                    final onPrimary =
                        palette.isDark ? const Color(0xFF081E2E) : Colors.white;
                    return ChoiceChip(
                      key: Key('chip_category_${cat.id}'),
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      side: BorderSide.none,
                      label: Text(
                        strings.categoryDisplayName(cat.id, cat.name),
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
                          setState(() => _selectedCategoryId = cat.id),
                    );
                  }),
                  if (_selectedType == 'EXPENSE' && !_isEditing)
                    ChoiceChip(
                      key: const Key('chip_toggle_split_bill'),
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      side: BorderSide.none,
                      showCheckmark: false,
                      avatar: Icon(
                        Icons.call_split_rounded,
                        size: 15,
                        color: _isSplitBillMode
                            ? Colors.white
                            : palette.positiveIndicator,
                      ),
                      label: Text(strings.splitBillChipLabel),
                      selected: _isSplitBillMode,
                      selectedColor: palette.positiveIndicator,
                      backgroundColor: palette.positiveBackground,
                      labelStyle: TextStyle(
                        color: _isSplitBillMode
                            ? Colors.white
                            : palette.positiveIndicator,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                      onSelected: (selected) {
                        setState(() {
                          _isSplitBillMode = selected;
                          _errorMessage = null;
                          if (selected) {
                            _selectedPocketId = null;
                            if (selectedSourceAccount?.type == 'LIABILITY') {
                              _selectedAccountId =
                                  _findDefaultLiquidAccount(accounts)?.id;
                            }
                          }
                        });
                      },
                    ),
                  ActionChip(
                    key: const Key('chip_add_custom_category'),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    side: BorderSide.none,
                    backgroundColor:
                        palette.softContainer.withValues(alpha: 0.7),
                    label: Text(
                      strings.addCategoryChipLabel,
                      style: TextStyle(
                        color: palette.primaryAction,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: _showAddCustomCategoryDialog,
                  ),
                ],
              ),
              const SizedBox(height: 14),
            ],

            // STEP 3B: Akun
            _QuickAddLabel(
              _selectedType == 'TRANSFER'
                  ? strings.fromAccountLabel
                  : (_selectedType == 'INCOME'
                      ? strings.toIncomeAccountLabel
                      : strings.paymentAccountLabel),
              palette: palette,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: visibleSourceAccounts.map((acc) {
                final isSelected = _selectedAccountId == acc.id;
                final isLiability = acc.type == 'LIABILITY';
                final onPrimary =
                    palette.isDark ? const Color(0xFF081E2E) : Colors.white;
                return ChoiceChip(
                  key: Key('chip_account_${acc.id}'),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  side: BorderSide.none,
                  label: Text(
                    isLiability ? '${acc.name} (PayLater)' : acc.name,
                  ),
                  selected: isSelected,
                  selectedColor: isLiability
                      ? palette.warningIndicator
                      : palette.primaryAction,
                  backgroundColor: isLiability
                      ? palette.warningBackground
                      : palette.softContainer,
                  labelStyle: TextStyle(
                    color: isSelected
                        ? (isLiability ? Colors.white : onPrimary)
                        : (isLiability
                            ? palette.warningText
                            : palette.softContainerText),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                  showCheckmark: false,
                  onSelected: (_) {
                    setState(() {
                      _selectedAccountId = acc.id;
                      if (_selectedType == 'EXPENSE' &&
                          acc.type == 'LIABILITY') {
                        _selectedPocketId = null;
                      } else if (_selectedType == 'TRANSFER' &&
                          _selectedDestinationAccountId == acc.id) {
                        final others =
                            accounts.where((a) => a.id != acc.id).toList();
                        if (others.isNotEmpty) {
                          final liabilityOther = others
                              .where((a) => a.type == 'LIABILITY')
                              .toList();
                          final nextDest = liabilityOther.isNotEmpty
                              ? liabilityOther.first
                              : others.first;
                          _selectedDestinationAccountId = nextDest.id;
                          _selectedPocketId = nextDest.type == 'LIABILITY'
                              ? _findActivePayLaterPocket(activePockets)?.id
                              : null;
                        }
                      }
                    });
                  },
                );
              }).toList(),
            ),

            // Info akrual PayLater saat EXPENSE dengan akun LIABILITY
            if (isPayLaterExpense) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: palette.warningBackground,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: palette.warningIndicator.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.lock_clock_rounded,
                      size: 18,
                      color: palette.warningText,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        strings.payLaterAccrualInfo,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: palette.warningText,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Ke Akun (khusus TRANSFER)
            if (_selectedType == 'TRANSFER') ...[
              const SizedBox(height: 14),
              _QuickAddLabel(
                strings.toDestinationAccountLabel,
                palette: palette,
              ),
              const SizedBox(height: 8),
              if (_isEditingLegacyNullTransfer) ...[
                Container(
                  key: const Key('legacy_transfer_locked_dest'),
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: palette.backgroundCanvas,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: palette.surfaceBorder),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.lock_outline_rounded,
                        size: 16,
                        color: palette.textSecondary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          strings.legacyTransferUnknownDest,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: palette.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                _QuickAddInfoBanner(
                  key: const Key('banner_edit_legacy_transfer_notice'),
                  icon: Icons.info_outline_rounded,
                  message: strings.legacyTransferRollbackNotice,
                  palette: palette,
                ),
              ] else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: destinationAccounts.map((acc) {
                    final isSelected = _selectedDestinationAccountId == acc.id;
                    final isLiability = acc.type == 'LIABILITY';
                    final enteredAmount =
                        CurrencyFormatter.parseRupiah(_amountController.text);
                    final isPayLaterInsufficient = !_isEditing &&
                        isLiability &&
                        acc.balance > 0 &&
                        enteredAmount > 0 &&
                        enteredAmount < acc.balance;
                    final onPrimary =
                        palette.isDark ? const Color(0xFF081E2E) : Colors.white;
                    final label = isLiability && acc.balance > 0
                        ? strings.liabilityDebtLabel(
                            acc.name,
                            CurrencyFormatter.formatRupiah(acc.balance),
                          )
                        : acc.name;
                    return ChoiceChip(
                      key: Key('chip_dest_account_${acc.id}'),
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      side: BorderSide.none,
                      label: Text(
                        label,
                        style: const TextStyle(
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      selected: isSelected,
                      selectedColor: isLiability
                          ? palette.warningIndicator
                          : palette.primaryAction,
                      backgroundColor: isPayLaterInsufficient
                          ? palette.backgroundCanvas
                          : (isLiability
                              ? palette.warningBackground
                              : palette.softContainer),
                      labelStyle: TextStyle(
                        color: isSelected
                            ? (isLiability ? Colors.white : onPrimary)
                            : (isPayLaterInsufficient
                                ? palette.textMuted
                                : (isLiability
                                    ? palette.warningText
                                    : palette.softContainerText)),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                      showCheckmark: false,
                      onSelected: (_) {
                        if (isPayLaterInsufficient) {
                          setState(() {
                            _errorMessage =
                                strings.recordAmountLessThanPayLaterError(
                              acc.name,
                              CurrencyFormatter.formatRupiah(enteredAmount),
                              CurrencyFormatter.formatRupiah(acc.balance),
                            );
                          });
                          return;
                        }
                        setState(() {
                          _errorMessage = null;
                          _selectedDestinationAccountId = acc.id;
                          if (acc.type == 'LIABILITY') {
                            _selectedPocketId =
                                _findActivePayLaterPocket(activePockets)?.id;
                          } else {
                            _selectedPocketId = null;
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
            ],

            // Tujuan Pemasukan (khusus tab INCOME jika ada pocket aktif DEBT_RECEIVABLE)
            if (showIncomeReceivableSelector) ...[
              const SizedBox(height: 14),
              _QuickAddLabel(strings.incomePurposeLabel, palette: palette),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    key: const Key('chip_income_pocket_main'),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    side: BorderSide.none,
                    label: Text(strings.mainPocketRegularChip),
                    selected: _selectedPocketId == null,
                    selectedColor: palette.primaryAction,
                    backgroundColor: palette.softContainer,
                    labelStyle: TextStyle(
                      color: _selectedPocketId == null
                          ? (palette.isDark
                              ? const Color(0xFF081E2E)
                              : Colors.white)
                          : palette.softContainerText,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                    showCheckmark: false,
                    onSelected: (_) => setState(() {
                      _selectedPocketId = null;
                      _selectedSettleParticipantIds.clear();
                      _isPrimaryIncome = _isEditing
                          ? widget.editingTransaction!.isPrimaryIncome
                          : true;
                    }),
                  ),
                  ...activeReceivablePockets.map((pocket) {
                    final isSelected = _selectedPocketId == pocket.id;
                    return ChoiceChip(
                      key: Key('chip_income_pocket_${pocket.id}'),
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      side: BorderSide.none,
                      label: Text(
                        strings.repaymentChipLabel(
                          pocket.name,
                          CurrencyFormatter.formatRupiah(
                            pocket.allocatedAmount,
                          ),
                        ),
                        style: const TextStyle(
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      selected: isSelected,
                      selectedColor: palette.positiveIndicator,
                      backgroundColor: palette.positiveBackground,
                      labelStyle: TextStyle(
                        color: isSelected
                            ? Colors.white
                            : palette.positiveIndicator,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                      showCheckmark: false,
                      onSelected: (_) => setState(() {
                        if (_selectedPocketId != pocket.id) {
                          _selectedPocketId = pocket.id;
                          _selectedSettleParticipantIds.clear();
                        }
                        _isPrimaryIncome = false;
                      }),
                    );
                  }),
                ],
              ),

              // Daftar Anggota Split Bill yang Membayar (khusus INCOME ke pocket DEBT_RECEIVABLE)
              if (!_isEditing && _selectedPocketId != null)
                Builder(
                  builder: (context) {
                    final participants = ref
                            .watch(
                              receivableParticipantsByPocketProvider(
                                _selectedPocketId!,
                              ),
                            )
                            .value ??
                        const <ReceivableParticipantModel>[];
                    final unpaidFriends = participants
                        .where((p) => !p.isMe && !p.isSettled)
                        .toList();
                    if (unpaidFriends.isEmpty) {
                      return const SizedBox.shrink();
                    }
                    final enteredAmount =
                        CurrencyFormatter.parseRupiah(_amountController.text);
                    final selectedTotal = unpaidFriends
                        .where(
                          (p) => _selectedSettleParticipantIds.contains(p.id),
                        )
                        .fold<int>(0, (sum, p) => sum + p.remainingAmount);
                    final remainingAvailable =
                        max(0, enteredAmount - selectedTotal);
                    final isSelectedExceeding =
                        enteredAmount > 0 && selectedTotal > enteredAmount;
                    final hasAnyInsufficient = enteredAmount > 0 &&
                        unpaidFriends.any((p) {
                          if (_selectedSettleParticipantIds.contains(p.id)) {
                            return false;
                          }
                          return p.remainingAmount > 0 &&
                              enteredAmount <
                                  selectedTotal + p.remainingAmount;
                        });

                    Widget buildParticipantTile(ReceivableParticipantModel p) {
                      final isSelected =
                          _selectedSettleParticipantIds.contains(p.id);
                      final projectedTotal = isSelected
                          ? selectedTotal
                          : selectedTotal + p.remainingAmount;
                      final isInsufficient = !isSelected &&
                          enteredAmount > 0 &&
                          p.remainingAmount > 0 &&
                          enteredAmount < projectedTotal;

                      final bgColor = isSelected
                          ? palette.positiveIndicator
                          : (isInsufficient
                              ? palette.surfaceCard
                              : palette.positiveBackground);
                      final fgColor = isSelected
                          ? Colors.white
                          : (isInsufficient
                              ? palette.textMuted
                              : palette.positiveIndicator);
                      final subFgColor = isSelected
                          ? Colors.white.withValues(alpha: 0.92)
                          : (isInsufficient
                              ? palette.textMuted
                              : palette.textPrimary);

                      return Material(
                        color: bgColor,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: isInsufficient
                              ? BorderSide(
                                  color: palette.surfaceBorder
                                      .withValues(alpha: 0.8),
                                )
                              : BorderSide.none,
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          key: Key('chip_quick_add_participant_${p.id}'),
                          onTap: isInsufficient
                              ? null
                              : () {
                                  setState(() {
                                    _errorMessage = null;
                                    if (!isSelected) {
                                      _selectedSettleParticipantIds.add(p.id);
                                      if (_amountController.text
                                          .trim()
                                          .isEmpty) {
                                        _amountController.text =
                                            CurrencyFormatter.formatPlainNumber(
                                          p.remainingAmount,
                                        );
                                      }
                                      if (_noteController.text.trim().isEmpty) {
                                        _noteController.text =
                                            'Pelunasan ${p.name}';
                                      }
                                    } else {
                                      _selectedSettleParticipantIds
                                          .remove(p.id);
                                    }
                                  });
                                },
                          child: Opacity(
                            opacity: isInsufficient ? 0.55 : 1.0,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 9,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        isSelected
                                            ? Icons.check_circle_rounded
                                            : (isInsufficient
                                                ? Icons.block_rounded
                                                : Icons.person_outline_rounded),
                                        size: 15,
                                        color: fgColor,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          p.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: fgColor,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Padding(
                                    padding: const EdgeInsets.only(left: 21),
                                    child: Text(
                                      CurrencyFormatter.formatRupiah(
                                        p.remainingAmount,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: subFgColor,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }

                    final rows = <Widget>[];
                    for (var i = 0; i < unpaidFriends.length; i += 2) {
                      final left = unpaidFriends[i];
                      final right = i + 1 < unpaidFriends.length
                          ? unpaidFriends[i + 1]
                          : null;
                      rows.add(
                        Padding(
                          padding: EdgeInsets.only(
                            bottom: i + 2 < unpaidFriends.length ? 8 : 0,
                          ),
                          child: Row(
                            children: [
                              Expanded(child: buildParticipantTile(left)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: right != null
                                    ? buildParticipantTile(right)
                                    : const SizedBox.shrink(),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    return Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Container(
                        key: const Key(
                          'quick_add_receivable_participants_section',
                        ),
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: palette.backgroundCanvas,
                          borderRadius: BorderRadius.circular(AppRadii.control),
                          border: Border.all(color: palette.surfaceBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _QuickAddLabel(
                              strings.quickAddReceivableParticipantsLabel,
                              palette: palette,
                            ),
                            const SizedBox(height: 8),
                            ...rows,
                            if (isSelectedExceeding) ...[
                              const SizedBox(height: 8),
                              Text(
                                strings
                                    .recordAmountLessThanSelectedParticipantsError(
                                  CurrencyFormatter.formatRupiah(enteredAmount),
                                  CurrencyFormatter.formatRupiah(selectedTotal),
                                ),
                                key: const Key(
                                  'quick_add_participants_insufficient_notice',
                                ),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: palette.deficitAlert,
                                ),
                              ),
                            ] else if (hasAnyInsufficient) ...[
                              const SizedBox(height: 8),
                              Text(
                                strings.quickAddParticipantsInsufficientHint(
                                  CurrencyFormatter.formatRupiah(
                                    remainingAvailable,
                                  ),
                                ),
                                key: const Key(
                                  'quick_add_participants_insufficient_notice',
                                ),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: palette.textSecondary,
                                ),
                              ),
                            ],
                            const SizedBox(height: 6),
                            Text(
                              strings.quickAddReceivableParticipantsHint,
                              style: TextStyle(
                                fontSize: 11,
                                color: palette.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
            ],

            // STEP 3C: Pengaturan Split Bill Inline ATAU Sumber Pocket
            if (_selectedType == 'EXPENSE' && !_isEditing && _isSplitBillMode) ...[
              const SizedBox(height: 14),
              _buildInlineSplitBillPanel(
                context: context,
                palette: palette,
                strings: strings,
                accounts: accounts,
                categories: categories,
              ),
            ] else if (showPocketSelector) ...[
              const SizedBox(height: 14),
              _QuickAddLabel(strings.sourcePocketLabel, palette: palette),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    key: const Key('chip_pocket_main'),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    side: BorderSide.none,
                    label: const Text('Main Pocket'),
                    selected: _selectedPocketId == null,
                    selectedColor: palette.primaryAction,
                    backgroundColor: palette.softContainer,
                    labelStyle: TextStyle(
                      color: _selectedPocketId == null
                          ? (palette.isDark
                              ? const Color(0xFF081E2E)
                              : Colors.white)
                          : palette.softContainerText,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                    showCheckmark: false,
                    onSelected: (_) => setState(() {
                      _selectedPocketId = null;
                      _selectedRestockItemIds.clear();
                    }),
                  ),
                  ...activePockets.map((pocket) {
                    final isSelected = _selectedPocketId == pocket.id;
                    final enteredAmount =
                        CurrencyFormatter.parseRupiah(_amountController.text);
                    final isPayLaterPocketInsufficient = !_isEditing &&
                        pocket.behaviorType ==
                            PocketModel.behaviorInstallmentReserve &&
                        pocket.allocatedAmount > 0 &&
                        enteredAmount > 0 &&
                        enteredAmount < pocket.allocatedAmount;
                    return ChoiceChip(
                      key: Key('chip_pocket_${pocket.id}'),
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      side: BorderSide.none,
                      label: Text(
                        _buildPocketChipLabel(pocket, strings),
                        style: const TextStyle(
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      selected: isSelected,
                      selectedColor: palette.primaryAction,
                      backgroundColor: isPayLaterPocketInsufficient
                          ? palette.backgroundCanvas
                          : palette.softContainer,
                      labelStyle: TextStyle(
                        color: isSelected
                            ? (palette.isDark
                                ? const Color(0xFF081E2E)
                                : Colors.white)
                            : (isPayLaterPocketInsufficient
                                ? palette.textMuted
                                : palette.softContainerText),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                      showCheckmark: false,
                      onSelected: (_) {
                        if (isPayLaterPocketInsufficient) {
                          setState(() {
                            _errorMessage =
                                strings.recordAmountLessThanPayLaterError(
                              pocket.name,
                              CurrencyFormatter.formatRupiah(enteredAmount),
                              CurrencyFormatter.formatRupiah(
                                pocket.allocatedAmount,
                              ),
                            );
                          });
                          return;
                        }
                        setState(() {
                          _errorMessage = null;
                          if (_selectedPocketId != pocket.id) {
                            _selectedPocketId = pocket.id;
                            _selectedRestockItemIds.clear();
                          }
                        });
                      },
                    );
                  }),
                ],
              ),

              // Rincian Barang dari Pocket Terpilih (Auto-Restock saat Simpan EXPENSE)
              if (_selectedType == 'EXPENSE' &&
                  !_isEditing &&
                  _selectedPocketId != null)
                Builder(
                  builder: (context) {
                    final pocketItems = ref
                            .watch(
                              pocketItemsByPocketProvider(_selectedPocketId!),
                            )
                            .value ??
                        const <PocketItemModel>[];
                    if (pocketItems.isEmpty) {
                      return const SizedBox.shrink();
                    }
                    final nowMs = ref.watch(currentTimeProvider);
                    final enteredAmount =
                        CurrencyFormatter.parseRupiah(_amountController.text);
                    final selectedTotal = pocketItems
                        .where((i) => _selectedRestockItemIds.contains(i.id))
                        .fold<int>(0, (sum, i) => sum + i.amount);

                    return Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Container(
                        key: const Key('quick_add_pocket_items_section'),
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: palette.backgroundCanvas,
                          borderRadius: BorderRadius.circular(AppRadii.control),
                          border: Border.all(color: palette.surfaceBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _QuickAddLabel(
                              strings.quickAddPocketItemsLabel,
                              palette: palette,
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: pocketItems.map((item) {
                                final isSelected =
                                    _selectedRestockItemIds.contains(item.id);
                                final isDue = item.isDueAt(nowMs);
                                final projectedTotal = isSelected
                                    ? selectedTotal
                                    : selectedTotal + item.amount;
                                final isInsufficient = !isSelected &&
                                    enteredAmount > 0 &&
                                    item.amount > 0 &&
                                    enteredAmount < projectedTotal;
                                final priceText = item.amount > 0
                                    ? ' • ${CurrencyFormatter.formatRupiah(item.amount)}'
                                    : '';
                                final dueSuffix = isDue
                                    ? ' (${strings.pocketItemNeedToBuyChip})'
                                    : '';
                                return FilterChip(
                                  key: Key(
                                    'chip_quick_add_pocket_item_${item.id}',
                                  ),
                                  visualDensity: VisualDensity.compact,
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  side: BorderSide.none,
                                  showCheckmark: false,
                                  avatar: Icon(
                                    isSelected
                                        ? Icons.check_circle_rounded
                                        : (isInsufficient
                                            ? Icons.block_rounded
                                            : (isDue
                                                ? Icons.shopping_bag_outlined
                                                : Icons
                                                    .check_circle_outline_rounded)),
                                    size: 15,
                                    color: isSelected
                                        ? Colors.white
                                        : (isInsufficient
                                            ? palette.textMuted
                                            : (isDue
                                                ? palette.deficitAlert
                                                : palette.softContainerText)),
                                  ),
                                  label: Text(
                                    '${item.name}$priceText$dueSuffix',
                                    style: const TextStyle(
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                  selected: isSelected,
                                  selectedColor: palette.positiveIndicator,
                                  backgroundColor: isInsufficient
                                      ? palette.surfaceCard
                                      : (isDue
                                          ? palette.deficitBackground
                                          : palette.softContainer),
                                  labelStyle: TextStyle(
                                    color: isSelected
                                        ? Colors.white
                                        : (isInsufficient
                                            ? palette.textMuted
                                            : (isDue
                                                ? palette.deficitAlert
                                                : palette.softContainerText)),
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  onSelected: (selected) {
                                    if (selected && isInsufficient) {
                                      setState(() {
                                        _errorMessage = selectedTotal == 0
                                            ? strings
                                                .recordAmountLessThanItemError(
                                                item.name,
                                                CurrencyFormatter.formatRupiah(
                                                  enteredAmount,
                                                ),
                                                CurrencyFormatter.formatRupiah(
                                                  item.amount,
                                                ),
                                              )
                                            : strings
                                                .recordAmountLessThanSelectedItemsError(
                                                CurrencyFormatter.formatRupiah(
                                                  enteredAmount,
                                                ),
                                                CurrencyFormatter.formatRupiah(
                                                  projectedTotal,
                                                ),
                                              );
                                      });
                                      return;
                                    }
                                    setState(() {
                                      _errorMessage = null;
                                      if (selected) {
                                        _selectedRestockItemIds.add(item.id);
                                        if (_noteController.text
                                            .trim()
                                            .isEmpty) {
                                          _noteController.text = item.name;
                                        }
                                        if (_amountController.text
                                                .trim()
                                                .isEmpty &&
                                            item.amount > 0) {
                                          _amountController.text =
                                              CurrencyFormatter
                                                  .formatPlainNumber(
                                            item.amount,
                                          );
                                        }
                                      } else {
                                        _selectedRestockItemIds.remove(item.id);
                                      }
                                    });
                                  },
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              strings.quickAddPocketItemsHint,
                              style: TextStyle(
                                fontSize: 11,
                                color: palette.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
            ],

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

            // Submit Button
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                key: const Key('btn_submit_transaction'),
                onPressed: _isSubmitting
                    ? null
                    : () => _handleSubmit(
                          accounts: accounts,
                          categories: categories,
                          pockets: pockets,
                        ),
                child: Text(
                  _isEditing
                      ? strings.saveChangesButton
                      : strings.saveTransactionButton,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInlineSplitBillPanel({
    required BuildContext context,
    required AppPalette palette,
    required AppStrings strings,
    required List<AccountModel> accounts,
    required List<CategoryModel> categories,
  }) {
    final onPrimary = palette.isDark ? const Color(0xFF081E2E) : Colors.white;
    final parsedAmount = CurrencyFormatter.parseRupiah(_amountController.text);
    final calculator = ref.read(splitBillCalculatorProvider);
    final rawDiscount = _parseSplitDiscountRaw();
    final discountAmount = _splitDiscountIsPercent
        ? calculator.calculateDiscountAmount(
            baseAmount: parsedAmount,
            rawValue: rawDiscount,
            isPercentage: true,
          )
        : calculator.calculateDiscountFromFinalTotal(
            baseAmount: parsedAmount,
            finalTotalAfterDiscount: rawDiscount,
          );
    final netTotal = max(0, parsedAmount - discountAmount);
    final activeParticipants = _activeSplitParticipants;
    final friendsList = _splitParticipants.where((p) => !p.isMe).toList();

    int myShare = 0;
    int totalReceivable = 0;
    int enteredCustomSubtotal = 0;
    Map<String, int> sharePreviewById = const {};
    Map<String, int> rawCustomById = const {};

    if (!_splitCustomMode && netTotal > 0 && activeParticipants.isNotEmpty) {
      final res = calculator.calculateEqualSplit(
        totalAmount: netTotal,
        participants: activeParticipants,
      );
      myShare = res.myShareAmount;
      totalReceivable = res.totalReceivableAmount;
      sharePreviewById = {
        for (final s in res.shares) s.participantId: s.finalAmount,
      };
    } else if (_splitCustomMode && activeParticipants.isNotEmpty) {
      rawCustomById = <String, int>{
        for (final p in activeParticipants)
          p.id: CurrencyFormatter.parseRupiah(
            _controllerForSplitParticipant(p.id).text,
          ),
      };
      enteredCustomSubtotal =
          rawCustomById.values.fold<int>(0, (sum, v) => sum + v);
      final customRes = calculator.calculateCustomSplitWithDiscount(
        participants: activeParticipants,
        rawSharesByParticipantId: rawCustomById,
        discountAmount: discountAmount,
        baseSubtotal: parsedAmount > 0 ? parsedAmount : null,
        discountMode: _splitCustomDiscountMode,
      );
      myShare = customRes.myShareAmount;
      totalReceivable = customRes.totalReceivableAmount;
      sharePreviewById = {
        for (final s in customRes.shares) s.participantId: s.finalAmount,
      };
    }
    final remainingNormalCustom =
        parsedAmount > enteredCustomSubtotal
            ? parsedAmount - enteredCustomSubtotal
            : 0;

    return Container(
      key: const Key('inline_split_bill_panel'),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.backgroundCanvas,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(
          color: palette.positiveIndicator.withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.call_split_rounded,
                    size: 18,
                    color: palette.positiveIndicator,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      strings.inlineSplitBillSectionTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              TextButton.icon(
                key: const Key('btn_open_full_split_bill'),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                ),
                onPressed: () {
                  final draftTitle = _splitTitleController.text.trim().isNotEmpty
                      ? _splitTitleController.text.trim()
                      : _noteController.text.trim();
                  final draftNote = _descriptionController.text.trim();
                  final draftLocation = _locationController.text.trim();
                  final navigator = Navigator.of(context);
                  navigator.pop();
                  navigator.push(
                    MaterialPageRoute<void>(
                      builder: (_) => SplitBillScreen(
                        initialTitle: draftTitle.isNotEmpty ? draftTitle : null,
                        initialAmount: parsedAmount > 0 ? parsedAmount : null,
                        initialAccountId: _selectedAccountId,
                        initialCategoryId: _selectedCategoryId,
                        initialNote: draftNote.isNotEmpty ? draftNote : null,
                        initialLocation:
                            draftLocation.isNotEmpty ? draftLocation : null,
                        initialTimestamp: _customTimestamp,
                        initialTabIndex: 1,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.receipt_long_rounded, size: 14),
                label: Text(
                  strings.inlineSplitOpenItemizedButton,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('input_inline_split_title'),
            controller: _splitTitleController,
            textCapitalization: TextCapitalization.words,
            style: TextStyle(color: palette.textPrimary, fontSize: 13),
            decoration: InputDecoration(
              isDense: true,
              labelText: strings.inlineSplitBillTitleLabel,
              hintText: _noteController.text.trim().isNotEmpty
                  ? _noteController.text.trim()
                  : strings.inlineSplitBillTitleHint,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ChoiceChip(
                key: const Key('chip_inline_split_equal'),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                side: BorderSide.none,
                showCheckmark: false,
                selected: !_splitCustomMode,
                selectedColor: palette.primaryAction,
                backgroundColor: palette.softContainer,
                label: Text(strings.inlineSplitModeEqual),
                labelStyle: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color:
                      !_splitCustomMode ? onPrimary : palette.softContainerText,
                ),
                onSelected: (_) => setState(() => _splitCustomMode = false),
              ),
              ChoiceChip(
                key: const Key('chip_inline_split_custom'),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                side: BorderSide.none,
                showCheckmark: false,
                selected: _splitCustomMode,
                selectedColor: palette.primaryAction,
                backgroundColor: palette.softContainer,
                label: Text(strings.inlineSplitModeCustom),
                labelStyle: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color:
                      _splitCustomMode ? onPrimary : palette.softContainerText,
                ),
                onSelected: (_) => setState(() => _splitCustomMode = true),
              ),
              FilterChip(
                key: const Key('chip_inline_split_include_me'),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                side: BorderSide.none,
                showCheckmark: false,
                selected: _splitIncludeMe,
                selectedColor: palette.positiveBackground,
                backgroundColor: palette.surfaceCard,
                label: Text(strings.splitIncludeMeTitle),
                labelStyle: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: _splitIncludeMe
                      ? palette.positiveIndicator
                      : palette.textSecondary,
                ),
                onSelected: (v) => setState(() => _splitIncludeMe = v),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Diskon Opsional (% Persen ATAU Total Akhir Setelah Diskon) — 100% int
          TextField(
            key: const Key('input_inline_split_discount'),
            controller: _splitDiscountController,
            keyboardType: TextInputType.number,
            inputFormatters: _splitDiscountIsPercent
                ? [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(3),
                  ]
                : const [RupiahInputFormatter()],
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            decoration: InputDecoration(
              isDense: true,
              labelText: _splitDiscountIsPercent
                  ? strings.splitDiscountLabel
                  : strings.splitDiscountFinalTotalLabel,
              prefixText: _splitDiscountIsPercent ? null : 'Rp ',
              suffixText: _splitDiscountIsPercent ? '%' : null,
              hintText: _splitDiscountIsPercent
                  ? strings.splitDiscountPercentHint
                  : strings.splitDiscountRupiahHint,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              ChoiceChip(
                key: const Key('chip_inline_discount_percent'),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                side: BorderSide.none,
                showCheckmark: false,
                selected: _splitDiscountIsPercent,
                selectedColor: palette.primaryAction,
                backgroundColor: palette.softContainer,
                label: const Text('%'),
                labelStyle: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: _splitDiscountIsPercent
                      ? onPrimary
                      : palette.softContainerText,
                ),
                onSelected: (_) {
                  if (!_splitDiscountIsPercent) {
                    setState(() {
                      _splitDiscountIsPercent = true;
                      _splitDiscountController.clear();
                    });
                  }
                },
              ),
              ChoiceChip(
                key: const Key('chip_inline_discount_rupiah'),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                side: BorderSide.none,
                showCheckmark: false,
                selected: !_splitDiscountIsPercent,
                selectedColor: palette.primaryAction,
                backgroundColor: palette.softContainer,
                label: Text(strings.splitDiscountFinalTotalChip),
                labelStyle: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: !_splitDiscountIsPercent
                      ? onPrimary
                      : palette.softContainerText,
                ),
                onSelected: (_) {
                  if (_splitDiscountIsPercent) {
                    setState(() {
                      _splitDiscountIsPercent = false;
                      _splitDiscountController.clear();
                    });
                  }
                },
              ),
            ],
          ),
          if (!_splitDiscountIsPercent &&
              parsedAmount > 0 &&
              rawDiscount > parsedAmount) ...[
            const SizedBox(height: 6),
            Text(
              strings.splitFinalTotalExceedsSubtotalError(
                CurrencyFormatter.formatRupiah(parsedAmount),
              ),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: palette.deficitAlert,
              ),
            ),
          ],
          if (discountAmount > 0 && parsedAmount > 0) ...[
            const SizedBox(height: 6),
            Container(
              key: const Key('inline_split_discount_preview'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: palette.softContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                strings.splitDiscountSummaryLine(
                  formattedDiscount:
                      CurrencyFormatter.formatRupiah(discountAmount),
                  formattedNetTotal: CurrencyFormatter.formatRupiah(netTotal),
                  percent: _splitDiscountIsPercent ? rawDiscount : null,
                ),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: palette.softContainerText,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            if (_splitCustomMode) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    key: const Key('chip_inline_discount_dist_equal'),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    side: BorderSide.none,
                    showCheckmark: false,
                    selected: _splitCustomDiscountMode ==
                        SplitCustomDiscountMode.equalPerPerson,
                    selectedColor: palette.primaryAction,
                    backgroundColor: palette.surfaceCard,
                    label: Text(strings.splitDiscountDistributionEqualChip),
                    labelStyle: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: _splitCustomDiscountMode ==
                              SplitCustomDiscountMode.equalPerPerson
                          ? onPrimary
                          : palette.textSecondary,
                    ),
                    onSelected: (_) => setState(
                      () => _splitCustomDiscountMode =
                          SplitCustomDiscountMode.equalPerPerson,
                    ),
                  ),
                  ChoiceChip(
                    key: const Key('chip_inline_discount_dist_prop'),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    side: BorderSide.none,
                    showCheckmark: false,
                    selected: _splitCustomDiscountMode ==
                        SplitCustomDiscountMode.proportional,
                    selectedColor: palette.primaryAction,
                    backgroundColor: palette.surfaceCard,
                    label: Text(
                      strings.splitDiscountDistributionProportionalChip,
                    ),
                    labelStyle: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: _splitCustomDiscountMode ==
                              SplitCustomDiscountMode.proportional
                          ? onPrimary
                          : palette.textSecondary,
                    ),
                    onSelected: (_) => setState(
                      () => _splitCustomDiscountMode =
                          SplitCustomDiscountMode.proportional,
                    ),
                  ),
                ],
              ),
            ],
          ],
          const SizedBox(height: 10),
          // Daftar peserta (mulai tanpa dummy Teman 1; bisa rename & hapus bebas)
          ...activeParticipants.map((p) {
            final sharePreview = sharePreviewById[p.id] ?? 0;
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Icon(
                    p.isMe ? Icons.person_rounded : Icons.group_outlined,
                    size: 16,
                    color: p.isMe
                        ? palette.primaryAction
                        : palette.positiveIndicator,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: InkWell(
                      key: Key('btn_rename_inline_friend_${p.id}'),
                      onTap: () => _renameInlineSplitParticipant(p),
                      borderRadius: BorderRadius.circular(6),
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              p.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: palette.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.edit_outlined,
                            size: 13,
                            color: palette.textMuted,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_splitCustomMode)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        SizedBox(
                          width: 115,
                          child: TextField(
                            key: Key('input_inline_split_share_${p.id}'),
                            controller: _controllerForSplitParticipant(p.id),
                            keyboardType: TextInputType.number,
                            inputFormatters: const [RupiahInputFormatter()],
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: palette.textPrimary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                            decoration: InputDecoration(
                              isDense: true,
                              prefixText: 'Rp ',
                              hintText: discountAmount > 0
                                  ? strings.splitCustomNormalPriceHint
                                  : '0',
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 8,
                              ),
                            ),
                          ),
                        ),
                        if (discountAmount > 0 && (rawCustomById[p.id] ?? 0) > 0)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              '→ ${CurrencyFormatter.formatRupiah(sharePreview)}',
                              key: Key('preview_inline_split_converted_${p.id}'),
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: palette.positiveIndicator,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                      ],
                    )
                  else
                    Text(
                      CurrencyFormatter.formatRupiah(sharePreview),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: p.isMe
                            ? palette.textSecondary
                            : palette.positiveIndicator,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  if (!p.isMe)
                    IconButton(
                      key: Key('btn_remove_inline_friend_${p.id}'),
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints.tightFor(
                        width: 28,
                        height: 28,
                      ),
                      onPressed: () => _removeInlineSplitFriend(p.id),
                      icon: Icon(
                        Icons.close_rounded,
                        size: 15,
                        color: palette.textSecondary,
                      ),
                    ),
                ],
              ),
            );
          }),
          if (_splitCustomMode && remainingNormalCustom > 0) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    strings.splitCustomRemainingNormalHint(
                      CurrencyFormatter.formatRupiah(remainingNormalCustom),
                    ),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: palette.textSecondary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (_splitIncludeMe)
                    ActionChip(
                      key: const Key('btn_fill_remaining_my_share'),
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      side: BorderSide.none,
                      backgroundColor: palette.softContainer,
                      label: Text(
                        strings.splitFillRemainingButton,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: palette.softContainerText,
                        ),
                      ),
                      onPressed: () {
                        final me = activeParticipants
                            .where((p) => p.isMe)
                            .firstOrNull;
                        if (me == null) return;
                        final currentMe = rawCustomById[me.id] ?? 0;
                        final nextMe = currentMe + remainingNormalCustom;
                        _controllerForSplitParticipant(me.id).text =
                            CurrencyFormatter.formatPlainNumber(nextMe);
                      },
                    ),
                ],
              ),
            ),
          ],
          if (friendsList.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                strings.inlineSplitNoFriendsHint,
                key: const Key('inline_split_no_friends_hint'),
                style: TextStyle(
                  fontSize: 11.5,
                  color: palette.textSecondary,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('input_inline_split_add_friend'),
                  controller: _splitAddFriendController,
                  textCapitalization: TextCapitalization.words,
                  style: TextStyle(fontSize: 12.5, color: palette.textPrimary),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: strings.inlineSplitAddFriendHint,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                  ),
                  onSubmitted: (_) => _addInlineSplitFriend(),
                ),
              ),
              const SizedBox(width: 6),
              FilledButton.tonal(
                key: const Key('btn_inline_split_add_friend'),
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                ),
                onPressed: _addInlineSplitFriend,
                child: const Icon(Icons.person_add_alt_1_rounded, size: 16),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            key: const Key('inline_split_summary_banner'),
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: palette.positiveBackground,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 4,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Text(
                  '${strings.splitMyShareLabel}: ${CurrencyFormatter.formatRupiah(myShare)}',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: palette.textSecondary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  '${strings.inlineSplitTotalReceivableLabel}: ${CurrencyFormatter.formatRupiah(totalReceivable)}',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: palette.positiveIndicator,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypeTab({
    required Key key,
    required String label,
    required String type,
    required AppPalette palette,
    required List<AccountModel> accounts,
    required List<CategoryModel> categories,
    required List<PocketModel> pockets,
  }) {
    final isSelected = _selectedType == type;
    return Expanded(
      child: GestureDetector(
        key: key,
        onTap: () => _onTypeChanged(
          type,
          accounts: accounts,
          categories: categories,
          pockets: pockets,
        ),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? palette.primaryAction : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: isSelected ? Colors.white : palette.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickAddLabel extends StatelessWidget {
  final String text;
  final AppPalette palette;

  const _QuickAddLabel(this.text, {required this.palette});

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

class _QuickAddInfoBanner extends StatelessWidget {
  final IconData icon;
  final String message;
  final AppPalette palette;

  const _QuickAddInfoBanner({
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
          Icon(
            icon,
            size: 18,
            color: palette.warningText,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 11,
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
