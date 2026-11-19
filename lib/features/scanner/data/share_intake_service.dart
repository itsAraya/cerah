import 'dart:io' show File, Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../domain/receipt_ocr_parser.dart';

/// Callback ekstraksi teks dari path file gambar untuk mendukung dependency injection
/// pada unit test & widget test tanpa bergantung pada plugin native ML Kit di Desktop/VM test.
typedef ImageTextExtractor = Future<String> Function(String imagePath);

/// Exception khusus saat payload Share-to-Cerah gagal dibaca atau tidak valid.
class ShareIntakeException implements Exception {
  final String message;

  const ShareIntakeException(this.message);

  @override
  String toString() => message;
}

/// Representasi payload yang dibagikan dari aplikasi lain melalui Android `ACTION_SEND`.
class SharedPayload {
  final String type; // 'image' | 'text' | 'error'
  final String? imagePath;
  final String? text;
  final String? errorMessage;

  const SharedPayload({
    required this.type,
    this.imagePath,
    this.text,
    this.errorMessage,
  });

  const SharedPayload.image(String path)
      : type = 'image',
        imagePath = path,
        text = null,
        errorMessage = null;

  const SharedPayload.text(String sharedText)
      : type = 'text',
        imagePath = null,
        text = sharedText,
        errorMessage = null;

  const SharedPayload.error(String message)
      : type = 'error',
        imagePath = null,
        text = null,
        errorMessage = message;

  bool get isImage =>
      type == 'image' && imagePath != null && imagePath!.trim().isNotEmpty;

  bool get isText =>
      type == 'text' && text != null && text!.trim().isNotEmpty;

  bool get isError => type == 'error';

  factory SharedPayload.fromMap(Map<Object?, Object?> map) {
    final rawType = (map['type']?.toString() ?? '').trim().toLowerCase();
    final rawImagePath = map['imagePath']?.toString();
    final rawText = map['text']?.toString();
    final rawError = map['errorMessage']?.toString();

    return SharedPayload(
      type: rawType,
      imagePath: rawImagePath,
      text: rawText,
      errorMessage: rawError,
    );
  }
}

/// Service penerima Share Intent Android (`image/*` dan `text/plain`) dengan
/// pembersihan otomatis resource ML Kit & penghapusan file cache sementara di blok `finally`.
class ShareIntakeService {
  static const String channelName = 'com.cerah.app/share_intake';

  final bool? debugIsAndroidOverride;
  final MethodChannel _channel;
  final ImageTextExtractor? customImageTextExtractor;

  ShareIntakeService({
    this.debugIsAndroidOverride,
    MethodChannel? customChannel,
    this.customImageTextExtractor,
  }) : _channel = customChannel ?? const MethodChannel(channelName);

  bool get isAndroidPlatform =>
      debugIsAndroidOverride ?? (!kIsWeb && Platform.isAndroid);

  /// Mengambil payload Share Intent saat aplikasi dibuka dari keadaan tertutup (*Cold Start*).
  /// Pada platform non-Android (seperti Linux Desktop Preview), langsung mengembalikan `null`.
  Future<SharedPayload?> getInitialSharedPayload() async {
    if (!isAndroidPlatform) {
      return null;
    }

    try {
      final rawMap =
          await _channel.invokeMapMethod<Object?, Object?>('getInitialSharedPayload');
      if (rawMap == null || rawMap.isEmpty) {
        return null;
      }
      return SharedPayload.fromMap(rawMap);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return const SharedPayload.error(
        'Gagal membaca data struk yang dibagikan ke Cerah.',
      );
    }
  }

  /// Mendaftarkan listener untuk menerima payload Share Intent saat aplikasi
  /// sudah berjalan di background (*Warm Start* via `onNewIntent`).
  void listenForSharedPayloads(
    void Function(SharedPayload payload) onPayloadReceived,
  ) {
    if (!isAndroidPlatform) {
      return;
    }

    _channel.setMethodCallHandler((MethodCall call) async {
      if (call.method == 'onSharedPayloadReceived') {
        final args = call.arguments;
        if (args is Map<Object?, Object?> && args.isNotEmpty) {
          onPayloadReceived(SharedPayload.fromMap(args));
        }
      }
      return null;
    });
  }

  /// Melepas handler `MethodChannel` saat widget `HomeScreen` di-dispose.
  void clearListener() {
    if (!isAndroidPlatform) {
      return;
    }
    _channel.setMethodCallHandler(null);
  }

  /// Alias dari [clearListener] untuk konsistensi siklus hidup service.
  void dispose() => clearListener();

  /// Mengekstrak [ReceiptOcrResult] dari [SharedPayload] 100% di memori perangkat (RAM).
  ///
  /// - Jika [payload] bertipe `text`, langsung dijalankan `ReceiptOcrParser.parse` tanpa ML Kit.
  /// - Jika [payload] bertipe `image`, menjalankan OCR lalu di blok `finally` **wajib**
  ///   menutup `TextRecognizer.close()` dan **menghapus file sementara di `cacheDir`**.
  /// - Dilarang mencetak isi struk atau path URI ke terminal (`print`/`debugPrint`).
  Future<ReceiptOcrResult> processPayload(SharedPayload payload) async {
    if (payload.isError) {
      throw ShareIntakeException(
        payload.errorMessage?.trim().isNotEmpty == true
            ? payload.errorMessage!.trim()
            : 'Gagal memuat file struk yang dibagikan.',
      );
    }

    if (payload.isText) {
      return ReceiptOcrParser.parse(payload.text!);
    }

    if (payload.isImage) {
      final imagePath = payload.imagePath!.trim();
      try {
        final rawText = await _extractTextFromImageFile(imagePath);
        return ReceiptOcrParser.parse(rawText);
      } finally {
        _deleteTemporarySharedFile(imagePath);
      }
    }

    throw const ShareIntakeException(
      'Format data yang dibagikan tidak didukung.',
    );
  }

  Future<String> _extractTextFromImageFile(String imagePath) async {
    if (customImageTextExtractor != null) {
      return customImageTextExtractor!(imagePath);
    }

    if (!kIsWeb && Platform.isAndroid) {
      final inputImage = InputImage.fromFilePath(imagePath);
      final textRecognizer = TextRecognizer(
        script: TextRecognitionScript.latin,
      );
      try {
        final recognized = await textRecognizer.processImage(inputImage);
        return recognized.text;
      } finally {
        await textRecognizer.close();
      }
    }

    return '';
  }

  void _deleteTemporarySharedFile(String imagePath) {
    try {
      final file = File(imagePath);
      if (file.existsSync()) {
        file.deleteSync();
      }
    } catch (_) {
      // Abaikan kegagalan hapus file sementara tanpa mencetak log sensitif
    }
  }
}
