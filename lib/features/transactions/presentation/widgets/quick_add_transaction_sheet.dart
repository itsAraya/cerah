import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/models/account_model.dart';
import '../../../../core/models/category_model.dart';
import '../../../../core/models/pocket_model.dart';
import '../../../../core/models/transaction_model.dart';
import '../../../../core/providers/finance_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';

Future<void> showQuickAddTransactionSheet(
  BuildContext context, {
  int? initialAmount,
  String? initialMerchantOrNote,
  String? initialAccountId,
  String? initialType,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surfaceCard,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.sheet)),
    ),
    builder: (context) => QuickAddTransactionSheet(
      initialAmount: initialAmount,
      initialMerchantOrNote: initialMerchantOrNote,
      initialAccountId: initialAccountId,
      initialType: initialType,
    ),
  );
}

class QuickAddTransactionSheet extends ConsumerStatefulWidget {
  final int? initialAmount;
  final String? initialMerchantOrNote;
  final String? initialAccountId;
  final String? initialType;

  const QuickAddTransactionSheet({
    super.key,
    this.initialAmount,
    this.initialMerchantOrNote,
    this.initialAccountId,
    this.initialType,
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

  String? _errorMessage;
  bool _isSubmitting = false;

  bool get _hasPrefilledValidAmount =>
      widget.initialAmount != null && widget.initialAmount! > 0;

  @override
  void initState() {
    super.initState();
    final initType = widget.initialType;
    if (initType == 'EXPENSE' ||
        initType == 'INCOME' ||
        initType == 'TRANSFER') {
      _selectedType = initType!;
    }

    if (_hasPrefilledValidAmount) {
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

  /// Memastikan pilihan akun, tujuan transfer, kategori, dan pocket selalu valid
  /// saat data stream pertama kali masuk atau saat tab jenis transaksi berubah.
  void _syncSelections({
    required List<AccountModel> accounts,
    required List<CategoryModel> categories,
    required List<PocketModel> pockets,
  }) {
    if (accounts.isEmpty) return;

    final liquidAccounts = accounts.where((a) => a.type == 'LIQUID').toList();
    final activePockets = pockets.where((p) => p.isActive).toList();

    if (_selectedType == 'INCOME') {
      // Tab INCOME hanya boleh akun LIQUID
      final validSource = liquidAccounts.any((a) => a.id == _selectedAccountId);
      if (!validSource) {
        _selectedAccountId = _findDefaultLiquidAccount(accounts)?.id;
      }
      _selectedDestinationAccountId = null;

      // Pada tab INCOME, _selectedPocketId hanya valid jika merujuk ke pocket aktif DEBT_RECEIVABLE
      final isValidReceivable = _selectedPocketId != null &&
          activePockets.any(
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
      // Dari akun: wajib LIQUID
      final validSource = liquidAccounts.any((a) => a.id == _selectedAccountId);
      if (!validSource) {
        _selectedAccountId = _findDefaultLiquidAccount(accounts)?.id;
      }

      // Ke akun: tidak boleh sama dengan akun asal
      final destinationCandidates =
          accounts.where((a) => a.id != _selectedAccountId).toList();
      final validDest = destinationCandidates
          .any((a) => a.id == _selectedDestinationAccountId);
      if (!validDest && destinationCandidates.isNotEmpty) {
        // Prioritaskan akun LIABILITY (bayar PayLater) bila tersedia
        final liabilityDest = destinationCandidates
            .where((a) => a.type == 'LIABILITY')
            .toList();
        _selectedDestinationAccountId = liabilityDest.isNotEmpty
            ? liabilityDest.first.id
            : destinationCandidates.first.id;

        // Pra-pilih Cadangan PayLater bila tujuan adalah LIABILITY
        final chosenDest = accounts.firstWhere(
          (a) => a.id == _selectedDestinationAccountId,
        );
        if (chosenDest.type == 'LIABILITY') {
          _selectedPocketId = _findActivePayLaterPocket(activePockets)?.id;
        } else {
          _selectedPocketId = null;
        }
      }
    } else {
      // EXPENSE: semua akun (LIQUID & LIABILITY)
      final validSource = accounts.any((a) => a.id == _selectedAccountId);
      if (!validSource) {
        _selectedAccountId = _findDefaultAccount(accounts)?.id;
      }
      _selectedDestinationAccountId = null;

      // Saat akun LIABILITY dipilih pada tab EXPENSE, paksa pocketId selalu null
      final chosenSource = accounts.where((a) => a.id == _selectedAccountId);
      if (chosenSource.isNotEmpty && chosenSource.first.type == 'LIABILITY') {
        _selectedPocketId = null;
      }
    }

    // Validasi pocket aktif jika terpilih
    if (_selectedPocketId != null &&
        !activePockets.any((p) => p.id == _selectedPocketId)) {
      _selectedPocketId = null;
    }

    // Validasi kategori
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
        _isPrimaryIncome = true;
      } else if (newType == 'EXPENSE') {
        _selectedAccountId = _findDefaultAccount(accounts)?.id;
        final expenseCats =
            categories.where((c) => c.type == 'EXPENSE').toList();
        if (expenseCats.isNotEmpty) {
          _selectedCategoryId = expenseCats.first.id;
        }
      } else if (newType == 'TRANSFER') {
        _selectedAccountId = _findDefaultLiquidAccount(accounts)?.id;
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

  String _noteHint() {
    switch (_selectedType) {
      case 'INCOME':
        return 'Contoh: Kiriman 14-harian / Saldo Awal';
      case 'TRANSFER':
        return 'Contoh: Bayar Shopee PayLater / Pindah Saldo';
      default:
        return 'Contoh: Tahu Walik, Kopi, Bensin';
    }
  }

  String _buildPocketChipLabel(PocketModel pocket) {
    if (_selectedType == 'EXPENSE') {
      if (pocket.behaviorType == PocketModel.behaviorDebtReceivable) {
        return '${pocket.name} • Nalangin (${CurrencyFormatter.formatRupiah(pocket.allocatedAmount)})';
      }
      if (pocket.behaviorType == PocketModel.behaviorDebtPayable) {
        return '${pocket.name} • Bayar Hutang (Sisa ${CurrencyFormatter.formatRupiah(pocket.targetAmount)})';
      }
    }
    return '${pocket.name} (${CurrencyFormatter.formatRupiah(pocket.allocatedAmount)})';
  }

  Future<void> _handleSubmit({
    required List<AccountModel> accounts,
    required List<CategoryModel> categories,
    required List<PocketModel> pockets,
  }) async {
    final amount = CurrencyFormatter.parseRupiah(_amountController.text);
    if (amount <= 0) {
      setState(() => _errorMessage = 'Masukkan nominal Rupiah lebih dari Rp 0.');
      return;
    }

    if (_selectedAccountId == null) {
      setState(() => _errorMessage = 'Pilih akun terlebih dahulu.');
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
      setState(() => _errorMessage = 'Akun tidak ditemukan.');
      return;
    }

    AccountModel? destAccount;
    if (_selectedType == 'TRANSFER') {
      if (_selectedDestinationAccountId == null ||
          _selectedDestinationAccountId == _selectedAccountId) {
        setState(
          () => _errorMessage = 'Akun asal dan akun tujuan tidak boleh sama.',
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
        setState(() => _errorMessage = 'Akun tujuan tidak ditemukan.');
        return;
      }
    }

    final categoryId = _selectedType == 'TRANSFER'
        ? _resolveTransferCategoryId(categories, destAccount)
        : (_selectedCategoryId ??
            (categories.isNotEmpty ? categories.first.id : 'cat_makan'));

    // Guard Sumber / Tujuan Pocket sesuai aturan:
    // - INCOME: null (Main Pocket) ATAU pocket aktif DEBT_RECEIVABLE (pelunasan piutang teman, memaksa isPrimaryIncome = false)
    // - EXPENSE pada LIABILITY: selalu null (akrual otomatis ke INSTALLMENT_RESERVE)
    // - TRANSFER ke LIQUID: selalu null (murni pindah saldo antar dompet)
    // - EXPENSE pada LIQUID & TRANSFER ke LIABILITY: sesuai _selectedPocketId
    String? effectivePocketId;
    var effectiveIsPrimaryIncome = false;

    if (_selectedType == 'INCOME' && sourceAccount.type == 'LIQUID') {
      final isReceivablePocket = _selectedPocketId != null &&
          pockets.any(
            (p) =>
                p.isActive &&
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
    } else if (_selectedType == 'TRANSFER' && destAccount?.type == 'LIABILITY') {
      effectivePocketId = _selectedPocketId;
    } else {
      effectivePocketId = null;
    }

    final rawNote = _noteController.text.trim();
    final merchantOrNote = rawNote.isNotEmpty ? rawNote : null;

    final nowTimestamp = ref.read(transactionClockProvider)();

    final tx = TransactionModel(
      id: 'tx_${_uuid.v4()}',
      type: _selectedType,
      amount: amount,
      accountId: sourceAccount.id,
      pocketId: effectivePocketId,
      categoryId: categoryId,
      merchantOrNote: merchantOrNote,
      isPrimaryIncome: effectiveIsPrimaryIncome,
      timestamp: nowTimestamp,
    );

    setState(() {
      _errorMessage = null;
      _isSubmitting = true;
    });

    try {
      await ref.read(financeRepositoryProvider).recordTransaction(
            tx,
            destinationAccountId:
                _selectedType == 'TRANSFER' ? destAccount?.id : null,
          );

      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Transaksi ${CurrencyFormatter.formatRupiah(amount)} berhasil dicatat',
            ),
            duration: const Duration(seconds: 2),
          ),
        );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal menyimpan transaksi: $e';
        _isSubmitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final accountsAsync = ref.watch(accountsStreamProvider);
    final categoriesAsync = ref.watch(categoriesStreamProvider);
    final pocketsAsync = ref.watch(pocketsStreamProvider);

    final accounts = accountsAsync.value ?? const <AccountModel>[];
    final categories = categoriesAsync.value ?? const <CategoryModel>[];
    final pockets = pocketsAsync.value ?? const <PocketModel>[];
    final activePockets = pockets.where((p) => p.isActive).toList();

    _syncSelections(
      accounts: accounts,
      categories: categories,
      pockets: pockets,
    );

    final liquidAccounts = accounts.where((a) => a.type == 'LIQUID').toList();
    final visibleSourceAccounts =
        _selectedType == 'EXPENSE' ? accounts : liquidAccounts;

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
                selectedDestAccount?.type == 'LIABILITY');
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
                  color: AppColors.surfaceBorder,
                  borderRadius: BorderRadius.circular(100),
                ),
              ),
            ),
            const SizedBox(height: 14),

            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    'Catat Transaksi',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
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
            const SizedBox(height: 10),

            // Transaction Type Tabs (EXPENSE / INCOME / TRANSFER)
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppColors.backgroundCanvas,
                borderRadius: BorderRadius.circular(AppRadii.control),
                border: Border.all(color: AppColors.surfaceBorder),
              ),
              child: Row(
                children: [
                  _buildTypeTab(
                    key: const Key('tab_type_expense'),
                    label: 'Pengeluaran',
                    type: 'EXPENSE',
                    accounts: accounts,
                    categories: categories,
                    pockets: activePockets,
                  ),
                  _buildTypeTab(
                    key: const Key('tab_type_income'),
                    label: 'Pemasukan',
                    type: 'INCOME',
                    accounts: accounts,
                    categories: categories,
                    pockets: activePockets,
                  ),
                  _buildTypeTab(
                    key: const Key('tab_type_transfer'),
                    label: 'Transfer',
                    type: 'TRANSFER',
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
                color: AppColors.backgroundCanvas,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.surfaceBorder),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Text(
                    'Rp',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primaryAction,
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
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.5,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                      decoration: const InputDecoration(
                        hintText: '0',
                        hintStyle: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textMuted,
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
              decoration: InputDecoration(
                labelText: 'Tujuan / Catatan',
                hintText: _noteHint(),
                prefixIcon: const Icon(
                  Icons.edit_note_rounded,
                  color: AppColors.textSecondary,
                ),
              ),
            ),

            // Toggle Pemasukan Utama / Reset Siklus (khusus INCOME)
            if (_selectedType == 'INCOME') ...[
              const SizedBox(height: 12),
              Material(
                color: AppColors.softContainer.withValues(alpha: 0.45),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.control),
                  side: const BorderSide(color: AppColors.surfaceBorder),
                ),
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  child: SwitchListTile.adaptive(
                    key: const Key('switch_primary_income'),
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Pemasukan Utama / Reset Siklus',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      isIncomeReceivableSelected
                          ? 'Pelunasan piutang dari teman otomatis tidak me-reset siklus.'
                          : (_isPrimaryIncome
                              ? 'Me-reset siklus aktif dan memotong jatah pocket kewajiban otomatis.'
                              : 'Dicatat sebagai saldo awal / tambahan tanpa reset siklus.'),
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    value: isIncomeReceivableSelected ? false : _isPrimaryIncome,
                    activeThumbColor: AppColors.primaryAction,
                    onChanged: isIncomeReceivableSelected
                        ? null
                        : (val) => setState(() => _isPrimaryIncome = val),
                  ),
                ),
              ),
            ],

            const SizedBox(height: 16),

            // STEP 3A: Kategori (untuk EXPENSE & INCOME)
            if (_selectedType != 'TRANSFER' && filteredCategories.isNotEmpty) ...[
              const _QuickAddLabel('Kategori'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: filteredCategories.map((cat) {
                  final isSelected = _selectedCategoryId == cat.id;
                  return ChoiceChip(
                    key: Key('chip_category_${cat.id}'),
                    label: Text(cat.name),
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
                    onSelected: (_) =>
                        setState(() => _selectedCategoryId = cat.id),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
            ],

            // STEP 3B: Akun (atau Dari Akun -> Ke Akun untuk TRANSFER)
            _QuickAddLabel(
              _selectedType == 'TRANSFER'
                  ? 'Dari Akun (Sumber Dana)'
                  : (_selectedType == 'INCOME' ? 'Masuk ke Akun' : 'Akun Pembayaran'),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: visibleSourceAccounts.map((acc) {
                final isSelected = _selectedAccountId == acc.id;
                final isLiability = acc.type == 'LIABILITY';
                return ChoiceChip(
                  key: Key('chip_account_${acc.id}'),
                  label: Text(
                    isLiability ? '${acc.name} (PayLater)' : acc.name,
                  ),
                  selected: isSelected,
                  selectedColor: isLiability
                      ? AppColors.warningIndicator
                      : AppColors.primaryAction,
                  backgroundColor: isLiability
                      ? const Color(0xFFFEF3C7)
                      : AppColors.softContainer,
                  labelStyle: TextStyle(
                    color: isSelected
                        ? Colors.white
                        : (isLiability
                            ? const Color(0xFFB45309)
                            : AppColors.softContainerText),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                  showCheckmark: false,
                  onSelected: (_) {
                    setState(() {
                      _selectedAccountId = acc.id;
                      if (_selectedType == 'EXPENSE' && acc.type == 'LIABILITY') {
                        _selectedPocketId = null;
                      } else if (_selectedType == 'TRANSFER' &&
                          _selectedDestinationAccountId == acc.id) {
                        // Guard: akun asal & tujuan tidak boleh sama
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
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.warningIndicator.withValues(alpha: 0.4),
                  ),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.lock_clock_rounded,
                      size: 18,
                      color: Color(0xFFB45309),
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Belanja PayLater otomatis mengunci dana tunai di pocket Cadangan PayLater agar saldo bebas pakai tetap jujur.',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF92400E),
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
              const _QuickAddLabel('Ke Akun Tujuan / Bayar PayLater'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: destinationAccounts.map((acc) {
                  final isSelected = _selectedDestinationAccountId == acc.id;
                  final isLiability = acc.type == 'LIABILITY';
                  final label = isLiability && acc.balance > 0
                      ? '${acc.name} (Utang ${CurrencyFormatter.formatRupiah(acc.balance)})'
                      : acc.name;
                  return ChoiceChip(
                    key: Key('chip_dest_account_${acc.id}'),
                    label: Text(
                      label,
                      style: const TextStyle(
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    selected: isSelected,
                    selectedColor: isLiability
                        ? AppColors.warningIndicator
                        : AppColors.primaryAction,
                    backgroundColor: isLiability
                        ? const Color(0xFFFEF3C7)
                        : AppColors.softContainer,
                    labelStyle: TextStyle(
                      color: isSelected
                          ? Colors.white
                          : (isLiability
                              ? const Color(0xFFB45309)
                              : AppColors.softContainerText),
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
              const _QuickAddLabel('Tujuan Pemasukan'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    key: const Key('chip_income_pocket_main'),
                    label: const Text('Main Pocket / Biasa'),
                    selected: _selectedPocketId == null,
                    selectedColor: AppColors.primaryAction,
                    backgroundColor: AppColors.softContainer,
                    labelStyle: TextStyle(
                      color: _selectedPocketId == null
                          ? Colors.white
                          : AppColors.softContainerText,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                    showCheckmark: false,
                    onSelected: (_) => setState(() {
                      _selectedPocketId = null;
                      _isPrimaryIncome = true;
                    }),
                  ),
                  ...activeReceivablePockets.map((pocket) {
                    final isSelected = _selectedPocketId == pocket.id;
                    return ChoiceChip(
                      key: Key('chip_income_pocket_${pocket.id}'),
                      label: Text(
                        'Pelunasan: ${pocket.name} (${CurrencyFormatter.formatRupiah(pocket.allocatedAmount)})',
                        style: const TextStyle(
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      selected: isSelected,
                      selectedColor: AppColors.positiveIndicator,
                      backgroundColor: const Color(0xFFD1FAE5),
                      labelStyle: TextStyle(
                        color: isSelected
                            ? Colors.white
                            : AppColors.positiveIndicator,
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

            // STEP 3C: Sumber Pocket (hanya untuk EXPENSE LIQUID & TRANSFER ke LIABILITY)
            if (showPocketSelector) ...[
              const SizedBox(height: 14),
              const _QuickAddLabel('Sumber Pocket'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    key: const Key('chip_pocket_main'),
                    label: const Text('Main Pocket'),
                    selected: _selectedPocketId == null,
                    selectedColor: AppColors.primaryAction,
                    backgroundColor: AppColors.softContainer,
                    labelStyle: TextStyle(
                      color: _selectedPocketId == null
                          ? Colors.white
                          : AppColors.softContainerText,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _selectedPocketId = null),
                  ),
                  ...activePockets.map((pocket) {
                    final isSelected = _selectedPocketId == pocket.id;
                    return ChoiceChip(
                      key: Key('chip_pocket_${pocket.id}'),
                      label: Text(
                        _buildPocketChipLabel(pocket),
                        style: const TextStyle(
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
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
                key: const Key('btn_submit_transaction'),
                onPressed: _isSubmitting
                    ? null
                    : () => _handleSubmit(
                          accounts: accounts,
                          categories: categories,
                          pockets: pockets,
                        ),
                child: const Text('Simpan Transaksi'),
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
            color: isSelected ? AppColors.primaryAction : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: isSelected ? Colors.white : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickAddLabel extends StatelessWidget {
  final String text;

  const _QuickAddLabel(this.text);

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
