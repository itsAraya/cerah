import 'dart:io' show Directory, File, Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

typedef QrisImagePickerCallback = Future<Uint8List?> Function();
typedef QrisShareCallback = Future<void> Function(
  Uint8List bytes,
  String? caption,
);
typedef QrisDirectoryProvider = Future<Directory> Function();

/// Data gambar QRIS pribadi yang dipilih dan disimpan lokal oleh user.
class MyQrisImageData {
  final Uint8List bytes;
  final String localFilePath;

  const MyQrisImageData({
    required this.bytes,
    required this.localFilePath,
  });
}

/// Service 100% offline untuk mengelola gambar QRIS pribadi user ("QRIS Saya"):
/// - Tidak membundel gambar QRIS pribadi apa pun di dalam APK
/// - Memuat gambar lokal `my_qris_custom.png` dari `ApplicationDocumentsDirectory`
///   (mengembalikan `null` secara aman bila belum diunggah, file kosong `0` byte, atau rusak)
/// - Memilih & menyimpan gambar QRIS baru dari Galeri secara 100% lokal
/// - Menghapus gambar QRIS lokal dari perangkat
/// - Membagikan gambar QRIS (+ caption tagihan opsional) via `SharePlus`
/// - Menyimpan/Download PNG ke Galeri Android (`MediaStore` Scoped Storage) atau folder `Downloads` Linux Desktop
class MyQrisService {
  static const String customFileName = 'my_qris_custom.png';
  static const String mediaStoreChannelName = 'com.cerah.app/media_store';

  final bool? debugIsAndroidOverride;
  final MethodChannel _mediaStoreChannel;
  final QrisDirectoryProvider? customDocumentsDirProvider;
  final QrisDirectoryProvider? customDownloadsDirProvider;
  final QrisDirectoryProvider? customTempDirProvider;
  final QrisImagePickerCallback? customImagePicker;
  final QrisShareCallback? customShareHandler;

  MyQrisService({
    this.debugIsAndroidOverride,
    MethodChannel? customMediaStoreChannel,
    this.customDocumentsDirProvider,
    this.customDownloadsDirProvider,
    this.customTempDirProvider,
    this.customImagePicker,
    this.customShareHandler,
  }) : _mediaStoreChannel =
            customMediaStoreChannel ?? const MethodChannel(mediaStoreChannelName);

  bool get isAndroidPlatform =>
      debugIsAndroidOverride ?? (!kIsWeb && Platform.isAndroid);

  Future<Directory> _getDocumentsDirectory() async {
    if (customDocumentsDirProvider != null) {
      return customDocumentsDirProvider!();
    }
    return getApplicationDocumentsDirectory();
  }

  Future<Directory> _getTempDirectory() async {
    if (customTempDirProvider != null) {
      return customTempDirProvider!();
    }
    return getTemporaryDirectory();
  }

  Future<File> _getCustomQrisFile() async {
    final docsDir = await _getDocumentsDirectory();
    return File(p.join(docsDir.path, customFileName));
  }

  /// Memuat gambar QRIS lokal user (`my_qris_custom.png`).
  /// Mengembalikan `null` secara aman apabila belum ada file tersimpan,
  /// file berukuran `0` byte, atau gagal dibaca.
  Future<MyQrisImageData?> loadQrisImage() async {
    if (kIsWeb) {
      return null;
    }

    try {
      final customFile = await _getCustomQrisFile();
      if (!customFile.existsSync()) {
        return null;
      }
      final bytes = customFile.readAsBytesSync();
      if (bytes.isEmpty) {
        return null;
      }
      return MyQrisImageData(
        bytes: bytes,
        localFilePath: customFile.path,
      );
    } catch (_) {
      return null;
    }
  }

