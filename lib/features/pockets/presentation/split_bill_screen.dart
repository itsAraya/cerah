import 'dart:io' show Platform;
import 'dart:math';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/models/account_model.dart';
import '../../../core/models/category_model.dart';
import '../../../core/models/pocket_model.dart';
import '../../../core/models/receivable_participant_model.dart';
import '../../../core/preferences/app_preferences_provider.dart';
import '../../../core/providers/finance_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/widgets/cerah_snackbar.dart';
import '../../qris/presentation/my_qris_sheet.dart';
import '../../scanner/domain/itemized_receipt_parser.dart';
import '../domain/split_bill_calculator.dart';

enum _SplitDiscountInputMode {
  rupiahDiscount,
  percentage,
  finalTotal,
}

typedef SplitBillImageOcrPicker = Future<String?> Function(ImageSource source);

class SplitBillScreen extends ConsumerStatefulWidget {
  final PocketModel? existingPocket;
  final String? initialTitle;
  final int? initialAmount;
  final String? initialAccountId;
  final String? initialCategoryId;
  final String? initialNote;
  final String? initialLocation;
  final int? initialTimestamp;
  final int initialTabIndex;
  final bool? debugIsAndroidOverride;
  final SplitBillImageOcrPicker? customImageOcrPicker;

  const SplitBillScreen({
    super.key,
    this.existingPocket,
    this.initialTitle,
    this.initialAmount,
    this.initialAccountId,
    this.initialCategoryId,
    this.initialNote,
    this.initialLocation,
    this.initialTimestamp,
    this.initialTabIndex = 0,
    this.debugIsAndroidOverride,
    this.customImageOcrPicker,
  });

  @override
  ConsumerState<SplitBillScreen> createState() => _SplitBillScreenState();
}

class _SplitBillScreenState extends ConsumerState<SplitBillScreen> {
  static const _uuid = Uuid();

  late int _activeTab;
  late final TextEditingController _titleController;
  late final TextEditingController _equalTotalController;
  late final TextEditingController _addFriendController;
  late final TextEditingController _rawReceiptController;
  late final TextEditingController _deliveryFeeController;
  late final TextEditingController _serviceFeeController;
  late final TextEditingController _packagingFeeController;
  late final TextEditingController _taxFeeController;
  late final TextEditingController _discountController;

  bool _includeMe = true;
  bool _recordExpenseNow = true;
  bool _showRawReceiptInput = false;
  bool _isProcessingOcr = false;
  bool _isSubmitting = false;
  bool _loadedExistingParticipants = false;
  _SplitDiscountInputMode _discountInputMode =
      _SplitDiscountInputMode.rupiahDiscount;
  String? _selectedAccountId;
  String? _selectedCategoryId;
  String? _errorMessage;

  SplitAdjustmentRule _adjustmentRule = SplitAdjustmentRule.proportionalAll;

  late List<SplitParticipantInput> _participants;
  final List<SplitItemInput> _items = [];

  bool get _isAndroidMode =>
      widget.debugIsAndroidOverride ?? (!kIsWeb && Platform.isAndroid);

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTabIndex.clamp(0, 1);
    _titleController = TextEditingController(
      text: widget.existingPocket?.name ?? widget.initialTitle ?? '',
    );
    _equalTotalController = TextEditingController(
      text: widget.initialAmount != null && widget.initialAmount! > 0
          ? CurrencyFormatter.formatPlainNumber(widget.initialAmount!)
          : '',
    );
    _selectedAccountId = widget.initialAccountId;
    _selectedCategoryId = widget.initialCategoryId;
    _addFriendController = TextEditingController();
    _rawReceiptController = TextEditingController();
    _deliveryFeeController = TextEditingController();
    _serviceFeeController = TextEditingController();
    _packagingFeeController = TextEditingController();
    _taxFeeController = TextEditingController();
    _discountController = TextEditingController();

    _recordExpenseNow = widget.existingPocket == null;

    _participants = [
      const SplitParticipantInput(id: 'p_me', name: 'Aku', isMe: true),
      const SplitParticipantInput(id: 'p_friend_1', name: 'Teman 1'),
      const SplitParticipantInput(id: 'p_friend_2', name: 'Teman 2'),
    ];

    for (final ctrl in [
      _equalTotalController,
      _deliveryFeeController,
      _serviceFeeController,
      _packagingFeeController,
      _taxFeeController,
      _discountController,
    ]) {
      ctrl.addListener(_onFieldChanged);
    }

