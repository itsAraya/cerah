import 'dart:io' show Platform;
import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// Representasi baris teks terstruktur hasil mesin OCR lokal.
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
/// mencoba [primary] terlebih dahulu apabila tersedia, dan otomatis beralih ke
/// [fallback] jika inisialisasi/inferensi gagal atau tidak menghasilkan baris teks.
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
