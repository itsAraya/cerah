import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../transactions/presentation/widgets/quick_add_transaction_sheet.dart';
import '../domain/receipt_ocr_parser.dart';

/// Signature callback opsional untuk pengujian widget pada mode Android
/// tanpa memanggil plugin native kamera/ML Kit secara langsung di lingkungan test.
typedef CustomImageOcrPicker = Future<String?> Function(ImageSource source);

class ReceiptScannerScreen extends StatefulWidget {
  final bool? debugIsAndroidOverride;
  final CustomImageOcrPicker? customImageOcrPicker;

  const ReceiptScannerScreen({
    super.key,
    this.debugIsAndroidOverride,
    this.customImageOcrPicker,
  });

  @override
  State<ReceiptScannerScreen> createState() => _ReceiptScannerScreenState();
}

class _ReceiptScannerScreenState extends State<ReceiptScannerScreen> {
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

  final TextEditingController _rawTextController = TextEditingController();

  bool _isProcessingOcr = false;
  bool _hasEvaluatedOnce = false;
  ReceiptOcrResult _ocrResult = const ReceiptOcrResult();

  bool get _isAndroidMode =>
      widget.debugIsAndroidOverride ?? (!kIsWeb && Platform.isAndroid);

  @override
  void dispose() {
    _rawTextController.dispose();
    super.dispose();
  }

  Future<void> _handlePickAndRecognize(ImageSource source) async {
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

      if (recognizedRawText == null) {
        return;
      }

      final parsed = ReceiptOcrParser.parse(recognizedRawText);
      if (!mounted) return;
      setState(() {
        _ocrResult = parsed;
        _hasEvaluatedOnce = true;
      });
    } on PlatformException catch (e) {
      if (!mounted) return;
      final palette = AppPalette.of(context);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Gagal mengakses kamera/galeri: ${e.message ?? e.code}',
            ),
            backgroundColor: palette.deficitAlert,
          ),
        );
    } catch (_) {
      if (!mounted) return;
      final palette = AppPalette.of(context);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: const Text(
              'Gagal membaca teks dari gambar. Pastikan foto struk cukup jelas.',
            ),
            backgroundColor: palette.deficitAlert,
          ),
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
    setState(() {
      _ocrResult = parsed;
      _hasEvaluatedOnce = true;
    });
  }

  Future<void> _proceedToQuickAdd() async {
    await showQuickAddTransactionSheet(
      context,
      initialAmount: _ocrResult.amount,
      initialMerchantOrNote: _ocrResult.merchantOrNote,
      initialAccountId: _ocrResult.suggestedAccountId,
      initialType: 'EXPENSE',
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final palette = AppPalette.of(context);

    return Scaffold(
      backgroundColor: palette.backgroundCanvas,
      appBar: AppBar(
        title: Text(strings.scannerScreenTitle),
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
                _buildExtractedResultCard(palette, strings),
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
                Text(
                  strings.extractingOnDeviceText,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: palette.softContainerText,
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

  Widget _buildExtractedResultCard(AppPalette palette, AppStrings strings) {
    final hasAmount = _ocrResult.hasAmount;
    final hasMerchant = _ocrResult.hasMerchant;
    final accountLabel =
        _ocrResult.detectedAccountLabel ?? strings.defaultAutoAccountLabel;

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

          // Nominal Total
          Text(
            strings.detectedAmountLabel,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: palette.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          if (hasAmount)
            Text(
              CurrencyFormatter.formatRupiah(_ocrResult.amount!),
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: palette.primaryAction,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            )
          else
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

          const SizedBox(height: 14),

          // Merchant / Tujuan
          Text(
            strings.merchantOrPurposeLabel,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: palette.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            hasMerchant ? _ocrResult.merchantOrNote! : strings.notDetectedText,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: hasMerchant ? palette.textPrimary : palette.textMuted,
            ),
          ),

          const SizedBox(height: 14),

          // Deteksi Akun
          Text(
            strings.paymentAccountHintLabel,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: palette.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: palette.softContainer,
              borderRadius: BorderRadius.circular(100),
            ),
            child: Text(
              accountLabel,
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
              onPressed: _proceedToQuickAdd,
              icon: const Icon(Icons.arrow_forward_rounded, size: 20),
              label: Text(strings.proceedToQuickAddButton),
            ),
          ),
        ],
      ),
    );
  }
}
