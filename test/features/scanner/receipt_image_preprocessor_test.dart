import 'dart:io';
import 'dart:typed_data';

import 'package:cerah/features/scanner/domain/receipt_image_preprocessor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  group('ReceiptImagePreprocessor — Pure Dart Isolate Pipeline', () {
    test(
      '1. Resize proporsional gambar > 1600px dan menerapkan grayscale + contrast + light sharpening (amount: 0.45)',
      () async {
        // Buat gambar sintetis 2000x1000 bernuansa struk thermal pudar
        final synthetic = img.Image(width: 2000, height: 1000);
        img.fill(synthetic, color: img.ColorRgb8(230, 232, 235));
        img.fillRect(
          synthetic,
          x1: 200,
          y1: 200,
          x2: 1800,
          y2: 260,
          color: img.ColorRgb8(120, 120, 125),
        );
        final rawPng = img.encodePng(synthetic);

        final result = await ReceiptImagePreprocessor.preprocessBytes(
          rawPng,
          maxDimension: 1600,
          enhanceThermal: true,
        );

        expect(result, isNotNull);
        expect(result!.wasEnhanced, isTrue);
        expect(result.width, equals(1600));
        expect(result.height, equals(800));
        expect(result.bytes, isNotEmpty);

        // Pastikan hasil PNG valid untuk di-decode ulang oleh mesin OCR
        final decodedOut = img.decodeImage(result.bytes);
        expect(decodedOut, isNotNull);
        expect(decodedOut!.width, equals(1600));
        expect(decodedOut.height, equals(800));
      },
    );

    test(
      '2. Gambar rusak atau bytes kosong ditangani aman dengan mengembalikan null tanpa crash',
      () async {
        expect(
          await ReceiptImagePreprocessor.preprocessBytes(Uint8List(0)),
          isNull,
        );
        expect(
          await ReceiptImagePreprocessor.preprocessBytes(
            Uint8List.fromList([0x00, 0x01, 0x02, 0xFF]),
          ),
          isNull,
        );
      },
    );

    test(
      '3. preprocessFileToTempCache menulis file cerah_ocr_prep_* dan safeDeleteTempFile menghapusnya secara bersih',
      () async {
        final tempDir =
            Directory.systemTemp.createTempSync('cerah_prep_test_');
        addTearDown(() {
          if (tempDir.existsSync()) {
            tempDir.deleteSync(recursive: true);
          }
        });

        final synthetic = img.Image(width: 400, height: 600);
        img.fill(synthetic, color: img.ColorRgb8(245, 245, 245));
        final sourceFile = File('${tempDir.path}/sample_receipt.png');
        sourceFile.writeAsBytesSync(img.encodePng(synthetic));

        final prepFile = await ReceiptImagePreprocessor.preprocessFileToTempCache(
          sourceFile.path,
          overrideTempDirectory: tempDir,
        );

        expect(prepFile, isNotNull);
        expect(prepFile!.existsSync(), isTrue);
        expect(
          prepFile.path,
          contains(ReceiptImagePreprocessor.tempFilePrefix),
        );

        ReceiptImagePreprocessor.safeDeleteTempFile(prepFile);
        expect(prepFile.existsSync(), isFalse);

        // Menghapus ulang file yang sudah hilang tidak boleh melempar error
        expect(
          () => ReceiptImagePreprocessor.safeDeleteTempFile(prepFile),
          returnsNormally,
        );
      },
    );
  });
}
