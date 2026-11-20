import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// Representasi baris teks terstruktur hasil mesin OCR lokal (independen dari
/// implementasi PaddleOCR ONNX maupun Google ML Kit).
class OcrTextLine {
  final String text;
  final Rect boundingBox;

  const OcrTextLine({
    required this.text,
    required this.boundingBox,
  });

  double get left => boundingBox.left;
  double get top => boundingBox.top;
  double get right => boundingBox.right;
  double get bottom => boundingBox.bottom;
  double get centerY => (boundingBox.top + boundingBox.bottom) / 2.0;
  double get height => (boundingBox.bottom - boundingBox.top).abs();
}

/// Kontrak abstrak mesin OCR 100% offline.
abstract class OcrEngine {
  String get engineName;

  /// Mengecek apakah mesin OCR siap digunakan di platform & perangkat saat ini.
  Future<bool> isAvailable();

  /// Mengekstrak daftar baris teks beserta kotak koordinat `boundingBox` dari [imagePath].
  Future<List<OcrTextLine>> recognizeLines(String imagePath);
}

/// Implementasi PaddleOCR (PP-OCRv4 Mobile ONNX) native Android via `MethodChannel`.
///
/// Seluruh panggilan dibungkus guard `if (!kIsWeb && Platform.isAndroid)`.
/// Apabila file model `ocr/det.onnx`, `ocr/rec.onnx`, dan `ocr/en_dict.txt`
/// belum dibundel di APK, [isAvailable] otomatis mengembalikan `false` tanpa crash.
class PaddleOnnxOcrEngine implements OcrEngine {
  static const String channelName = 'com.cerah.app/paddle_ocr';

  final bool? debugIsAndroidOverride;
  final MethodChannel _channel;

  PaddleOnnxOcrEngine({
    this.debugIsAndroidOverride,
    MethodChannel? customChannel,
  }) : _channel = customChannel ?? const MethodChannel(channelName);

  @override
  String get engineName => 'PaddleOCR-ONNX';

  bool get _isAndroidPlatform =>
      debugIsAndroidOverride ?? (!kIsWeb && Platform.isAndroid);

  @override
  Future<bool> isAvailable() async {
    if (!_isAndroidPlatform) {
      return false;
    }
    try {
      final available = await _channel.invokeMethod<bool>('isAvailable');
      return available ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<List<OcrTextLine>> recognizeLines(String imagePath) async {
    if (!_isAndroidPlatform) {
      return const [];
    }

    final rawList = await _channel.invokeListMethod<Object?>(
      'recognizeLines',
      <String, Object?>{'imagePath': imagePath},
    );
    if (rawList == null || rawList.isEmpty) {
      return const [];
    }

    final lines = <OcrTextLine>[];
    for (final entry in rawList) {
      if (entry is! Map<Object?, Object?>) continue;
      final text = entry['text']?.toString().trim() ?? '';
      if (text.isEmpty) continue;

      final left = (entry['left'] as num?)?.toDouble() ?? 0.0;
      final top = (entry['top'] as num?)?.toDouble() ?? 0.0;
      final right = (entry['right'] as num?)?.toDouble() ?? left;
      final bottom = (entry['bottom'] as num?)?.toDouble() ?? top;

      lines.add(
        OcrTextLine(
          text: text,
          boundingBox: Rect.fromLTRB(left, top, right, bottom),
        ),
      );
    }

    return lines;
  }
}

/// Implementasi Google ML Kit On-Device OCR (`google_mlkit_text_recognition`)
/// dengan penutupan resource `TextRecognizer.close()` wajib pada blok `finally`.
class MlKitOcrEngine implements OcrEngine {
  final bool? debugIsAndroidOverride;

  const MlKitOcrEngine({this.debugIsAndroidOverride});

  @override
  String get engineName => 'MLKit-OnDevice';

  bool get _isAndroidPlatform =>
      debugIsAndroidOverride ?? (!kIsWeb && Platform.isAndroid);

  @override
  Future<bool> isAvailable() async => _isAndroidPlatform;

  @override
  Future<List<OcrTextLine>> recognizeLines(String imagePath) async {
    if (!_isAndroidPlatform) {
      return const [];
    }

    final inputImage = InputImage.fromFilePath(imagePath);
    final textRecognizer = TextRecognizer(
      script: TextRecognitionScript.latin,
    );
    try {
      final recognized = await textRecognizer.processImage(inputImage);
      final lines = <OcrTextLine>[];
      for (final block in recognized.blocks) {
        for (final line in block.lines) {
          final trimmed = line.text.trim();
          if (trimmed.isEmpty) continue;
          lines.add(
            OcrTextLine(
              text: trimmed,
              boundingBox: line.boundingBox,
            ),
          );
        }
      }
      return lines;
    } finally {
      await textRecognizer.close();
    }
  }
}

/// Orkestrator mesin OCR dengan automatic fallback:
/// mencoba [primary] (misal `PaddleOnnxOcrEngine`) terlebih dahulu apabila tersedia,
/// dan otomatis beralih ke [fallback] (misal `MlKitOcrEngine`) jika inisialisasi/inferensi
/// gagal atau tidak menghasilkan baris teks.
class FallbackOcrEngine implements OcrEngine {
  final OcrEngine primary;
  final OcrEngine fallback;

  const FallbackOcrEngine({
    required this.primary,
    required this.fallback,
  });

  @override
  String get engineName => '${primary.engineName}->${fallback.engineName}';

  @override
  Future<bool> isAvailable() async {
    if (await primary.isAvailable()) {
      return true;
    }
    return fallback.isAvailable();
  }

  @override
  Future<List<OcrTextLine>> recognizeLines(String imagePath) async {
    try {
      if (await primary.isAvailable()) {
        final primaryLines = await primary.recognizeLines(imagePath);
        if (primaryLines.isNotEmpty) {
          return primaryLines;
        }
      }
    } catch (_) {
      // Fallback diam-diam ke mesin cadangan tanpa mencetak teks struk ke log
    }

    if (await fallback.isAvailable()) {
      return fallback.recognizeLines(imagePath);
    }
    return const [];
  }
}
