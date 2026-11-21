import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/models/account_model.dart';
import '../../../core/preferences/app_preferences_provider.dart';
import '../../../core/providers/finance_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/widgets/cerah_snackbar.dart';
import '../../transactions/presentation/widgets/quick_add_transaction_sheet.dart';
import '../data/receipt_ocr_service.dart';
import '../domain/receipt_ocr_parser.dart';

/// Signature callback opsional untuk pengujian widget pada mode Android
/// tanpa memanggil plugin native kamera/ML Kit secara langsung di lingkungan test.
typedef CustomImageOcrPicker = Future<String?> Function(ImageSource source);

class ReceiptScannerScreen extends ConsumerStatefulWidget {
  final bool? debugIsAndroidOverride;
  final CustomImageOcrPicker? customImageOcrPicker;

  const ReceiptScannerScreen({
    super.key,
    this.debugIsAndroidOverride,
    this.customImageOcrPicker,
  });

  @override
  ConsumerState<ReceiptScannerScreen> createState() =>
      _ReceiptScannerScreenState();
}

class _ReceiptScannerScreenState extends ConsumerState<ReceiptScannerScreen> {
  static const String _sampleMinimarketText = '''
INDOMARET POINT SUDIRMAN
JL. JEND SUDIRMAN NO. 45
19/11/2026 15:42 KASIR: RINA
--------------------------------
ROTI TAWAR KUPAS      1   16.500
SUSU UHT FULL CREAM   2   22.000
--------------------------------
TOTAL ITEM                     3
TOTAL DISKON                   0
TOTAL                     38.500
TUNAI                     50.000
KEMBALI                   11.500
''';

  static const String _sampleTransferJagoText = '''
Bank Jago
Transaksi Berhasil
19 Nov 2026 • 14:20 WIB
ID Transaksi: 2026111988776655
Penerima
Tahu Walik Pak Eko
Nominal
Rp 125.000,00
Biaya Admin
Rp 0,00
Total Transaksi
Rp125,000.00
Sumber Dana: Kantong Utama Jago
''';

  static const String _sampleGopayText = '''
GoPay
Pembayaran Berhasil
Merchant: Kopi Tuku Cipete
Waktu: 19/11/2026 09:15
Total Pembayaran
Rp 28.000,-
Metode Pembayaran: Saldo GoPay
''';

  static const String _sampleMechinPetshopText = '''
MECHIN PETSHOP 4
JL. KALIURANG KM 7 SLEMAN
CAT CHOIZE KITTEN TUNA 1KG 31.000
Subtotal 31.000
Disc% Member -1.550
Grand Total Rp 29.450
Kartu Debit Rp 29.450
''';

  static const String _sampleAlfamartText = '''
ALFAMART TIYASAN SLEMAN
PT SUMBER ALFARIA TRIJAYA TBK
Disc. -800
Total Item 2 12,200
Total Disc. 800
Total Belanja 11,400
CPM QRIS Shopeepay 11,400
Kembalian 0
DPP: 10,991 PPN: 1,299
''';

  static const String _sampleShopeePayTransferText = '''
Successful
Transfer From ARYA *******
Transfer To ILHAM ADITYA PRATAMA
Bank Mandiri: 1140032530217
Source of Fund ShopeePay Balance
Total Amount To Pay Rp100.000
Admin Fee Rp2.500 Free
''';

  final TextEditingController _rawTextController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _merchantController = TextEditingController();

  bool _isProcessingOcr = false;
  bool _hasEvaluatedOnce = false;
  ReceiptOcrResult _ocrResult = const ReceiptOcrResult();
  String _selectedType = 'EXPENSE';
  String? _selectedAccountId;

  bool get _isAndroidMode =>
      widget.debugIsAndroidOverride ?? (!kIsWeb && Platform.isAndroid);

  @override
  void dispose() {
    _rawTextController.dispose();
    _amountController.dispose();
    _merchantController.dispose();
    super.dispose();
  }

