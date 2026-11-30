import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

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
import '../../../pockets/presentation/widgets/close_pocket_dialog.dart';

Future<void> showQuickAddTransactionSheet(
  BuildContext context, {
  int? initialAmount,
  String? initialMerchantOrNote,
  String? initialAccountId,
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
      initialAccountId: initialAccountId,
      initialType: initialType,
      initialTimestamp: initialTimestamp,
      editingTransaction: editingTransaction,
    ),
  );
}

class QuickAddTransactionSheet extends ConsumerStatefulWidget {
  final int? initialAmount;
  final String? initialMerchantOrNote;
  final String? initialAccountId;
  final String? initialType;
  final int? initialTimestamp;
  final TransactionModel? editingTransaction;

  const QuickAddTransactionSheet({
    super.key,
    this.initialAmount,
    this.initialMerchantOrNote,
    this.initialAccountId,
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
  final FocusNode _amountFocusNode = FocusNode();

  String _selectedType = 'EXPENSE'; // 'EXPENSE' | 'INCOME' | 'TRANSFER'
  bool _isPrimaryIncome = true;

  String? _selectedCategoryId;
  String? _selectedAccountId;
  String? _selectedDestinationAccountId;
  String? _selectedPocketId; // null = Main Pocket
  int? _customTimestamp; // null = pakai waktu aktual saat simpan (Create mode)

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
    final editing = widget.editingTransaction;
    if (editing != null) {
      _selectedType = editing.type;
      _amountController.text =
          CurrencyFormatter.formatPlainNumber(editing.amount);
      final existingNote = editing.merchantOrNote?.trim();
      if (existingNote != null && existingNote.isNotEmpty) {
        _noteController.text = existingNote;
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

    final initNote = widget.initialMerchantOrNote?.trim();
    if (initNote != null && initNote.isNotEmpty) {
      _noteController.text = initNote;
    }

    final initAccount = widget.initialAccountId?.trim();
    if (initAccount != null && initAccount.isNotEmpty) {
      _selectedAccountId = initAccount;
    }

    if (widget.initialTimestamp != null && widget.initialTimestamp! > 0) {
      final nowMs = ref.read(transactionClockProvider)();
      _customTimestamp = widget.initialTimestamp! > nowMs
          ? nowMs
          : widget.initialTimestamp;
    }

    if (!_hasPrefilledValidAmount) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _amountFocusNode.requestFocus();
        }
      });
    }
  }

  @override
  void dispose() {
    _amountFocusNode.dispose();
    _amountController.dispose();
    _noteController.dispose();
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

  String _noteHint(AppStrings strings) {
    switch (_selectedType) {
      case 'INCOME':
        return strings.noteHintIncome;
      case 'TRANSFER':
        return strings.noteHintTransfer;
      default:
        return strings.noteHintExpense;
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

    final rawNote = _noteController.text.trim();
    final merchantOrNote = rawNote.isNotEmpty ? rawNote : null;

    final txTimestamp = _customTimestamp ?? ref.read(transactionClockProvider)();
    final resolvedDestId =
        (_selectedType == 'TRANSFER' && !_isEditingLegacyNullTransfer)
            ? destAccount?.id
            : null;

    final tx = TransactionModel(
      id: _isEditing ? widget.editingTransaction!.id : 'tx_${_uuid.v4()}',
      type: _selectedType,
      amount: amount,
      accountId: sourceAccount.id,
      destinationAccountId: resolvedDestId,
      pocketId: effectivePocketId,
      categoryId: categoryId,
      merchantOrNote: merchantOrNote,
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
    final visibleSourceAccounts = _selectedType == 'EXPENSE'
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

            // STEP 2: Input Singkat Tujuan / Catatan
            TextField(
              key: const Key('quick_add_note_field'),
              controller: _noteController,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              style: TextStyle(color: palette.textPrimary),
              decoration: InputDecoration(
                labelText: strings.noteLabel,
                hintText: _noteHint(strings),
                prefixIcon: Icon(
                  Icons.edit_note_rounded,
                  color: palette.textSecondary,
                ),
              ),
            ),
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
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    key: const Key('chip_income_pocket_main'),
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
                      _isPrimaryIncome = _isEditing
                          ? widget.editingTransaction!.isPrimaryIncome
                          : true;
                    }),
                  ),
                  ...activeReceivablePockets.map((pocket) {
                    final isSelected = _selectedPocketId == pocket.id;
                    return ChoiceChip(
                      key: Key('chip_income_pocket_${pocket.id}'),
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
                        _selectedPocketId = pocket.id;
                        _isPrimaryIncome = false;
                      }),
                    );
                  }),
                ],
              ),
            ],

            // STEP 3C: Sumber Pocket
            if (showPocketSelector) ...[
              const SizedBox(height: 14),
              _QuickAddLabel(strings.sourcePocketLabel, palette: palette),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    key: const Key('chip_pocket_main'),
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
                    onSelected: (_) =>
                        setState(() => _selectedPocketId = null),
                  ),
                  ...activePockets.map((pocket) {
                    final isSelected = _selectedPocketId == pocket.id;
                    return ChoiceChip(
                      key: Key('chip_pocket_${pocket.id}'),
                      side: BorderSide.none,
                      label: Text(
                        _buildPocketChipLabel(pocket, strings),
                        style: const TextStyle(
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      selected: isSelected,
                      selectedColor: palette.primaryAction,
                      backgroundColor: palette.softContainer,
                      labelStyle: TextStyle(
                        color: isSelected
                            ? (palette.isDark
                                ? const Color(0xFF081E2E)
                                : Colors.white)
                            : palette.softContainerText,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                      showCheckmark: false,
                      onSelected: (_) =>
                          setState(() => _selectedPocketId = pocket.id),
                    );
                  }),
                ],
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
