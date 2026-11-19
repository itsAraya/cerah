import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class CsvExportDeliveryResult {
  final String fileName;
  final String filePath;
  final bool sharedViaSheet;
  final String message;

  const CsvExportDeliveryResult({
    required this.fileName,
    required this.filePath,
    required this.sharedViaSheet,
    required this.message,
  });
}

class CsvFileExporter {
  const CsvFileExporter();

  /// Mengekspor atau membagikan file CSV lintas platform dengan guard `GEMINI.md`:
  /// - Android (`if (!kIsWeb && Platform.isAndroid)`): Tulis ke temporary directory lalu bagikan via `SharePlus`.
  /// - Linux Desktop (`!Platform.isAndroid`): Simpan langsung ke folder `Downloads` (fallback ke `ApplicationDocumentsDirectory`).
  Future<CsvExportDeliveryResult> exportCsvFile({
    required String fileName,
    required String csvContent,
  }) async {
    if (!kIsWeb && Platform.isAndroid) {
      final tempDir = await getTemporaryDirectory();
      final filePath = p.join(tempDir.path, fileName);
      final file = File(filePath);
      await file.writeAsString(csvContent, flush: true);

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'text/csv')],
          subject: fileName,
        ),
      );

      return CsvExportDeliveryResult(
        fileName: fileName,
        filePath: file.path,
        sharedViaSheet: true,
        message: 'File CSV siap dibagikan: $fileName',
      );
    }

    Directory? targetDir;
    try {
      targetDir = await getDownloadsDirectory();
    } catch (_) {
      targetDir = null;
    }

    if (targetDir == null || !await targetDir.exists()) {
      targetDir = await getApplicationDocumentsDirectory();
    }

    final filePath = p.join(targetDir.path, fileName);
    final file = File(filePath);
    await file.writeAsString(csvContent, flush: true);

    return CsvExportDeliveryResult(
      fileName: fileName,
      filePath: file.path,
      sharedViaSheet: false,
      message: 'CSV tersimpan di: ${file.path}',
    );
  }

  /// Menyalin teks CSV ke Clipboard perangkat agar siap ditempel langsung ke chat AI.
  Future<void> copyCsvToClipboard(String csvContent) async {
    await Clipboard.setData(ClipboardData(text: csvContent));
  }
}