  String? _resolveInitialAccountId(
    ReceiptOcrResult parsed,
    List<AccountModel> accounts,
  ) {
    if (accounts.isEmpty) {
      return parsed.suggestedAccountId;
    }

    if (parsed.suggestedAccountId != null &&
        accounts.any((a) => a.id == parsed.suggestedAccountId)) {
      return parsed.suggestedAccountId;
    }

    final paymentSource = parsed.detectedPaymentSource?.toLowerCase();
    if (paymentSource != null && paymentSource.isNotEmpty) {
      for (final acc in accounts) {
        final accName = acc.name.toLowerCase();
        if (accName.contains(paymentSource) ||
            paymentSource.contains(accName)) {
          return acc.id;
        }
      }
    }

    final defaultAcc = accounts.firstWhere(
      (a) => a.isDefaultPayment,
      orElse: () => accounts.first,
    );
    return defaultAcc.id;
  }

  void _applyParsedResult(ReceiptOcrResult parsed) {
    final accounts = ref.read(accountsStreamProvider).valueOrNull ?? const [];
    final resolvedAccount = _resolveInitialAccountId(parsed, accounts);

    _amountController.text = parsed.hasAmount
        ? CurrencyFormatter.formatPlainNumber(parsed.amount!)
        : '';
    _merchantController.text = parsed.merchantOrNote ?? '';

    setState(() {
      _ocrResult = parsed;
      _selectedType = 'EXPENSE';
      _selectedAccountId = resolvedAccount;
      _hasEvaluatedOnce = true;
    });
  }

  Future<void> _handlePickAndRecognize(ImageSource source) async {
    if (_isProcessingOcr) return;

    setState(() => _isProcessingOcr = true);

    try {
      ReceiptOcrResult? parsed;

      if (widget.customImageOcrPicker != null) {
        final recognizedRawText = await widget.customImageOcrPicker!(source);
        if (recognizedRawText == null) {
          return;
        }
        parsed = ReceiptOcrParser.parse(recognizedRawText);
      } else if (!kIsWeb && Platform.isAndroid) {
        final picker = ImagePicker();
        final pickedFile = await picker.pickImage(
          source: source,
          imageQuality: 85,
        );
        if (pickedFile == null) {
          return;
        }

        parsed = await ReceiptOcrService.recognizeAndParseImageFile(
          pickedFile.path,
        );
      }

      if (parsed == null || !mounted) {
        return;
      }
      _applyParsedResult(parsed);
    } on PlatformException catch (e) {
      if (!mounted) return;
      showCerahSnackBar(
        context,
        message: 'Gagal mengakses kamera/galeri: ${e.message ?? e.code}',
        tone: CerahSnackBarTone.error,
        duration: const Duration(seconds: 3),
      );
    } catch (_) {
      if (!mounted) return;
      showCerahSnackBar(
        context,
        message:
            'Gagal membaca teks dari gambar. Pastikan foto struk cukup jelas.',
        tone: CerahSnackBarTone.error,
        duration: const Duration(seconds: 3),
      );
    } finally {
      if (mounted) {
        setState(() => _isProcessingOcr = false);
      }
    }
  }

  void _applySimulatedText(String sampleText) {
    _rawTextController.text = sampleText.trim();
    _parseCurrentTextField();
  }

  void _parseCurrentTextField() {
    final raw = _rawTextController.text;
    final parsed = ReceiptOcrParser.parse(raw);
    _applyParsedResult(parsed);
  }

