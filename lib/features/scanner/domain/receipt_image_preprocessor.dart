import 'dart:io' show Directory, File;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Parameter input untuk worker top-level pre-processing gambar struk pada isolate.
class PreprocessReceiptRequest {
  final Uint8List bytes;
  final int maxDimension;
  final bool enhanceThermal;

  const PreprocessReceiptRequest({
    required this.bytes,
    this.maxDimension = 1600,
    this.enhanceThermal = true,
  });
}

/// Hasil pre-processing gambar struk siap OCR.
class PreprocessReceiptResult {
  final Uint8List bytes;
  final int width;
  final int height;
  final bool wasEnhanced;

  const PreprocessReceiptResult({
    required this.bytes,
    required this.width,
    required this.height,
    required this.wasEnhanced,
  });
}

/// Top-level worker function untuk `compute(...)` agar aman pada release build Flutter.
///
/// Melakukan:
/// 1. `bakeOrientation` (perbaikan rotasi EXIF kamera HP)
/// 2. Resize proporsional jika sisi terpanjang > [request.maxDimension] (default 1600px)
/// 3. Enhancement struk thermal/dot-matrix: grayscale + contrast stretch + light sharpening (`amount: 0.45`)
/// 4. Fast PNG encode (`level: 1`) agar tetap cepat (<300ms) di perangkat fisik.
PreprocessReceiptResult? preprocessReceiptIsolateWorker(
  PreprocessReceiptRequest request,
) {
  if (request.bytes.isEmpty) {
    return null;
  }

  final decoded = img.decodeImage(request.bytes);
  if (decoded == null) {
    return null;
  }

  // 1. Perbaiki rotasi EXIF kamera
  var working = img.bakeOrientation(decoded);

  // 2. Resize proporsional jika melebihi batas dimensi maksimum
  final maxDim = request.maxDimension;
  if (maxDim > 0 && (working.width > maxDim || working.height > maxDim)) {
    if (working.width >= working.height) {
      working = img.copyResize(
        working,
        width: maxDim,
        interpolation: img.Interpolation.linear,
      );
    } else {
      working = img.copyResize(
        working,
        height: maxDim,
        interpolation: img.Interpolation.linear,
      );
    }
  }

  // 3. Mode enhancement struk kasir thermal / dot-matrix
  if (request.enhanceThermal) {
    working = img.grayscale(working);
    working = img.normalize(working, min: 0, max: 255);
    working = img.contrast(working, contrast: 130);
    // Light sharpening dengan blending moderat (amount: 0.45) agar lipatan struk
    // kusut tidak berubah menjadi noise berlebihan, sambil menjaga stroke angka 0 tajam.
    working = img.convolution(
      working,
      filter: const [
        0, -1, 0,
        -1, 5, -1,
        0, -1, 0,
      ],
      amount: 0.45,
    );
  }

  final encoded = img.encodePng(working, level: 1);
  return PreprocessReceiptResult(
    bytes: encoded,
    width: working.width,
    height: working.height,
    wasEnhanced: request.enhanceThermal,
  );
}

/// Pipeline pre-processing gambar struk 100% Pure Dart (bebas OpenCV/C++),
/// berjalan di background isolate (`compute`) dengan pembersihan cache aman.
class ReceiptImagePreprocessor {
  const ReceiptImagePreprocessor._();

  static const String tempFilePrefix = 'cerah_ocr_prep_';

  /// Memproses raw bytes gambar di background isolate (`compute`).
  /// Mengembalikan `null` secara aman apabila gambar rusak / gagal di-decode.
  static Future<PreprocessReceiptResult?> preprocessBytes(
    Uint8List rawBytes, {
    int maxDimension = 1600,
    bool enhanceThermal = true,
  }) async {
    if (rawBytes.isEmpty) {
      return null;
    }

    try {
      return await compute<PreprocessReceiptRequest, PreprocessReceiptResult?>(
        preprocessReceiptIsolateWorker,
        PreprocessReceiptRequest(
          bytes: rawBytes,
          maxDimension: maxDimension,
          enhanceThermal: enhanceThermal,
        ),
      );
    } catch (_) {
      return null;
    }
  }

  /// Membaca file gambar sumber, menjalankan pre-processing di isolate, dan
  /// menulis hasil ke file temporer `cerah_ocr_prep_*.png` di direktori cache.
  ///
  /// Pemanggil WAJIB menghapus file yang dikembalikan pada blok `finally`
  /// menggunakan [safeDeleteTempFile]. Mengembalikan `null` jika decode gagal.
  static Future<File?> preprocessFileToTempCache(
    String sourceImagePath, {
    int maxDimension = 1600,
    bool enhanceThermal = true,
    Directory? overrideTempDirectory,
  }) async {
    try {
      final sourceFile = File(sourceImagePath);
      if (!sourceFile.existsSync()) {
        return null;
      }

      final rawBytes = sourceFile.readAsBytesSync();
      if (rawBytes.isEmpty) {
        return null;
      }

      final processed = await preprocessBytes(
        rawBytes,
        maxDimension: maxDimension,
        enhanceThermal: enhanceThermal,
      );
      if (processed == null || processed.bytes.isEmpty) {
        return null;
      }

      final tempDir = overrideTempDirectory ?? await getTemporaryDirectory();
      tempDir.createSync(recursive: true);

      final stamp = DateTime.now().microsecondsSinceEpoch;
      final outFile = File(p.join(tempDir.path, '$tempFilePrefix$stamp.png'));
      outFile.writeAsBytesSync(processed.bytes, flush: true);
      return outFile;
    } catch (_) {
      return null;
    }
  }

  /// Menghapus file temporer pre-processing secara aman di dalam `try/catch`
  /// tanpa mencetak log sensitif.
  static void safeDeleteTempFile(File? file) {
    if (file == null) return;
    try {
      if (file.existsSync()) {
        file.deleteSync();
      }
    } catch (_) {
      // Abaikan kegagalan hapus file temporer tanpa logging
    }
  }
}