  /// Memilih gambar QRIS baru dari galeri dan menyimpannya 100% lokal di perangkat.
  /// Mengembalikan `null` jika user membatalkan pemilihan gambar.
  Future<MyQrisImageData?> pickAndSaveCustomQris() async {
    Uint8List? pickedBytes;

    if (customImagePicker != null) {
      pickedBytes = await customImagePicker!();
    } else {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: ImageSource.gallery);
      if (picked == null) {
        return null;
      }
      pickedBytes = await picked.readAsBytes();
    }

    if (pickedBytes == null || pickedBytes.isEmpty) {
      return null;
    }

    final customFile = await _getCustomQrisFile();
    customFile.parent.createSync(recursive: true);
    customFile.writeAsBytesSync(pickedBytes, flush: true);

    return MyQrisImageData(
      bytes: pickedBytes,
      localFilePath: customFile.path,
    );
  }

  /// Menghapus gambar QRIS lokal dari penyimpanan perangkat.
  Future<void> deleteCustomQris() async {
    if (kIsWeb) {
      return;
    }
    try {
      final customFile = await _getCustomQrisFile();
      if (customFile.existsSync()) {
        customFile.deleteSync();
      }
    } catch (_) {
      // Abaikan kegagalan hapus file lokal
    }
  }

  /// Membagikan gambar QRIS (beserta caption tagihan opsional) melalui Share Sheet sistem.
  Future<void> shareQris({
    MyQrisImageData? imageData,
    String? caption,
  }) async {
    final resolved = imageData ?? await loadQrisImage();
    if (resolved == null) {
      throw StateError('No QRIS image saved.');
    }

    if (customShareHandler != null) {
      await customShareHandler!(resolved.bytes, caption);
      return;
    }

    final tempDir = await _getTempDirectory();
    final shareFile = File(p.join(tempDir.path, 'cerah_my_qris.png'));
    await shareFile.writeAsBytes(resolved.bytes, flush: true);

    final trimmedCaption = caption?.trim();
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile(
            shareFile.path,
            mimeType: 'image/png',
            name: 'cerah_my_qris.png',
          ),
        ],
        text: (trimmedCaption != null && trimmedCaption.isNotEmpty)
            ? trimmedCaption
            : null,
      ),
    );
  }

  /// Menyimpan salinan PNG QRIS ke Galeri Android (`Pictures/Cerah` via MediaStore Scoped Storage)
  /// atau ke folder `Downloads` (fallback `Documents`) pada Linux Desktop.
  Future<String> downloadQris({MyQrisImageData? imageData}) async {
    final resolved = imageData ?? await loadQrisImage();
    if (resolved == null) {
      throw StateError('No QRIS image saved.');
    }

    final now = DateTime.now();
    final stamp =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}${now.second.toString().padLeft(2, '0')}';
    final fileName = 'Cerah_QRIS_$stamp.png';

    if (isAndroidPlatform) {
      final savedPath = await _mediaStoreChannel.invokeMethod<String>(
        'saveImageToGallery',
        <String, Object?>{
          'bytes': resolved.bytes,
          'fileName': fileName,
        },
      );
      if (savedPath == null || savedPath.isEmpty) {
        throw PlatformException(
          code: 'SAVE_FAILED',
          message: 'Gagal menyimpan gambar QRIS ke Galeri.',
        );
      }
      return savedPath;
    }

    final targetDir = await _resolveDesktopDownloadDirectory();
    targetDir.createSync(recursive: true);
    final outFile = File(p.join(targetDir.path, fileName));
    outFile.writeAsBytesSync(resolved.bytes, flush: true);
    return outFile.path;
  }

  Future<Directory> _resolveDesktopDownloadDirectory() async {
    if (customDownloadsDirProvider != null) {
      return customDownloadsDirProvider!();
    }
    try {
      final downloads = await getDownloadsDirectory();
      if (downloads != null) {
        return downloads;
      }
    } catch (_) {
      // Fallback ke direktori dokumen user
    }
    return _getDocumentsDirectory();
  }
}