  Future<void> _proceedToQuickAdd() async {
    final parsedEditedAmount =
        CurrencyFormatter.parseRupiah(_amountController.text);
    final editedMerchant = _merchantController.text.trim();

    await showQuickAddTransactionSheet(
      context,
      initialAmount: parsedEditedAmount > 0 ? parsedEditedAmount : null,
      initialMerchantOrNote:
          editedMerchant.isNotEmpty ? editedMerchant : null,
      initialAccountId: _selectedAccountId ?? _ocrResult.suggestedAccountId,
      initialType: _selectedType,
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appPreferencesProvider);
    final strings = AppStrings.of(context);
    final palette = AppPalette.of(context);
    final accounts = ref.watch(accountsStreamProvider).valueOrNull ?? const [];

    // Pastikan akun terpilih selalu sinkron saat stream accounts baru selesai memuat
    if (_hasEvaluatedOnce &&
        _selectedAccountId == null &&
        accounts.isNotEmpty) {
      _selectedAccountId = _resolveInitialAccountId(_ocrResult, accounts);
    }

    return Scaffold(
      backgroundColor: palette.backgroundCanvas,
      appBar: AppBar(
        title: Text(
          strings.scannerScreenTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildPrivacyBanner(strings),
              const SizedBox(height: 16),
              if (_isAndroidMode)
                _buildAndroidCaptureSection(palette, strings)
              else
                _buildDesktopSimulationSection(palette, strings),
              if (_hasEvaluatedOnce) ...[
                const SizedBox(height: 20),
                _buildExtractedResultCard(palette, strings, accounts),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPrivacyBanner(AppStrings strings) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.heroGradientStart, AppColors.heroGradientEnd],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppRadii.card),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.shield_outlined,
              color: Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.privacyBannerTitle,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  strings.privacyBannerSubtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.white,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAndroidCaptureSection(AppPalette palette, AppStrings strings) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: palette.surfaceCard,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            strings.chooseReceiptSourceTitle,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            strings.chooseReceiptSourceSubtitle,
            style: TextStyle(
              fontSize: 12,
              color: palette.textSecondary,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton.icon(
              key: const Key('btn_ocr_camera'),
              onPressed: _isProcessingOcr
                  ? null
                  : () => _handlePickAndRecognize(ImageSource.camera),
              icon: const Icon(Icons.camera_alt_rounded, size: 20),
              label: Text(strings.cameraButtonLabel),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: OutlinedButton.icon(
              key: const Key('btn_ocr_gallery'),
              onPressed: _isProcessingOcr
                  ? null
                  : () => _handlePickAndRecognize(ImageSource.gallery),
              icon: const Icon(Icons.photo_library_rounded, size: 20),
              label: Text(strings.galleryButtonLabel),
            ),
          ),
          if (_isProcessingOcr) ...[
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    strings.extractingOnDeviceText,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: palette.softContainerText,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDesktopSimulationSection(
    AppPalette palette,
    AppStrings strings,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: palette.surfaceCard,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: palette.softContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.desktop_windows_rounded,
                  size: 18,
                  color: palette.softContainerText,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    strings.desktopPreviewBannerText,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: palette.softContainerText,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            strings.quickSamplesTitle,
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
              ActionChip(
                key: const Key('btn_sample_minimarket'),
                side: BorderSide.none,
                avatar: Icon(
                  Icons.receipt_long_rounded,
                  size: 16,
                  color: palette.softContainerText,
                ),
                label: Text(strings.sampleMinimarketLabel),
                onPressed: () => _applySimulatedText(_sampleMinimarketText),
              ),
              ActionChip(
                key: const Key('btn_sample_mechin'),
                side: BorderSide.none,
                avatar: Icon(
                  Icons.pets_rounded,
                  size: 16,
                  color: palette.softContainerText,
                ),
                label: Text(strings.sampleMechinLabel),
                onPressed: () =>
                    _applySimulatedText(_sampleMechinPetshopText),
              ),
              ActionChip(
                key: const Key('btn_sample_alfamart'),
                side: BorderSide.none,
                avatar: Icon(
                  Icons.storefront_rounded,
                  size: 16,
                  color: palette.softContainerText,
                ),
                label: Text(strings.sampleAlfamartLabel),
                onPressed: () => _applySimulatedText(_sampleAlfamartText),
              ),
              ActionChip(
                key: const Key('btn_sample_shopeepay'),
                side: BorderSide.none,
                avatar: Icon(
                  Icons.swap_horiz_rounded,
                  size: 16,
                  color: palette.softContainerText,
                ),
                label: Text(strings.sampleShopeePayLabel),
                onPressed: () =>
                    _applySimulatedText(_sampleShopeePayTransferText),
              ),
              ActionChip(
                key: const Key('btn_sample_transfer_jago'),
                side: BorderSide.none,
                avatar: Icon(
                  Icons.account_balance_rounded,
                  size: 16,
                  color: palette.softContainerText,
                ),
                label: Text(strings.sampleTransferJagoLabel),
                onPressed: () => _applySimulatedText(_sampleTransferJagoText),
              ),
              ActionChip(
                key: const Key('btn_sample_gopay'),
                side: BorderSide.none,
                avatar: Icon(
                  Icons.account_balance_wallet_rounded,
                  size: 16,
                  color: palette.softContainerText,
                ),
                label: Text(strings.sampleGopayLabel),
                onPressed: () => _applySimulatedText(_sampleGopayText),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('input_raw_ocr_text'),
            controller: _rawTextController,
            maxLines: 6,
            minLines: 4,
            style: TextStyle(
              fontSize: 13,
              color: palette.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            decoration: InputDecoration(
              labelText: strings.rawOcrInputLabel,
              hintText: strings.rawOcrInputHint,
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              key: const Key('btn_parse_ocr_text'),
              onPressed: _parseCurrentTextField,
              icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
              label: Text(strings.extractReceiptButton),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExtractedResultCard(
    AppPalette palette,
    AppStrings strings,
    List<AccountModel> accounts,
  ) {
    final currentAmount = CurrencyFormatter.parseRupiah(_amountController.text);
    final hasValidAmount = currentAmount > 0;
    final onPrimary = palette.isDark ? const Color(0xFF081E2E) : Colors.white;
    final unselectedFill = palette.backgroundCanvas;

    final filteredAccounts = _selectedType == 'INCOME'
        ? accounts.where((a) => a.type == 'LIQUID').toList()
        : accounts;
    final effectiveAccountId = filteredAccounts.any(
      (a) => a.id == _selectedAccountId,
    )
        ? _selectedAccountId
        : (filteredAccounts.isNotEmpty ? filteredAccounts.first.id : null);

    return Container(
      key: const Key('card_ocr_result'),
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: palette.surfaceCard,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.primaryAction, width: 1.5),
      ),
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
                  Icons.fact_check_rounded,
                  size: 20,
                  color: palette.softContainerText,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  strings.extractedResultTitle,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: palette.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 1. Editable Amount (100% int murni)
          Text(
            strings.detectedAmountLabel,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: palette.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          TextFormField(
            key: const Key('ocr_edit_amount_field'),
            controller: _amountController,
            keyboardType: TextInputType.number,
            inputFormatters: const [RupiahInputFormatter()],
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: palette.primaryAction,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            decoration: InputDecoration(
              prefixText: 'Rp ',
              prefixStyle: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: palette.primaryAction,
              ),
              hintText: strings.ocrEditAmountHint,
              fillColor: palette.backgroundCanvas,
            ),
            onChanged: (_) => setState(() {}),
          ),
          if (!hasValidAmount) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: palette.warningBackground,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                strings.amountUnreadableWarning,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: palette.warningText,
                ),
              ),
            ),
          ],
          if (_ocrResult.candidateAmounts.length > 1) ...[
            const SizedBox(height: 10),
            Text(
              strings.ocrOtherAmountsLabel,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: palette.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _ocrResult.candidateAmounts.map((candidate) {
                final isSelected = currentAmount == candidate;
                return ChoiceChip(
                  key: Key('ocr_candidate_$candidate'),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  side: BorderSide.none,
                  showCheckmark: false,
                  selected: isSelected,
                  selectedColor: palette.primaryAction,
                  backgroundColor: unselectedFill,
                  label: Text(
                    CurrencyFormatter.formatRupiah(candidate),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isSelected ? onPrimary : palette.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  onSelected: (_) {
                    setState(() {
                      _amountController.text =
                          CurrencyFormatter.formatPlainNumber(candidate);
                    });
                  },
                );
              }).toList(),
            ),
          ],

          const SizedBox(height: 14),

          // 2. Editable Merchant / Purpose
          Text(
            strings.merchantOrPurposeLabel,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: palette.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          TextFormField(
            key: const Key('ocr_edit_merchant_field'),
            controller: _merchantController,
            textCapitalization: TextCapitalization.words,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
            ),
            decoration: InputDecoration(
              hintText: strings.ocrEditMerchantHint,
              fillColor: palette.backgroundCanvas,
            ),
          ),

          const SizedBox(height: 14),

          // 3. Editable Type (Expense / Income / Transfer)
          Text(
            strings.ocrTransactionTypeLabel,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: palette.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildChoiceChip(
                key: const Key('ocr_type_expense'),
                label: strings.tabExpense,
                selected: _selectedType == 'EXPENSE',
                palette: palette,
                onPrimary: onPrimary,
                unselectedFill: unselectedFill,
                onSelected: () => setState(() => _selectedType = 'EXPENSE'),
              ),
              _buildChoiceChip(
                key: const Key('ocr_type_income'),
                label: strings.tabIncome,
                selected: _selectedType == 'INCOME',
                palette: palette,
                onPrimary: onPrimary,
                unselectedFill: unselectedFill,
                onSelected: () {
                  setState(() {
                    _selectedType = 'INCOME';
                    final liquidOnly =
                        accounts.where((a) => a.type == 'LIQUID').toList();
                    if (liquidOnly.isNotEmpty &&
                        !liquidOnly.any((a) => a.id == _selectedAccountId)) {
                      _selectedAccountId = liquidOnly.first.id;
                    }
                  });
                },
              ),
              _buildChoiceChip(
                key: const Key('ocr_type_transfer'),
                label: strings.tabTransfer,
                selected: _selectedType == 'TRANSFER',
                palette: palette,
                onPrimary: onPrimary,
                unselectedFill: unselectedFill,
                onSelected: () => setState(() => _selectedType = 'TRANSFER'),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // 4. Editable Payment Account + Detected Payment Source badge
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                strings.ocrPaymentAccountLabel,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: palette.textSecondary,
                ),
              ),
              if (_ocrResult.detectedPaymentSource != null)
                Container(
                  key: const Key('ocr_detected_payment_badge'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: palette.softContainer,
                    borderRadius: BorderRadius.circular(100),
                  ),
                  child: Text(
                    strings.ocrDetectedPaymentBadge(
                      _ocrResult.detectedPaymentSource!,
                    ),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: palette.softContainerText,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          if (filteredAccounts.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: filteredAccounts.map((acc) {
                final isSelected = effectiveAccountId == acc.id;
                return _buildChoiceChip(
                  key: Key('ocr_account_${acc.id}'),
                  label: acc.name,
                  selected: isSelected,
                  palette: palette,
                  onPrimary: onPrimary,
                  unselectedFill: unselectedFill,
                  onSelected: () =>
                      setState(() => _selectedAccountId = acc.id),
                );
              }).toList(),
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: palette.softContainer,
                borderRadius: BorderRadius.circular(100),
              ),
              child: Text(
                _ocrResult.detectedAccountLabel ??
                    strings.defaultAutoAccountLabel,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: palette.softContainerText,
                ),
              ),
            ),

          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton.icon(
              key: const Key('btn_proceed_to_quick_add'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
              ),
              onPressed: _proceedToQuickAdd,
              icon: const Icon(Icons.arrow_forward_rounded, size: 20),
              label: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  strings.proceedToQuickAddButton,
                  maxLines: 1,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChoiceChip({
    required Key key,
    required String label,
    required bool selected,
    required AppPalette palette,
    required Color onPrimary,
    required Color unselectedFill,
    required VoidCallback onSelected,
  }) {
    return ChoiceChip(
      key: key,
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      side: BorderSide.none,
      showCheckmark: false,
      selected: selected,
      selectedColor: palette.primaryAction,
      backgroundColor: unselectedFill,
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: selected ? onPrimary : palette.textPrimary,
        ),
      ),
      onSelected: (_) => onSelected(),
    );
  }
}