    if (widget.existingPocket != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _preloadExistingParticipants();
      });
    }
  }

  Future<void> _preloadExistingParticipants() async {
    final pocket = widget.existingPocket;
    if (pocket == null || _loadedExistingParticipants || !mounted) return;
    _loadedExistingParticipants = true;

    final existing = await ref
        .read(financeRepositoryProvider)
        .getReceivableParticipants(pocket.id);
    if (!mounted || existing.isEmpty) return;

    final totalSum = existing.fold<int>(0, (sum, p) => sum + p.shareAmount);
    setState(() {
      _includeMe = existing.any((p) => p.isMe);
      _participants = existing
          .map(
            (p) => SplitParticipantInput(
              id: p.id,
              name: p.name,
              isMe: p.isMe,
            ),
          )
          .toList();
      if (totalSum > 0) {
        _equalTotalController.text =
            CurrencyFormatter.formatPlainNumber(totalSum);
      }
    });
  }

  void _onFieldChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    for (final ctrl in [
      _equalTotalController,
      _deliveryFeeController,
      _serviceFeeController,
      _packagingFeeController,
      _taxFeeController,
      _discountController,
    ]) {
      ctrl.removeListener(_onFieldChanged);
    }
    _titleController.dispose();
    _equalTotalController.dispose();
    _addFriendController.dispose();
    _rawReceiptController.dispose();
    _deliveryFeeController.dispose();
    _serviceFeeController.dispose();
    _packagingFeeController.dispose();
    _taxFeeController.dispose();
    _discountController.dispose();
    super.dispose();
  }

  List<SplitParticipantInput> get _activeParticipants {
    if (_includeMe) {
      final hasMe = _participants.any((p) => p.isMe);
      if (hasMe) return _participants;
      return [
        SplitParticipantInput(
          id: 'p_me',
          name: AppStrings.of(context).splitMeDefaultName,
          isMe: true,
        ),
        ..._participants,
      ];
    }
    return _participants.where((p) => !p.isMe).toList();
  }

  void _toggleIncludeMe(bool value) {
    final strings = AppStrings.of(context);
    setState(() {
      _includeMe = value;
      if (value && !_participants.any((p) => p.isMe)) {
        _participants = [
          SplitParticipantInput(
            id: 'p_me',
            name: strings.splitMeDefaultName,
            isMe: true,
          ),
          ..._participants,
        ];
      } else if (!value) {
        final meIds = _participants.where((p) => p.isMe).map((p) => p.id).toSet();
        _participants = _participants.where((p) => !p.isMe).toList();
        for (var i = 0; i < _items.length; i++) {
          final item = _items[i];
          if (item.assignedParticipantIds.any(meIds.contains)) {
            _items[i] = item.copyWith(
              assignedParticipantIds: item.assignedParticipantIds
                  .where((id) => !meIds.contains(id))
                  .toList(),
            );
          }
        }
        if (_participants.isEmpty) {
          _participants.add(
            SplitParticipantInput(
              id: 'p_${_uuid.v4()}',
              name: strings.splitFriendDefaultName(1),
            ),
          );
        }
      }
      _errorMessage = null;
    });
  }

  void _setTotalParticipantCount(int desiredTotal) {
    final strings = AppStrings.of(context);
    final minTotal = _includeMe ? 2 : 1;
    final clamped = desiredTotal.clamp(minTotal, 50);

    setState(() {
      final currentMe = _participants.where((p) => p.isMe).toList();
      final friends = _participants.where((p) => !p.isMe).toList();
      final desiredFriends = _includeMe ? clamped - 1 : clamped;

      if (friends.length < desiredFriends) {
        var nextIndex = friends.length + 1;
        while (friends.length < desiredFriends) {
          friends.add(
            SplitParticipantInput(
              id: 'p_${_uuid.v4()}',
              name: strings.splitFriendDefaultName(nextIndex),
            ),
          );
          nextIndex += 1;
        }
      } else if (friends.length > desiredFriends) {
        final removedIds = friends
            .sublist(desiredFriends)
            .map((p) => p.id)
            .toSet();
        friends.removeRange(desiredFriends, friends.length);
        for (var i = 0; i < _items.length; i++) {
          final item = _items[i];
          if (item.assignedParticipantIds.any(removedIds.contains)) {
            _items[i] = item.copyWith(
              assignedParticipantIds: item.assignedParticipantIds
                  .where((id) => !removedIds.contains(id))
                  .toList(),
            );
          }
        }
      }

      _participants = [
        if (_includeMe)
          (currentMe.isNotEmpty
              ? currentMe.first
              : SplitParticipantInput(
                  id: 'p_me',
                  name: strings.splitMeDefaultName,
                  isMe: true,
                )),
        ...friends,
      ];
      _errorMessage = null;
    });
  }

  void _addNamedFriend() {
    final name = _addFriendController.text.trim();
    if (name.isEmpty) return;

    setState(() {
      _participants = [
        ..._participants,
        SplitParticipantInput(
          id: 'p_${_uuid.v4()}',
          name: name,
          isMe: false,
        ),
      ];
      _addFriendController.clear();
      _errorMessage = null;
    });
  }

  void _removeParticipant(String participantId) {
    final target = _participants.where((p) => p.id == participantId).firstOrNull;
    if (target == null || target.isMe) return;

    setState(() {
      _participants =
          _participants.where((p) => p.id != participantId).toList();
      for (var i = 0; i < _items.length; i++) {
        final item = _items[i];
        if (item.assignedParticipantIds.contains(participantId)) {
          _items[i] = item.copyWith(
            assignedParticipantIds: item.assignedParticipantIds
                .where((id) => id != participantId)
                .toList(),
          );
        }
      }
      _errorMessage = null;
    });
  }

  Future<void> _renameParticipant(SplitParticipantInput participant) async {
    final strings = AppStrings.of(context);
    final updatedName = await showDialog<String>(
      context: context,
      builder: (_) => _RenameParticipantDialog(
        initialName: participant.name,
        strings: strings,
      ),
    );

    if (updatedName == null || updatedName.isEmpty || !mounted) return;
    setState(() {
      _participants = _participants
          .map(
            (p) => p.id == participant.id ? p.copyWith(name: updatedName) : p,
          )
          .toList();
    });
  }

  Future<void> _handleScanReceipt(ImageSource source) async {
    if (_isProcessingOcr) return;
    setState(() => _isProcessingOcr = true);

    try {
      String? recognizedRawText;

      if (widget.customImageOcrPicker != null) {
        recognizedRawText = await widget.customImageOcrPicker!(source);
      } else if (!kIsWeb && Platform.isAndroid) {
        final picker = ImagePicker();
        final pickedFile = await picker.pickImage(
          source: source,
          imageQuality: 85,
        );
        if (pickedFile == null) {
          return;
        }

        final inputImage = InputImage.fromFilePath(pickedFile.path);
        final textRecognizer = TextRecognizer(
          script: TextRecognitionScript.latin,
        );
        try {
          final recognized = await textRecognizer.processImage(inputImage);
          recognizedRawText = recognized.text;
        } finally {
          await textRecognizer.close();
        }
      }

      if (recognizedRawText == null || !mounted) return;
      _applyParsedReceiptText(recognizedRawText);
    } on PlatformException catch (e) {
      if (!mounted) return;
      showCerahSnackBar(
        context,
        message: 'OCR error: ${e.message ?? e.code}',
        tone: CerahSnackBarTone.error,
        duration: const Duration(seconds: 3),
      );
    } catch (_) {
      if (!mounted) return;
      showCerahSnackBar(
        context,
        message: AppStrings.of(context).sharedReceiptGenericError,
        tone: CerahSnackBarTone.error,
        duration: const Duration(seconds: 3),
      );
    } finally {
      if (mounted) {
        setState(() => _isProcessingOcr = false);
      }
    }
  }

  void _applySimulatedShopeeFood() {
    _applyParsedReceiptText(ItemizedReceiptParser.sampleShopeeFoodReceipt);
  }

  void _applyParsedReceiptText(String rawText) {
    final parsed = ItemizedReceiptParser.parse(rawText);
    final strings = AppStrings.of(context);

    setState(() {
      if (parsed.merchantName != null &&
          parsed.merchantName!.trim().isNotEmpty &&
          _titleController.text.trim().isEmpty) {
        _titleController.text = parsed.merchantName!;
      }

      if (parsed.items.isNotEmpty) {
        _items
          ..clear()
          ..addAll(
            parsed.items.map(
              (it) => SplitItemInput(
                id: 'item_${_uuid.v4()}',
                name: it.name,
                price: it.price,
                qty: it.qty,
                assignedParticipantIds: const [],
              ),
            ),
          );
      }

      _deliveryFeeController.text = parsed.deliveryFee > 0
          ? CurrencyFormatter.formatPlainNumber(parsed.deliveryFee)
          : '';
      _serviceFeeController.text = parsed.serviceFee > 0
          ? CurrencyFormatter.formatPlainNumber(parsed.serviceFee)
          : '';
      _packagingFeeController.text = parsed.packagingFee > 0
          ? CurrencyFormatter.formatPlainNumber(parsed.packagingFee)
          : '';
      _taxFeeController.text = parsed.taxAmount > 0
          ? CurrencyFormatter.formatPlainNumber(parsed.taxAmount)
          : '';
      _discountInputMode = _SplitDiscountInputMode.rupiahDiscount;
      _discountController.text = parsed.discountAmount > 0
          ? CurrencyFormatter.formatPlainNumber(parsed.discountAmount)
          : '';

      if (parsed.suggestedAccountId != null) {
        final accounts = ref.read(accountsStreamProvider).value ?? const [];
        final isLiquid = accounts.any(
          (a) => a.id == parsed.suggestedAccountId && a.type == 'LIQUID',
        );
        if (isLiquid) {
          _selectedAccountId = parsed.suggestedAccountId;
        }
      }
      _errorMessage = null;
    });

    if (mounted) {
      showCerahSnackBar(
        context,
        message: strings.splitReceiptExtractedSnackbar(parsed.items.length),
      );
    }
  }

  void _toggleItemAssignment(int itemIndex, String participantId) {
    setState(() {
      final item = _items[itemIndex];
      final assigned = List<String>.from(item.assignedParticipantIds);
      if (assigned.contains(participantId)) {
        assigned.remove(participantId);
      } else {
        assigned.add(participantId);
      }
      _items[itemIndex] = item.copyWith(assignedParticipantIds: assigned);
      _errorMessage = null;
    });
  }

  Future<void> _showItemEditorDialog({int? editIndex}) async {
    final strings = AppStrings.of(context);
    final existing = editIndex != null ? _items[editIndex] : null;

    final result = await showDialog<({String name, int price, int qty})>(
      context: context,
      builder: (_) => _ItemEditorDialog(
        existing: existing,
        strings: strings,
      ),
    );

    if (result == null || !mounted) return;

    setState(() {
      if (editIndex != null) {
        _items[editIndex] = _items[editIndex].copyWith(
          name: result.name,
          price: result.price,
          qty: result.qty,
        );
      } else {
        _items.add(
          SplitItemInput(
            id: 'item_${_uuid.v4()}',
            name: result.name,
            price: result.price,
            qty: result.qty,
            assignedParticipantIds: const [],
          ),
        );
      }
      _errorMessage = null;
    });
  }

  int _parseDiscountRaw() {
    if (_discountInputMode == _SplitDiscountInputMode.percentage) {
      final digits = _discountController.text.replaceAll(RegExp(r'[^0-9]'), '');
      return (int.tryParse(digits) ?? 0).clamp(0, 100);
    }
    return CurrencyFormatter.parseRupiah(_discountController.text);
  }

  int _resolveDiscountAmount(SplitBillCalculator calculator, int baseAmount) {
    final raw = _parseDiscountRaw();
    switch (_discountInputMode) {
      case _SplitDiscountInputMode.percentage:
        return calculator.calculateDiscountAmount(
          baseAmount: baseAmount,
          rawValue: raw,
          isPercentage: true,
        );
      case _SplitDiscountInputMode.finalTotal:
        return calculator.calculateDiscountFromFinalTotal(
          baseAmount: baseAmount,
          finalTotalAfterDiscount: raw,
        );
      case _SplitDiscountInputMode.rupiahDiscount:
        return calculator.calculateDiscountAmount(
          baseAmount: baseAmount,
          rawValue: raw,
          isPercentage: false,
        );
    }
  }

  SplitBillResult _computeCurrentResult(SplitBillCalculator calculator) {
    final activeParticipants = _activeParticipants;
    if (_activeTab == 0) {
      final totalAmount =
          CurrencyFormatter.parseRupiah(_equalTotalController.text);
      final discountRp = _resolveDiscountAmount(calculator, totalAmount);
      final netTotal = max(0, totalAmount - discountRp);
      return calculator.calculateEqualSplit(
        totalAmount: netTotal,
        participants: activeParticipants,
      );
    }

    final itemsSubtotal = _items.fold<int>(0, (sum, item) => sum + item.price);
    final resolvedDiscount = _resolveDiscountAmount(calculator, itemsSubtotal);

    return calculator.calculateItemizedSplit(
      participants: activeParticipants,
      items: _items,
      deliveryFee: CurrencyFormatter.parseRupiah(_deliveryFeeController.text),
      serviceFee: CurrencyFormatter.parseRupiah(_serviceFeeController.text),
      packagingFee: CurrencyFormatter.parseRupiah(_packagingFeeController.text),
      tax: CurrencyFormatter.parseRupiah(_taxFeeController.text),
      discountAmount: resolvedDiscount,
      rule: _adjustmentRule,
    );
  }

  Future<void> _handleSave({
    required SplitBillResult result,
    required List<AccountModel> liquidAccounts,
    required List<CategoryModel> expenseCategories,
  }) async {
    final strings = AppStrings.of(context);
    final title = _titleController.text.trim();

    if (title.isEmpty) {
      setState(() => _errorMessage = strings.splitTitleRequiredError);
      return;
    }

    final hasFriends = result.shares.any((s) => !s.isMe);
    if (!hasFriends) {
      setState(() => _errorMessage = strings.splitFriendRequiredError);
      return;
    }

    if (_activeTab == 1 && result.hasUnassignedItems) {
      setState(() => _errorMessage = strings.splitUnassignedSubmitError);
      return;
    }

    if (result.grandTotal <= 0) {
      setState(() => _errorMessage = strings.splitAmountRequiredError);
      return;
    }

    final resolvedAccountId = _selectedAccountId ??
        (liquidAccounts.isNotEmpty
            ? liquidAccounts
                .firstWhere(
                  (a) => a.isDefaultPayment,
                  orElse: () => liquidAccounts.first,
                )
                .id
            : null);

    final resolvedCategoryId = _selectedCategoryId ??
        (expenseCategories.isNotEmpty ? expenseCategories.first.id : null);

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final now = ref.read(transactionClockProvider)();
      final repo = ref.read(financeRepositoryProvider);

      final participantModels = <ReceivableParticipantModel>[];
      for (var i = 0; i < result.shares.length; i++) {
        final share = result.shares[i];
        participantModels.add(
          ReceivableParticipantModel(
            id: 'rp_${_uuid.v4()}',
            pocketId: widget.existingPocket?.id ?? '',
            name: share.name,
            shareAmount: share.finalAmount,
            paidAmount: 0,
            isMe: share.isMe,
            itemSummary: share.itemSummary,
            createdAt: now + i,
          ),
        );
      }

      await repo.saveSplitBillReceivable(
        existingPocketId: widget.existingPocket?.id,
        title: title,
        icon: widget.existingPocket?.icon ?? 'handshake',
        participants: participantModels,
        recordExpenseNow: _recordExpenseNow,
        paymentAccountId: _recordExpenseNow ? resolvedAccountId : null,
        expenseCategoryId: _recordExpenseNow ? resolvedCategoryId : null,
        totalBillAmount: result.grandTotal,
        timestamp: widget.initialTimestamp ?? now,
        note: widget.initialNote,
        location: widget.initialLocation,
      );

      if (!mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      Navigator.of(context).pop(true);
      showCerahSnackBar(
        context,
        messenger: messenger,
        message: strings.splitSavedSnackbar(title),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = '$e';
        _isSubmitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appPreferencesProvider);
    final strings = AppStrings.of(context);
    final palette = AppPalette.of(context);
    final calculator = ref.watch(splitBillCalculatorProvider);
    final accounts = ref.watch(accountsStreamProvider).value ?? const [];
    final categories = ref.watch(categoriesStreamProvider).value ?? const [];

    final liquidAccounts = accounts.where((a) => a.type == 'LIQUID').toList();
    final expenseCategories =
        categories.where((c) => c.type == 'EXPENSE').toList();

    final effectiveAccountId = _selectedAccountId ??
        (liquidAccounts.isNotEmpty
            ? liquidAccounts
                .firstWhere(
                  (a) => a.isDefaultPayment,
                  orElse: () => liquidAccounts.first,
                )
                .id
            : null);

    final effectiveCategoryId = _selectedCategoryId ??
        (expenseCategories.isNotEmpty ? expenseCategories.first.id : null);

    final splitResult = _computeCurrentResult(calculator);
    final activeParticipants = _activeParticipants;
    final onPrimary = palette.isDark ? const Color(0xFF081E2E) : Colors.white;

    return Scaffold(
      extendBody: true,
      backgroundColor: palette.backgroundCanvas,
      appBar: AppBar(
        title: Text(
          strings.splitBillScreenTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton(
              key: const Key('btn_split_bill_my_qris'),
              visualDensity: VisualDensity.compact,
              tooltip: strings.showMyQrisButton,
              style: IconButton.styleFrom(
                backgroundColor: palette.surfaceCard,
                foregroundColor: palette.textPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.control),
                  side: BorderSide(color: palette.surfaceBorder),
                ),
              ),
              onPressed: () {
                final billTitle = _titleController.text.trim();
                final billAmount = splitResult.totalReceivableAmount > 0
                    ? splitResult.totalReceivableAmount
                    : splitResult.grandTotal;
                showMyQrisSheet(
                  context,
                  billTitle: billTitle.isNotEmpty ? billTitle : null,
                  billAmount: billAmount > 0 ? billAmount : null,
                );
              },
              icon: const Icon(Icons.qr_code_2_rounded, size: 20),
            ),
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 112),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Mode Tabs: Bagi Rata vs Dari Struk / Pesanan
              _buildModeSelector(palette, strings, onPrimary),
              const SizedBox(height: 16),

              // Activity / Order Name
              _buildCard(
                palette: palette,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _SectionLabel(
                      strings.splitActivityTitleLabel,
                      palette: palette,
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('split_title_field'),
                      controller: _titleController,
                      textCapitalization: TextCapitalization.words,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                      decoration: InputDecoration(
                        hintText: strings.splitActivityTitleHint,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              if (_activeTab == 0)
                _buildEqualSplitTab(
                  palette: palette,
                  strings: strings,
                  onPrimary: onPrimary,
                  activeParticipants: activeParticipants,
                  result: splitResult,
                )
              else
                _buildReceiptSplitTab(
                  palette: palette,
                  strings: strings,
                  onPrimary: onPrimary,
                  activeParticipants: activeParticipants,
                  result: splitResult,
                ),

              const SizedBox(height: 16),

              // Payment & Expense Recording Card
              _buildPaymentRecordingCard(
                palette: palette,
                strings: strings,
                onPrimary: onPrimary,
                liquidAccounts: liquidAccounts,
                expenseCategories: expenseCategories,
                effectiveAccountId: effectiveAccountId,
                effectiveCategoryId: effectiveCategoryId,
              ),

              if (_errorMessage != null) ...[
                const SizedBox(height: 12),
                Container(
                  key: const Key('split_error_banner'),
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: palette.deficitBackground,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: palette.deficitBorder),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: palette.deficitAlert,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      bottomNavigationBar: _buildStickyBottomBar(
        palette: palette,
        strings: strings,
        result: splitResult,
        liquidAccounts: liquidAccounts,
        expenseCategories: expenseCategories,
      ),
    );
  }

  Widget _buildModeSelector(
    AppPalette palette,
    AppStrings strings,
    Color onPrimary,
  ) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: palette.surfaceCard,
        borderRadius: BorderRadius.circular(AppRadii.control),
        border: Border.all(color: palette.surfaceBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: _ModeTabButton(
              key: const Key('tab_split_equal'),
              label: strings.splitModeEqualTab,
              icon: Icons.groups_rounded,
              selected: _activeTab == 0,
              palette: palette,
              onPrimary: onPrimary,
              onTap: () => setState(() {
                _activeTab = 0;
                _errorMessage = null;
              }),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _ModeTabButton(
              key: const Key('tab_split_receipt'),
              label: strings.splitModeReceiptTab,
              icon: Icons.receipt_long_rounded,
              selected: _activeTab == 1,
              palette: palette,
              onPrimary: onPrimary,
              onTap: () => setState(() {
                _activeTab = 1;
                _errorMessage = null;
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEqualSplitTab({
    required AppPalette palette,
    required AppStrings strings,
    required Color onPrimary,
    required List<SplitParticipantInput> activeParticipants,
    required SplitBillResult result,
  }) {
    final shares = result.shares;
    final minShare = shares.isEmpty
        ? 0
        : shares.map((s) => s.finalAmount).reduce(min);
    final maxShare = shares.isEmpty
        ? 0
        : shares.map((s) => s.finalAmount).reduce(max);
    final perPersonLabel = minShare == maxShare
        ? strings.splitPerPersonSummary(CurrencyFormatter.formatRupiah(minShare))
        : strings.splitPerPersonRangeSummary(
            CurrencyFormatter.formatRupiah(minShare),
            CurrencyFormatter.formatRupiah(maxShare),
          );
    final friendsCount = shares.where((s) => !s.isMe).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Total Amount + Include Me + People Count
        _buildCard(
          palette: palette,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SectionLabel(strings.splitTotalAmountLabel, palette: palette),
              const SizedBox(height: 8),
              TextField(
                key: const Key('split_equal_total_field'),
                controller: _equalTotalController,
                keyboardType: TextInputType.number,
                inputFormatters: const [RupiahInputFormatter()],
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: palette.primaryAction,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                decoration: const InputDecoration(
                  prefixText: 'Rp ',
                  hintText: '105.000',
                ),
              ),
              const SizedBox(height: 12),
              _buildDiscountInputRow(
                palette: palette,
                strings: strings,
                baseAmount:
                    CurrencyFormatter.parseRupiah(_equalTotalController.text),
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                key: const Key('switch_equal_include_me'),
                contentPadding: EdgeInsets.zero,
                value: _includeMe,
                onChanged: _toggleIncludeMe,
                title: Text(
                  strings.splitIncludeMeTitle,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
                subtitle: Text(
                  strings.splitIncludeMeSubtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: palette.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: _SectionLabel(
                      strings.splitPeopleCountLabel,
                      palette: palette,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton.filledTonal(
                        key: const Key('btn_equal_minus_person'),
                        onPressed: () => _setTotalParticipantCount(
                          activeParticipants.length - 1,
                        ),
                        style: IconButton.styleFrom(
                          backgroundColor: palette.softContainer,
                          foregroundColor: palette.softContainerText,
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: const Icon(Icons.remove_rounded, size: 18),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          '${activeParticipants.length}',
                          key: const Key('text_equal_people_count'),
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: palette.textPrimary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      IconButton.filledTonal(
                        key: const Key('btn_equal_plus_person'),
                        onPressed: () => _setTotalParticipantCount(
                          activeParticipants.length + 1,
                        ),
                        style: IconButton.styleFrom(
                          backgroundColor: palette.softContainer,
                          foregroundColor: palette.softContainerText,
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: const Icon(Icons.add_rounded, size: 18),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [2, 3, 4, 5, 10].map((count) {
                  final isSelected = activeParticipants.length == count;
                  return ChoiceChip(
                    key: Key('chip_people_count_$count'),
                    side: BorderSide.none,
                    showCheckmark: false,
                    label: Text('$count'),
                    selected: isSelected,
                    selectedColor: palette.primaryAction,
                    backgroundColor: palette.softContainer,
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: isSelected ? onPrimary : palette.softContainerText,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                    onSelected: (_) => _setTotalParticipantCount(count),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              _buildParticipantsManager(
                palette: palette,
                strings: strings,
                activeParticipants: activeParticipants,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Live Equal Preview Card
        _buildCard(
          key: const Key('card_equal_preview'),
          palette: palette,
          borderColor: palette.primaryAction.withValues(alpha: 0.4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SectionLabel(strings.splitPreviewTitle, palette: palette),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  perPersonLabel,
                  key: const Key('text_equal_per_person'),
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: palette.primaryAction,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (_includeMe) ...[
                _SummaryRow(
                  label: strings.splitMyShareLabel,
                  value: CurrencyFormatter.formatRupiah(result.myShareAmount),
                  valueColor: palette.textPrimary,
                  palette: palette,
                ),
                const SizedBox(height: 6),
              ],
              _SummaryRow(
                label: strings.splitFriendsReceivableLabel(friendsCount),
                value: CurrencyFormatter.formatRupiah(
                  result.totalReceivableAmount,
                ),
                valueColor: palette.positiveIndicator,
                isBold: true,
                palette: palette,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildReceiptSplitTab({
    required AppPalette palette,
    required AppStrings strings,
    required Color onPrimary,
    required List<SplitParticipantInput> activeParticipants,
    required SplitBillResult result,
  }) {
    final friendsCount = result.shares.where((s) => !s.isMe).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Scan / Simulate ShopeeFood Receipt Card
        _buildCard(
          palette: palette,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: palette.softContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.document_scanner_rounded,
                      size: 18,
                      color: palette.softContainerText,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          strings.splitScanReceiptCardTitle,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: palette.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          strings.splitScanReceiptCardSubtitle,
                          style: TextStyle(
                            fontSize: 11,
                            color: palette.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_isAndroidMode) ...[
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        key: const Key('btn_split_ocr_camera'),
                        onPressed: _isProcessingOcr
                            ? null
                            : () => _handleScanReceipt(ImageSource.camera),
                        icon: const Icon(Icons.camera_alt_rounded, size: 18),
                        label: Text(
                          strings.cameraButtonLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('btn_split_ocr_gallery'),
                        onPressed: _isProcessingOcr
                            ? null
                            : () => _handleScanReceipt(ImageSource.gallery),
                        icon:
                            const Icon(Icons.photo_library_rounded, size: 18),
                        label: Text(
                          strings.galleryButtonLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_isProcessingOcr) ...[
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        strings.extractingOnDeviceText,
                        style: TextStyle(
                          fontSize: 12,
                          color: palette.softContainerText,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ] else ...[
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: const Key('btn_simulate_shopeefood'),
                    onPressed: _applySimulatedShopeeFood,
                    icon: const Icon(Icons.fastfood_rounded, size: 18),
                    label: Text(strings.splitSimulateShopeeFoodButton),
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: ActionChip(
                    key: const Key('btn_toggle_paste_receipt'),
                    side: BorderSide.none,
                    avatar: Icon(
                      _showRawReceiptInput
                          ? Icons.expand_less_rounded
                          : Icons.content_paste_rounded,
                      size: 15,
                      color: palette.softContainerText,
                    ),
                    label: Text(strings.splitPasteReceiptToggle),
                    onPressed: () => setState(
                      () => _showRawReceiptInput = !_showRawReceiptInput,
                    ),
                  ),
                ),
                if (_showRawReceiptInput) ...[
                  const SizedBox(height: 10),
                  TextField(
                    key: const Key('input_split_raw_receipt'),
                    controller: _rawReceiptController,
                    maxLines: 5,
                    minLines: 3,
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                    decoration: InputDecoration(
                      hintText: strings.rawOcrInputHint,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      key: const Key('btn_apply_raw_receipt'),
                      onPressed: () =>
                          _applyParsedReceiptText(_rawReceiptController.text),
                      icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
                      label: Text(strings.splitApplyReceiptTextButton),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 2. Participants Card
        _buildCard(
          palette: palette,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SwitchListTile(
                key: const Key('switch_receipt_include_me'),
                contentPadding: EdgeInsets.zero,
                value: _includeMe,
                onChanged: _toggleIncludeMe,
                title: Text(
                  strings.splitIncludeMeTitle,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
                subtitle: Text(
                  strings.splitIncludeMeSubtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: palette.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              _buildParticipantsManager(
                palette: palette,
                strings: strings,
                activeParticipants: activeParticipants,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 3. Editable Items & Tap-to-Assign Card
        _buildCard(
          palette: palette,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: _SectionLabel(
                      strings.splitItemsSectionTitle,
                      palette: palette,
                    ),
                  ),
                  ActionChip(
                    key: const Key('btn_add_split_item'),
                    side: BorderSide.none,
                    avatar: Icon(
                      Icons.add_rounded,
                      size: 16,
                      color: palette.softContainerText,
                    ),
                    label: Text(strings.splitAddItemButton),
                    onPressed: () => _showItemEditorDialog(),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_items.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: palette.backgroundCanvas,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    strings.splitEmptyItemsHint,
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.textSecondary,
                    ),
                  ),
                )
              else
                Column(
                  children: List.generate(_items.length, (index) {
                    final item = _items[index];
                    return Container(
                      key: Key('split_item_card_$index'),
                      margin: EdgeInsets.only(
                        bottom: index == _items.length - 1 ? 0 : 10,
                      ),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: palette.backgroundCanvas,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: item.assignedParticipantIds.isEmpty
                              ? palette.warningIndicator.withValues(alpha: 0.45)
                              : palette.surfaceBorder,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.qty > 1
                                          ? '${item.qty}x ${item.name}'
                                          : item.name,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: palette.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      CurrencyFormatter.formatRupiah(
                                        item.price,
                                      ),
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: palette.primaryAction,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                onPressed: () =>
                                    _showItemEditorDialog(editIndex: index),
                                icon: Icon(
                                  Icons.edit_outlined,
                                  size: 18,
                                  color: palette.textSecondary,
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                onPressed: () => setState(() {
                                  _items.removeAt(index);
                                }),
                                icon: Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                  color: palette.deficitAlert,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            strings.splitTapParticipantsHint,
                            style: TextStyle(
                              fontSize: 11,
                              color: palette.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: activeParticipants.map((p) {
                              final selected =
                                  item.assignedParticipantIds.contains(p.id);
                              return ChoiceChip(
                                key: Key('assign_item_${index}_${p.id}'),
                                side: BorderSide.none,
                                showCheckmark: false,
                                visualDensity: VisualDensity.compact,
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                label: Text(p.name),
                                selected: selected,
                                selectedColor: palette.primaryAction,
                                backgroundColor: palette.surfaceCard,
                                labelStyle: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: selected
                                      ? onPrimary
                                      : palette.textPrimary,
                                ),
                                onSelected: (_) =>
                                    _toggleItemAssignment(index, p.id),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    );
                  }),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 4. Fees, Discount & Distribution Rule Card
        _buildCard(
          palette: palette,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SectionLabel(
                strings.splitFeesAndDiscountTitle,
                palette: palette,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _CompactRupiahField(
                      fieldKey: const Key('field_delivery_fee'),
                      controller: _deliveryFeeController,
                      label: strings.splitDeliveryFeeLabel,
                      palette: palette,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _CompactRupiahField(
                      fieldKey: const Key('field_service_fee'),
                      controller: _serviceFeeController,
                      label: strings.splitServiceFeeLabel,
                      palette: palette,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _CompactRupiahField(
                      fieldKey: const Key('field_packaging_fee'),
                      controller: _packagingFeeController,
                      label: strings.splitPackagingFeeLabel,
                      palette: palette,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _CompactRupiahField(
                      fieldKey: const Key('field_tax_fee'),
                      controller: _taxFeeController,
                      label: strings.splitTaxLabel,
                      palette: palette,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _buildDiscountInputRow(
                palette: palette,
                strings: strings,
                baseAmount: _items.fold<int>(0, (sum, item) => sum + item.price),
              ),
              const SizedBox(height: 14),
              _SectionLabel(
                strings.splitAdjustmentRuleTitle,
                palette: palette,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    key: const Key('chip_rule_proportional'),
                    side: BorderSide.none,
                    showCheckmark: false,
                    label: Text(strings.splitRuleProportionalAll),
                    selected:
                        _adjustmentRule == SplitAdjustmentRule.proportionalAll,
                    selectedColor: palette.primaryAction,
                    backgroundColor: palette.softContainer,
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color:
                          _adjustmentRule == SplitAdjustmentRule.proportionalAll
                              ? onPrimary
                              : palette.softContainerText,
                    ),
                    onSelected: (_) => setState(
                      () => _adjustmentRule =
                          SplitAdjustmentRule.proportionalAll,
                    ),
                  ),
                  ChoiceChip(
                    key: const Key('chip_rule_equal_fees'),
                    side: BorderSide.none,
                    showCheckmark: false,
                    label: Text(strings.splitRuleEqualFees),
                    selected: _adjustmentRule ==
                        SplitAdjustmentRule.equalFeesProportionalDiscount,
                    selectedColor: palette.primaryAction,
                    backgroundColor: palette.softContainer,
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _adjustmentRule ==
                              SplitAdjustmentRule.equalFeesProportionalDiscount
                          ? onPrimary
                          : palette.softContainerText,
                    ),
                    onSelected: (_) => setState(
                      () => _adjustmentRule =
                          SplitAdjustmentRule.equalFeesProportionalDiscount,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 5. Real-time Itemized Summary Preview Card
        _buildCard(
          key: const Key('card_itemized_preview'),
          palette: palette,
          borderColor: palette.primaryAction.withValues(alpha: 0.4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SectionLabel(strings.splitPreviewTitle, palette: palette),
              const SizedBox(height: 8),
              if (result.hasUnassignedItems) ...[
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 10),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: palette.warningBackground,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    strings.splitUnassignedItemsWarning(
                      result.unassignedItemsCount,
                    ),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: palette.warningText,
                    ),
                  ),
                ),
              ],
              _SummaryRow(
                label: strings.splitItemsSubtotalLabel,
                value: CurrencyFormatter.formatRupiah(result.itemsSubtotal),
                valueColor: palette.textSecondary,
                palette: palette,
              ),
              const SizedBox(height: 4),
              _SummaryRow(
                label: strings.splitGrandTotalLabel,
                value: CurrencyFormatter.formatRupiah(result.grandTotal),
                valueColor: palette.primaryAction,
                isBold: true,
                palette: palette,
              ),
              if (_includeMe) ...[
                const SizedBox(height: 4),
                _SummaryRow(
                  label: strings.splitMyShareLabel,
                  value: CurrencyFormatter.formatRupiah(result.myShareAmount),
                  valueColor: palette.textPrimary,
                  palette: palette,
                ),
              ],
              const SizedBox(height: 4),
              _SummaryRow(
                label: strings.splitFriendsReceivableLabel(friendsCount),
                value: CurrencyFormatter.formatRupiah(
                  result.totalReceivableAmount,
                ),
                valueColor: palette.positiveIndicator,
                isBold: true,
                palette: palette,
              ),
              const SizedBox(height: 12),
              Divider(height: 1, color: palette.surfaceBorder),
              const SizedBox(height: 10),
              ...result.shares.map(
                (share) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    share.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: palette.textPrimary,
                                    ),
                                  ),
                                ),
                                if (share.isMe) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: palette.softContainer,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      strings.receivableMyShareBadge,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: palette.softContainerText,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            if (share.itemSummary != null)
                              Text(
                                share.itemSummary!,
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
                      const SizedBox(width: 8),
                      Text(
                        CurrencyFormatter.formatRupiah(share.finalAmount),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: share.isMe
                              ? palette.textPrimary
                              : palette.positiveIndicator,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildParticipantsManager({
    required AppPalette palette,
    required AppStrings strings,
    required List<SplitParticipantInput> activeParticipants,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionLabel(strings.splitParticipantsSectionTitle, palette: palette),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: activeParticipants.map((p) {
            return InputChip(
              key: Key('participant_chip_${p.id}'),
              side: BorderSide.none,
              backgroundColor: p.isMe
                  ? palette.primaryAction.withValues(alpha: 0.14)
                  : palette.softContainer,
              avatar: Icon(
                p.isMe ? Icons.person_rounded : Icons.person_outline_rounded,
                size: 16,
                color: p.isMe
                    ? palette.primaryAction
                    : palette.softContainerText,
              ),
              label: Text(
                p.name,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: p.isMe
                      ? palette.primaryAction
                      : palette.softContainerText,
                ),
              ),
              onPressed: () => _renameParticipant(p),
              onDeleted: p.isMe || activeParticipants.length <= 2
                  ? null
                  : () => _removeParticipant(p.id),
              deleteIconColor: palette.softContainerText,
            );
          }).toList(),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const Key('input_add_friend_name'),
                controller: _addFriendController,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _addNamedFriend(),
                style: TextStyle(fontSize: 13, color: palette.textPrimary),
                decoration: InputDecoration(
                  hintText: strings.splitAddParticipantHint,
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonal(
              key: const Key('btn_add_friend_name'),
              onPressed: _addNamedFriend,
              style: FilledButton.styleFrom(
                backgroundColor: palette.softContainer,
                foregroundColor: palette.softContainerText,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.control),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              ),
              child: Text(strings.splitAddButton),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPaymentRecordingCard({
    required AppPalette palette,
    required AppStrings strings,
    required Color onPrimary,
    required List<AccountModel> liquidAccounts,
    required List<CategoryModel> expenseCategories,
    required String? effectiveAccountId,
    required String? effectiveCategoryId,
  }) {
    return _buildCard(
      palette: palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            key: const Key('switch_record_expense_now'),
            contentPadding: EdgeInsets.zero,
            value: _recordExpenseNow,
            onChanged: (val) => setState(() => _recordExpenseNow = val),
            title: Text(
              strings.splitRecordExpenseTitle,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: palette.textPrimary,
              ),
            ),
            subtitle: Text(
              strings.splitRecordExpenseSubtitle,
              style: TextStyle(
                fontSize: 12,
                color: palette.textSecondary,
              ),
            ),
          ),
          if (_recordExpenseNow) ...[
            const SizedBox(height: 10),
            _SectionLabel(strings.splitPaymentAccountLabel, palette: palette),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: liquidAccounts.map((acc) {
                final isSelected = effectiveAccountId == acc.id;
                return ChoiceChip(
                  key: Key('split_account_${acc.id}'),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  side: BorderSide.none,
                  showCheckmark: false,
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
            if (expenseCategories.isNotEmpty) ...[
              const SizedBox(height: 12),
              _SectionLabel(
                strings.splitExpenseCategoryLabel,
                palette: palette,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: expenseCategories.map((cat) {
                  final isSelected = effectiveCategoryId == cat.id;
                  return ChoiceChip(
                    key: Key('split_category_${cat.id}'),
                    side: BorderSide.none,
                    showCheckmark: false,
                    label: Text(cat.name),
                    selected: isSelected,
                    selectedColor: palette.primaryAction,
                    backgroundColor: palette.softContainer,
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isSelected ? onPrimary : palette.softContainerText,
                    ),
                    onSelected: (_) =>
                        setState(() => _selectedCategoryId = cat.id),
                  );
                }).toList(),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildStickyBottomBar({
    required AppPalette palette,
    required AppStrings strings,
    required SplitBillResult result,
    required List<AccountModel> liquidAccounts,
    required List<CategoryModel> expenseCategories,
  }) {
    final bg = palette.backgroundCanvas;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            bg.withValues(alpha: 0.0),
            bg.withValues(alpha: 0.92),
            bg,
          ],
          stops: const [0.0, 0.38, 1.0],
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
          child: Container(
            width: double.infinity,
            height: 52,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadii.control),
              boxShadow: [
                BoxShadow(
                  color: palette.primaryAction.withValues(
                    alpha: palette.isDark ? 0.34 : 0.28,
                  ),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: FilledButton.icon(
              key: const Key('btn_save_split_bill'),
              onPressed: _isSubmitting
                  ? null
                  : () => _handleSave(
                        result: result,
                        liquidAccounts: liquidAccounts,
                        expenseCategories: expenseCategories,
                      ),
              icon: _isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check_rounded, size: 20),
              label: Text(strings.saveSplitBillButton),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDiscountInputRow({
    required AppPalette palette,
    required AppStrings strings,
    required int baseAmount,
  }) {
    final calculator = ref.read(splitBillCalculatorProvider);
    final rawDiscount = _parseDiscountRaw();
    final discountRp = _resolveDiscountAmount(calculator, baseAmount);
    final netTotal = max(0, baseAmount - discountRp);
    final isPercent = _discountInputMode == _SplitDiscountInputMode.percentage;
    final isFinalTotal =
        _discountInputMode == _SplitDiscountInputMode.finalTotal;
    final onPrimary = palette.isDark ? const Color(0xFF081E2E) : Colors.white;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isFinalTotal
              ? strings.splitDiscountFinalTotalLabel
              : strings.splitDiscountLabel,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: palette.positiveIndicator,
          ),
        ),
        const SizedBox(height: 4),
        TextField(
          key: const Key('field_discount_amount'),
          controller: _discountController,
          keyboardType: TextInputType.number,
          inputFormatters: isPercent
              ? [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(3),
                ]
              : const [RupiahInputFormatter()],
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: palette.positiveIndicator,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
          decoration: InputDecoration(
            prefixText: isPercent ? null : 'Rp ',
            suffixText: isPercent ? '%' : null,
            hintText: isPercent
                ? strings.splitDiscountPercentHint
                : (isFinalTotal ? strings.splitDiscountRupiahHint : '0'),
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 11,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            ChoiceChip(
              key: const Key('chip_split_discount_rp'),
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              side: BorderSide.none,
              showCheckmark: false,
              selected:
                  _discountInputMode == _SplitDiscountInputMode.rupiahDiscount,
              selectedColor: palette.primaryAction,
              backgroundColor: palette.softContainer,
              label: const Text('Rp'),
              labelStyle: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: _discountInputMode ==
                        _SplitDiscountInputMode.rupiahDiscount
                    ? onPrimary
                    : palette.softContainerText,
              ),
              onSelected: (_) {
                if (_discountInputMode !=
                    _SplitDiscountInputMode.rupiahDiscount) {
                  setState(() {
                    _discountInputMode = _SplitDiscountInputMode.rupiahDiscount;
                    _discountController.clear();
                  });
                }
              },
            ),
            ChoiceChip(
              key: const Key('chip_split_discount_percent'),
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              side: BorderSide.none,
              showCheckmark: false,
              selected: isPercent,
              selectedColor: palette.primaryAction,
              backgroundColor: palette.softContainer,
              label: const Text('%'),
              labelStyle: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: isPercent ? onPrimary : palette.softContainerText,
              ),
              onSelected: (_) {
                if (!isPercent) {
                  setState(() {
                    _discountInputMode = _SplitDiscountInputMode.percentage;
                    _discountController.clear();
                  });
                }
              },
            ),
            ChoiceChip(
              key: const Key('chip_split_discount_final_total'),
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              side: BorderSide.none,
              showCheckmark: false,
              selected: isFinalTotal,
              selectedColor: palette.primaryAction,
              backgroundColor: palette.softContainer,
              label: Text(strings.splitDiscountFinalTotalChip),
              labelStyle: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: isFinalTotal ? onPrimary : palette.softContainerText,
              ),
              onSelected: (_) {
                if (!isFinalTotal) {
                  setState(() {
                    _discountInputMode = _SplitDiscountInputMode.finalTotal;
                    _discountController.clear();
                  });
                }
              },
            ),
          ],
        ),
        if (discountRp > 0 && baseAmount > 0) ...[
          const SizedBox(height: 6),
          Text(
            strings.splitDiscountSummaryLine(
              formattedDiscount: CurrencyFormatter.formatRupiah(discountRp),
              formattedNetTotal: CurrencyFormatter.formatRupiah(netTotal),
              percent: isPercent ? rawDiscount : null,
            ),
            key: const Key('split_screen_discount_preview'),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: palette.positiveIndicator,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCard({
    Key? key,
    required AppPalette palette,
    required Widget child,
    Color? borderColor,
  }) {
    return Material(
      key: key,
      color: palette.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.card),
        side: BorderSide(color: borderColor ?? palette.surfaceBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: child,
        ),
      ),
    );
  }
}

class _ModeTabButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final AppPalette palette;
  final Color onPrimary;
  final VoidCallback onTap;

  const _ModeTabButton({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.palette,
    required this.onPrimary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? palette.primaryAction : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? onPrimary : palette.textSecondary,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: selected ? onPrimary : palette.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactRupiahField extends StatelessWidget {
  final Key fieldKey;
  final TextEditingController controller;
  final String label;
  final AppPalette palette;

  const _CompactRupiahField({
    required this.fieldKey,
    required this.controller,
    required this.label,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: palette.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          key: fieldKey,
          controller: controller,
          keyboardType: TextInputType.number,
          inputFormatters: const [RupiahInputFormatter()],
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: palette.textPrimary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
          decoration: const InputDecoration(
            prefixText: 'Rp ',
            hintText: '0',
            isDense: true,
          ),
        ),
      ],
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;
  final bool isBold;
  final AppPalette palette;

  const _SummaryRow({
    required this.label,
    required this.value,
    required this.valueColor,
    this.isBold = false,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
              color: palette.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: isBold ? 15 : 13,
            fontWeight: isBold ? FontWeight.w800 : FontWeight.w700,
            color: valueColor,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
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

class _RenameParticipantDialog extends StatefulWidget {
  final String initialName;
  final AppStrings strings;

  const _RenameParticipantDialog({
    required this.initialName,
    required this.strings,
  });

  @override
  State<_RenameParticipantDialog> createState() =>
      _RenameParticipantDialogState();
}

class _RenameParticipantDialogState extends State<_RenameParticipantDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.strings.splitParticipantsSectionTitle),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(
          hintText: widget.strings.splitAddParticipantHint,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(widget.strings.cancelButton),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: Text(widget.strings.saveChangesButton),
        ),
      ],
    );
  }
}

class _ItemEditorDialog extends StatefulWidget {
  final SplitItemInput? existing;
  final AppStrings strings;

  const _ItemEditorDialog({
    this.existing,
    required this.strings,
  });

  @override
  State<_ItemEditorDialog> createState() => _ItemEditorDialogState();
}

class _ItemEditorDialogState extends State<_ItemEditorDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _qtyCtrl;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameCtrl = TextEditingController(text: existing?.name ?? '');
    _priceCtrl = TextEditingController(
      text: existing != null && existing.price > 0
          ? CurrencyFormatter.formatPlainNumber(existing.price)
          : '',
    );
    _qtyCtrl = TextEditingController(text: (existing?.qty ?? 1).toString());
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _qtyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.strings.splitAddItemButton),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const Key('dialog_item_name_field'),
            controller: _nameCtrl,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: widget.strings.splitItemNameLabel,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              SizedBox(
                width: 72,
                child: TextField(
                  key: const Key('dialog_item_qty_field'),
                  controller: _qtyCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(2),
                  ],
                  decoration: InputDecoration(
                    labelText: widget.strings.splitItemQtyLabel,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  key: const Key('dialog_item_price_field'),
                  controller: _priceCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: const [RupiahInputFormatter()],
                  decoration: InputDecoration(
                    labelText: widget.strings.splitItemPriceLabel,
                    prefixText: 'Rp ',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(widget.strings.cancelButton),
        ),
        FilledButton(
          key: const Key('btn_confirm_item_dialog'),
          onPressed: () {
            final n = _nameCtrl.text.trim();
            final p = CurrencyFormatter.parseRupiah(_priceCtrl.text);
            final q = max(1, int.tryParse(_qtyCtrl.text.trim()) ?? 1);
            if (n.isEmpty || p <= 0) return;
            Navigator.of(context).pop((name: n, price: p, qty: q));
          },
          child: Text(widget.strings.saveChangesButton),
        ),
      ],
    );
  }
}
