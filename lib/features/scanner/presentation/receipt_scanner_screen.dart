import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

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

  /// Menjalankan pemilihan gambar (`Kamera` atau `Galeri`) dan ekstraksi teks OCR
  /// 100% lokal di perangkat Android dengan guard `Platform.isAndroid` dan `finally { close() }`.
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
        // Jika user membatalkan pemilihan gambar, keluar secara bersih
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

      // Ekstraksi dilakukan 100% di RAM; dilarang mencetak teks mentah ke print/debugPrint
      final parsed = ReceiptOcrParser.parse(recognizedRawText);
      if (!mounted) return;
      setState(() {
        _ocrResult = parsed;
        _hasEvaluatedOnce = true;
      });
    } on PlatformException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Gagal mengakses kamera/galeri: ${e.message ?? e.code}',
            ),
            backgroundColor: AppColors.deficitAlert,
          ),
        );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Gagal membaca teks dari gambar. Pastikan foto struk cukup jelas.',
            ),
            backgroundColor: AppColors.deficitAlert,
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan Struk & Bukti Transfer'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildPrivacyBanner(),
              const SizedBox(height: 16),
              if (_isAndroidMode)
                _buildAndroidCaptureSection()
              else
                _buildDesktopSimulationSection(),
              if (_hasEvaluatedOnce) ...[
                const SizedBox(height: 20),
                _buildExtractedResultCard(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPrivacyBanner() {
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
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '100% On-Device & Privasi Terjaga',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Ekstraksi nominal dan nama toko dari foto struk tunai maupun screenshot bukti transfer diproses langsung di memori perangkat tanpa dikirim ke server.',
                  style: TextStyle(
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

  Widget _buildAndroidCaptureSection() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Pilih Sumber Gambar Struk',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Gunakan kamera untuk memotret struk belanja tunai atau pilih screenshot bukti transfer dari galeri.',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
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
              label: const Text('Foto Struk (Kamera)'),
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
              label: const Text('Pilih dari Galeri'),
            ),
          ),
          if (_isProcessingOcr) ...[
            const SizedBox(height: 16),
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                ),
                SizedBox(width: 10),
                Text(
                  'Sedang mengekstrak teks struk di perangkat...',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.softContainerText,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDesktopSimulationSection() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.softContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.desktop_windows_rounded,
                  size: 18,
                  color: AppColors.softContainerText,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Mode Preview Desktop: Kamera & Google ML Kit berjalan native di Android. Gunakan simulator teks OCR di bawah ini untuk menguji ekstraksi struk & prefill transaksi.',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.softContainerText,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Contoh Cepat Struk & Bukti Transfer',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ActionChip(
                key: const Key('btn_sample_minimarket'),
                avatar: const Icon(
                  Icons.receipt_long_rounded,
                  size: 16,
                  color: AppColors.softContainerText,
                ),
                label: const Text('Struk Minimarket (Tunai)'),
                onPressed: () => _applySimulatedText(_sampleMinimarketText),
              ),
              ActionChip(
                key: const Key('btn_sample_transfer_jago'),
                avatar: const Icon(
                  Icons.account_balance_rounded,
                  size: 16,
                  color: AppColors.softContainerText,
                ),
                label: const Text('Bukti Transfer Bank Jago'),
                onPressed: () => _applySimulatedText(_sampleTransferJagoText),
              ),
              ActionChip(
                key: const Key('btn_sample_gopay'),
                avatar: const Icon(
                  Icons.account_balance_wallet_rounded,
                  size: 16,
                  color: AppColors.softContainerText,
                ),
                label: const Text('Struk Kuliner / GoPay'),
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
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textPrimary,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
            decoration: const InputDecoration(
              labelText: 'Simulasi / Tempel Teks Struk OCR',
              hintText:
                  'Tempel contoh teks struk kasir atau bukti transfer di sini...',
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
              label: const Text('Ekstrak Teks Struk'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExtractedResultCard() {
    final hasAmount = _ocrResult.hasAmount;
    final hasMerchant = _ocrResult.hasMerchant;
    final accountLabel =
        _ocrResult.detectedAccountLabel ?? 'Akun Default (Otomatis)';

    return Container(
      key: const Key('card_ocr_result'),
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.primaryAction, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.softContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.fact_check_rounded,
                  size: 20,
                  color: AppColors.softContainerText,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Hasil Ekstraksi Struk',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Nominal Total
          const Text(
            'Nominal Terdeteksi',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          if (hasAmount)
            Text(
              CurrencyFormatter.formatRupiah(_ocrResult.amount!),
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: AppColors.primaryAction,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            )
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Nominal belum terbaca — kursor akan otomatis diarahkan ke kolom nominal.',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFB45309),
                ),
              ),
            ),

          const SizedBox(height: 14),

          // Merchant / Tujuan
          const Text(
            'Merchant / Tujuan',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            hasMerchant ? _ocrResult.merchantOrNote! : 'Belum terdeteksi',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: hasMerchant ? AppColors.textPrimary : AppColors.textMuted,
            ),
          ),

          const SizedBox(height: 14),

          // Deteksi Akun
          const Text(
            'Petunjuk Akun Pembayaran',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.softContainer,
              borderRadius: BorderRadius.circular(100),
            ),
            child: Text(
              accountLabel,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.softContainerText,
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
              label: const Text('Lanjut ke Catat Transaksi'),
            ),
          ),
        ],
      ),
    );
  }
}
