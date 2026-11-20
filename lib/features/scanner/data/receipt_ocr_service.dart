import 'dart:io' show File, Platform;
import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../domain/receipt_image_preprocessor.dart';
import '../domain/receipt_ocr_parser.dart';
import 'ocr_engine.dart';

/// Callback opsional untuk injeksi tahap pre-processing pada pengujian unit.
typedef ReceiptTempFilePreprocessor = Future<File?> Function(
  String sourceImagePath,
);

/// Representasi kotak koordinat satu baris teks hasil OCR untuk rekonstruksi
/// baris visual secara spasial (*Pure Dart*, mudah diuji di unit test).
///
/// Catatan: Nilai koordinat `double` di sini murni untuk geometri piksel kotak
/// teks OCR — **bukan** untuk nominal mata uang (yang selalu bertipe `int`).
class OcrTextLineBox {
  final String text;
  final double left;
  final double top;
  final double right;
  final double bottom;

  const OcrTextLineBox({
    required this.text,
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  double get centerY => (top + bottom) / 2.0;

  double get height => (bottom - top).abs();

  OcrTextLine toOcrTextLine() => OcrTextLine(
        text: text,
        boundingBox: Rect.fromLTRB(left, top, right, bottom),
      );
}

/// Service OCR on-device dengan:
/// 1. Pre-processing gambar thermal/dot-matrix di background isolate (`compute`)
/// 2. Abstraksi `OcrEngine` (PaddleOCR ONNX -> automatic fallback ML Kit)
/// 3. Strategi Dual-Pass (Pass 1 gambar hasil pre-processing; jika skor < 4, Pass 2 gambar asli)
/// 4. Spatial Row-Aware Reconstruction berbasis `boundingBox`
/// 5. Auto-cleanup file temporer di blok `finally` & nol logging teks mentah.
class ReceiptOcrService {
  const ReceiptOcrService._();

  static const int maxCompletenessScore = 4;

  static OcrEngine createDefaultEngine() {
    return FallbackOcrEngine(
      primary: PaddleOnnxOcrEngine(),
      fallback: const MlKitOcrEngine(),
    );
  }

  /// Menghitung skor kelengkapan hasil ekstraksi struk (maksimal 4):
  /// - `+2`: nominal valid ditemukan (`amount > 0`)
  /// - `+1`: nama merchant / tujuan ditemukan
  /// - `+1`: petunjuk sumber pembayaran / akun terdeteksi
  static int scoreCompleteness(ReceiptOcrResult result) {
    var score = 0;
    if (result.hasAmount) score += 2;
    if (result.hasMerchant) score += 1;
    if (result.detectedPaymentSource != null &&
        result.detectedPaymentSource!.trim().isNotEmpty) {
      score += 1;
    }
    return score;
  }

  /// Mengelompokkan daftar [OcrTextLine] menjadi baris visual utuh berdasarkan
  /// toleransi vertikal `<= 0.6 * averageLineHeight`, lalu mengurutkan dari kiri ke kanan (`left`).
  static String reconstructVisualRowsFromLines(List<OcrTextLine> lines) {
    final validLines = lines
        .where((line) => line.text.trim().isNotEmpty)
        .toList(growable: false);

    if (validLines.isEmpty) {
      return '';
    }

    var totalHeight = 0.0;
    var heightCount = 0;
    for (final line in validLines) {
      if (line.height > 0) {
        totalHeight += line.height;
        heightCount++;
      }
    }
    final averageLineHeight = heightCount > 0 ? totalHeight / heightCount : 20.0;
    final yTolerance = averageLineHeight * 0.6;

    final sortedByY = List<OcrTextLine>.from(validLines)
      ..sort((a, b) {
        final cmpY = a.centerY.compareTo(b.centerY);
        if (cmpY != 0) return cmpY;
        return a.left.compareTo(b.left);
      });

    final rows = <_VisualRow>[];

    for (final line in sortedByY) {
      if (rows.isEmpty) {
        rows.add(_VisualRow(line));
        continue;
      }

      final currentRow = rows.last;
      if ((line.centerY - currentRow.averageCenterY).abs() <= yTolerance) {
        currentRow.add(line);
      } else {
        rows.add(_VisualRow(line));
      }
    }

    final buffer = StringBuffer();
    for (var i = 0; i < rows.length; i++) {
      final rowItems = List<OcrTextLine>.from(rows[i].items)
        ..sort((a, b) => a.left.compareTo(b.left));
      final rowText = rowItems
          .map((item) => item.text.trim())
          .where((text) => text.isNotEmpty)
          .join(' ');
      if (rowText.isNotEmpty) {
        if (buffer.isNotEmpty) {
          buffer.writeln();
        }
        buffer.write(rowText);
      }
    }

    return buffer.toString();
  }

  /// Helper kompatibilitas untuk daftar [OcrTextLineBox].
  static String reconstructVisualRows(List<OcrTextLineBox> lines) {
    return reconstructVisualRowsFromLines(
      lines.map((box) => box.toOcrTextLine()).toList(growable: false),
    );
  }

  /// Mengekstrak teks baris visual dari [RecognizedText] ML Kit.
  static String reconstructFromRecognizedText(RecognizedText recognizedText) {
    final lines = <OcrTextLine>[];
    for (final block in recognizedText.blocks) {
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

    if (lines.isEmpty) {
      return recognizedText.text;
    }

    return reconstructVisualRowsFromLines(lines);
  }

  /// Menjalankan strategi **Dual-Pass OCR** + parsing `ReceiptOcrParser`:
  /// - **Pass 1:** Menjalankan OCR pada gambar hasil pre-processing (`ReceiptImagePreprocessor`).
  /// - **Pass 2:** Apabila skor kelengkapan Pass 1 `< 4` (atau pre-processing gagal),
  ///   menjalankan OCR pada gambar asli lalu memilih hasil dengan skor tertinggi
  ///   (tie-break mengutamakan Pass 1).
  /// - **Cleanup:** File temporer `cerah_ocr_prep_*` selalu dihapus pada blok `finally`.
  static Future<ReceiptOcrResult> recognizeAndParseImageFile(
    String imagePath, {
    OcrEngine? engine,
    ReceiptTempFilePreprocessor? customPreprocessor,
  }) async {
    final activeEngine = engine ?? createDefaultEngine();
    if (!await activeEngine.isAvailable()) {
      return const ReceiptOcrResult();
    }

    File? preprocessedTempFile;
    try {
      ReceiptOcrResult? pass1Result;
      var pass1Score = -1;

      // Pass 1: Enhanced / Preprocessed Image
      preprocessedTempFile = customPreprocessor != null
          ? await customPreprocessor(imagePath)
          : await ReceiptImagePreprocessor.preprocessFileToTempCache(imagePath);

      if (preprocessedTempFile != null) {
        try {
          final pass1Lines =
              await activeEngine.recognizeLines(preprocessedTempFile.path);
          final pass1Text = reconstructVisualRowsFromLines(pass1Lines);
          pass1Result = ReceiptOcrParser.parse(pass1Text);
          pass1Score = scoreCompleteness(pass1Result);
        } catch (_) {
          pass1Result = null;
          pass1Score = -1;
        }
      }

      // Jika Pass 1 sudah mencapai skor penuh (4/4), langsung kembalikan tanpa Pass 2
      if (pass1Result != null && pass1Score >= maxCompletenessScore) {
        return pass1Result;
      }

      // Pass 2: Original Image (dijalankan ketika skor Pass 1 < 4)
      ReceiptOcrResult? pass2Result;
      var pass2Score = -1;
      try {
        final pass2Lines = await activeEngine.recognizeLines(imagePath);
        final pass2Text = reconstructVisualRowsFromLines(pass2Lines);
        pass2Result = ReceiptOcrParser.parse(pass2Text);
        pass2Score = scoreCompleteness(pass2Result);
      } catch (_) {
        pass2Result = null;
        pass2Score = -1;
      }

      if (pass1Result == null && pass2Result == null) {
        return const ReceiptOcrResult();
      }
      if (pass1Result == null) {
        return pass2Result!;
      }
      if (pass2Result == null) {
        return pass1Result;
      }

      // Pilih skor kelengkapan tertinggi; jika seri (tie), utamakan Pass 1 (enhanced)
      return pass2Score > pass1Score ? pass2Result : pass1Result;
    } finally {
      ReceiptImagePreprocessor.safeDeleteTempFile(preprocessedTempFile);
    }
  }

  /// Menjalankan OCR satu pass pada [imagePath] (khusus Android) dan mengembalikan
  /// teks hasil rekonstruksi baris visual spasial.
  static Future<String> recognizeImageFile(
    String imagePath, {
    OcrEngine? engine,
  }) async {
    if (engine == null && (kIsWeb || !Platform.isAndroid)) {
      return '';
    }
    final activeEngine = engine ?? createDefaultEngine();
    final lines = await activeEngine.recognizeLines(imagePath);
    return reconstructVisualRowsFromLines(lines);
  }
}

class _VisualRow {
  final List<OcrTextLine> items = <OcrTextLine>[];
  double _sumCenterY = 0.0;

  _VisualRow(OcrTextLine initial) {
    add(initial);
  }

  double get averageCenterY => _sumCenterY / items.length;

  void add(OcrTextLine item) {
    items.add(item);
    _sumCenterY += item.centerY;
  }
}
