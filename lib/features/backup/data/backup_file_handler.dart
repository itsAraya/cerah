import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

enum BackupExportStatus {
  success,
  cancelled,
}

class BackupExportResult {
  final BackupExportStatus status;
  final String? fileName;
  final String? filePath;
  final bool sharedViaSheet;

  const BackupExportResult({
    required this.status,
    this.fileName,
    this.filePath,
    this.sharedViaSheet = false,
  });

  const BackupExportResult.cancelled()
      : status = BackupExportStatus.cancelled,
        fileName = null,
        filePath = null,
        sharedViaSheet = false;

  bool get isCancelled => status == BackupExportStatus.cancelled;
  bool get isSuccess => status == BackupExportStatus.success;
}

class BackupPickedFile {
  final String fileName;
  final String content;

  const BackupPickedFile({
    required this.fileName,
    required this.content,
  });
}

enum BackupFileReadErrorCode {
  fileTooLarge,
  invalidEncoding,
  readFailed,
}

class BackupFileReadException implements Exception {
  final BackupFileReadErrorCode code;
  final String detail;

  const BackupFileReadException(this.code, this.detail);

  @override
  String toString() => 'BackupFileReadException($code: $detail)';
}

class BackupFileHandler {
  static const int maxBackupFileBytes = 20 * 1024 * 1024; // 20 MB
  static const String _tempBackupPrefix = 'cerah_backup_';
  static const String _jsonExtension = '.json';

  static const XTypeGroup _jsonTypeGroup = XTypeGroup(
    label: 'Cerah JSON Backup',
    extensions: <String>['json'],
    mimeTypes: <String>[
      'application/json',
      'text/plain',
      'application/octet-stream',
    ],
  );

  const BackupFileHandler();

  bool get isAndroidPlatform => !kIsWeb && Platform.isAndroid;

  /// Memastikan path file di Desktop selalu berakhiran `.json`.
  static String ensureJsonExtension(String path) {
    final trimmed = path.trim();
    if (trimmed.toLowerCase().endsWith(_jsonExtension)) {
      return trimmed;
    }
    return '$trimmed$_jsonExtension';
  }

  /// Membaca `XFile` dengan proteksi ukuran file (<= 20 MB) dan proteksi
  /// encoding non-UTF8 / file biner agar tidak freeze atau crash.
  static Future<BackupPickedFile> readXFileSafely(
    XFile file, {
    int maxBytes = maxBackupFileBytes,
  }) async {
    try {
      final length = await file.length();
      if (length > maxBytes) {
        throw BackupFileReadException(
          BackupFileReadErrorCode.fileTooLarge,
          'File size ($length bytes) exceeds maximum allowed ($maxBytes bytes).',
        );
      }
      final content = await file.readAsString();
      return BackupPickedFile(
        fileName: file.name,
        content: content,
      );
    } on BackupFileReadException {
      rethrow;
    } on FormatException catch (e) {
      throw BackupFileReadException(
        BackupFileReadErrorCode.invalidEncoding,
        'File is not valid UTF-8 text: ${e.message}',
      );
    } on FileSystemException catch (e) {
      throw BackupFileReadException(
        BackupFileReadErrorCode.readFailed,
        'Unable to read file: ${e.message}',
      );
    } on PlatformException catch (e) {
      throw BackupFileReadException(
        BackupFileReadErrorCode.readFailed,
        'Platform error reading file: ${e.message ?? e.code}',
      );
    }
  }

  /// Mengekspor JSON backup lintas platform:
  /// - Android (`if (!kIsWeb && Platform.isAndroid)`): bersihkan file temporer
  ///   `cerah_backup_*.json` lama, tulis file baru ke `getTemporaryDirectory()`,
  ///   lalu bagikan via `SharePlus` tanpa menghapus file baru tersebut.
  /// - Desktop: buka dialog simpan native (`getSaveLocation`) dengan auto-suffix
  ///   `.json`, atau fallback ke folder `Downloads`/`Documents` bila dialog tidak tersedia.
  Future<BackupExportResult> exportBackupFile({
    required String fileName,
    required String jsonContent,
  }) async {
    final normalizedName = ensureJsonExtension(fileName);

    if (!kIsWeb && Platform.isAndroid) {
      final tempDir = await getTemporaryDirectory();
      await cleanupOldTempBackups(tempDir);

      final filePath = p.join(tempDir.path, normalizedName);
      final file = File(filePath);
      await file.writeAsString(jsonContent, flush: true);

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/json')],
          subject: normalizedName,
        ),
      );

      return BackupExportResult(
        status: BackupExportStatus.success,
        fileName: normalizedName,
        filePath: file.path,
        sharedViaSheet: true,
      );
    }

    try {
      final location = await getSaveLocation(
        suggestedName: normalizedName,
        acceptedTypeGroups: const <XTypeGroup>[_jsonTypeGroup],
      );
      if (location == null) {
        return const BackupExportResult.cancelled();
      }

      final savePath = ensureJsonExtension(location.path);
      final file = File(savePath);
      await file.writeAsString(jsonContent, flush: true);

      return BackupExportResult(
        status: BackupExportStatus.success,
        fileName: p.basename(savePath),
        filePath: savePath,
        sharedViaSheet: false,
      );
    } on UnimplementedError {
      return _saveToDesktopFallbackDirectory(
        fileName: normalizedName,
        jsonContent: jsonContent,
      );
    } on MissingPluginException {
      return _saveToDesktopFallbackDirectory(
        fileName: normalizedName,
        jsonContent: jsonContent,
      );
    }
  }

  /// Memilih file `.json` dari penyimpanan perangkat (Android SAF & Linux GTK).
  /// Mengembalikan `null` bila pengguna membatalkan pemilihan file.
  Future<BackupPickedFile?> pickBackupJsonFile() async {
    final XFile? file;
    try {
      file = await openFile(
        acceptedTypeGroups: const <XTypeGroup>[_jsonTypeGroup],
      );
    } on PlatformException catch (e) {
      throw BackupFileReadException(
        BackupFileReadErrorCode.readFailed,
        'Unable to open file picker: ${e.message ?? e.code}',
      );
    }

    if (file == null) return null;
    return readXFileSafely(file);
  }

  /// Membersihkan file `cerah_backup_*.json` lama di direktori temporer.
  @visibleForTesting
  static Future<void> cleanupOldTempBackups(Directory tempDir) async {
    try {
      if (!await tempDir.exists()) return;
      await for (final entity in tempDir.list(followLinks: false)) {
        if (entity is File) {
          final name = p.basename(entity.path);
          if (name.startsWith(_tempBackupPrefix) &&
              name.toLowerCase().endsWith(_jsonExtension)) {
            try {
              await entity.delete();
            } catch (_) {
              // Abaikan jika file sedang dipakai proses lain.
            }
          }
        }
      }
    } catch (_) {
      // Pembersihan cache tidak boleh menggagalkan proses ekspor baru.
    }
  }

  Future<BackupExportResult> _saveToDesktopFallbackDirectory({
    required String fileName,
    required String jsonContent,
  }) async {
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
    await file.writeAsString(jsonContent, flush: true);

    return BackupExportResult(
      status: BackupExportStatus.success,
      fileName: fileName,
      filePath: file.path,
      sharedViaSheet: false,
    );
  }
}
