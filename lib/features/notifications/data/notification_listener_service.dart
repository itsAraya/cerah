import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

import '../domain/bank_notification_parser.dart';

/// Payload terstruktur hasil ketukan notifikasi lokal Cerah (tanpa teks mentah notifikasi).
class DetectedTransactionPayload {
  final int amount;
  final String? merchantOrNote;
  final String? accountId;
  final String type; // 'EXPENSE' | 'INCOME'

  const DetectedTransactionPayload({
    required this.amount,
    this.merchantOrNote,
    this.accountId,
    required this.type,
  });

  factory DetectedTransactionPayload.fromMap(Map<Object?, Object?> map) {
    final rawAmount = map['amount'];
    final int parsedAmount;
    if (rawAmount is int) {
      parsedAmount = rawAmount;
    } else if (rawAmount is num) {
      parsedAmount = rawAmount.toInt();
    } else {
      parsedAmount = int.tryParse(rawAmount?.toString() ?? '') ?? 0;
    }

    final rawMerchant = map['merchantOrNote']?.toString().trim();
    final rawAccountId = map['accountId']?.toString().trim();
    final rawType = map['type']?.toString().trim().toUpperCase();

    return DetectedTransactionPayload(
      amount: parsedAmount,
      merchantOrNote:
          (rawMerchant == null || rawMerchant.isEmpty) ? null : rawMerchant,
      accountId:
          (rawAccountId == null || rawAccountId.isEmpty) ? null : rawAccountId,
      type: rawType == 'INCOME' ? 'INCOME' : 'EXPENSE',
    );
  }

  bool get isValid => amount > 0;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DetectedTransactionPayload &&
          runtimeType == other.runtimeType &&
          amount == other.amount &&
          merchantOrNote == other.merchantOrNote &&
          accountId == other.accountId &&
          type == other.type;

  @override
  int get hashCode =>
      amount.hashCode ^
      merchantOrNote.hashCode ^
      accountId.hashCode ^
      type.hashCode;
}

/// Metadata aplikasi keuangan yang didukung pada daftar Whitelist.
class WhitelistedFinanceApp {
  final String packageName;
  final String displayName;
  final String? mappedAccountId;

  const WhitelistedFinanceApp({
    required this.packageName,
    required this.displayName,
    this.mappedAccountId,
  });
}

/// Daftar aplikasi keuangan bawaan yang dapat diaktifkan/nonaktifkan user di pengaturan.
const List<WhitelistedFinanceApp> kSupportedFinanceApps = [
  WhitelistedFinanceApp(
    packageName: 'com.jago.digitalBanking',
    displayName: 'Bank Jago',
    mappedAccountId: 'account_bank_jago',
  ),
  WhitelistedFinanceApp(
    packageName: 'com.gojek.app',
    displayName: 'GoPay / Gojek',
    mappedAccountId: 'account_gopay',
  ),
  WhitelistedFinanceApp(
    packageName: 'id.dana',
    displayName: 'DANA',
    mappedAccountId: 'account_dana',
  ),
  WhitelistedFinanceApp(
    packageName: 'com.shopee.id',
    displayName: 'Shopee / SPayLater',
    mappedAccountId: 'account_shopeepay',
  ),
  WhitelistedFinanceApp(
    packageName: 'id.co.bri.brimo',
    displayName: 'BRImo BRI',
    mappedAccountId: 'account_brimo',
  ),
  WhitelistedFinanceApp(
    packageName: 'com.grabtaxi.passenger',
    displayName: 'Grab',
    mappedAccountId: 'account_grab',
  ),
  WhitelistedFinanceApp(
    packageName: 'co.id.bankbsi.superapp',
    displayName: 'BYOND by BSI',
    mappedAccountId: 'account_bsi',
  ),
  WhitelistedFinanceApp(
    packageName: 'id.flip',
    displayName: 'Flip',
    mappedAccountId: 'account_flip',
  ),
];

/// Service jembatan Flutter <-> Android `CerahNotificationListener` melalui `MethodChannel`.
///
/// Seluruh pemanggilan channel wajib dibungkus kondisi `if (!kIsWeb && Platform.isAndroid)`
/// agar aplikasi tetap aman dijalankan pada Linux Desktop Preview.
class NotificationListenerService {
  static const String channelName = 'com.cerah.app/notification_listener';

  final bool? debugIsAndroidOverride;
  final MethodChannel _channel;

  NotificationListenerService({
    this.debugIsAndroidOverride,
    MethodChannel? customChannel,
  }) : _channel = customChannel ?? const MethodChannel(channelName);

  bool get isAndroidPlatform =>
      debugIsAndroidOverride ?? (!kIsWeb && Platform.isAndroid);

  /// Mengecek apakah user telah mengaktifkan Cerah di Pengaturan Akses Notifikasi Android.
  Future<bool> isNotificationAccessGranted() async {
    if (!isAndroidPlatform) {
      return false;
    }
    try {
      final granted =
          await _channel.invokeMethod<bool>('isNotificationAccessGranted');
      return granted ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Membuka halaman Pengaturan Akses Notifikasi sistem Android.
  Future<bool> openNotificationAccessSettings() async {
    if (!isAndroidPlatform) {
      return false;
    }
    try {
      final opened =
          await _channel.invokeMethod<bool>('openNotificationAccessSettings');
      return opened ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Mengecek izin `POST_NOTIFICATIONS` (Android 13+). Selalu `true` pada Android < 13.
  Future<bool> isPostNotificationGranted() async {
    if (!isAndroidPlatform) {
      return false;
    }
    try {
      final granted =
          await _channel.invokeMethod<bool>('isPostNotificationGranted');
      return granted ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Meminta izin runtime `POST_NOTIFICATIONS` pada Android 13+.
  Future<bool> requestPostNotificationPermission() async {
    if (!isAndroidPlatform) {
      return false;
    }
    try {
      final granted = await _channel
          .invokeMethod<bool>('requestPostNotificationPermission');
      return granted ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Membuka pengaturan pengecualian penghemat baterai OS Android tanpa meminta
  /// izin `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`.
  Future<bool> openBatteryOptimizationSettings() async {
    if (!isAndroidPlatform) {
      return false;
    }
    try {
      final opened =
          await _channel.invokeMethod<bool>('openBatteryOptimizationSettings');
      return opened ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Membuka halaman pengaturan Mulai Otomatis (Autostart) bawaan OEM
  /// (Xiaomi/HyperOS, ColorOS/Oppo, Vivo, Samsung, dst.) dengan fallback aman
  /// ke halaman Detail Aplikasi Android.
  Future<bool> openAutostartSettings() async {
    if (!isAndroidPlatform) {
      return false;
    }
    try {
      final opened =
          await _channel.invokeMethod<bool>('openAutostartSettings');
      return opened ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Memaksa Android `NotificationManagerService` menyambung ulang
  /// `CerahNotificationListener` secara instan melalui `requestRebind` +
  /// toggle state komponen (`DISABLED` -> `ENABLED` dengan `DONT_KILL_APP`)
  /// tanpa mencabut izin dan tanpa dialog tunggu 10 detik Xiaomi/HyperOS.
  Future<bool> forceRebindListenerService() async {
    if (!isAndroidPlatform) {
      return false;
    }
    try {
      final reconnected =
          await _channel.invokeMethod<bool>('forceRebindListenerService');
      return reconnected ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Mengambil daftar package name yang diizinkan di whitelist listener Android.
  Future<List<String>> getWhitelistedPackages() async {
    if (!isAndroidPlatform) {
      return BankNotificationParser.defaultWhitelistedPackages.toList();
    }
    try {
      final rawList =
          await _channel.invokeListMethod<String>('getWhitelistedPackages');
      return rawList ??
          BankNotificationParser.defaultWhitelistedPackages.toList();
    } on MissingPluginException {
      return BankNotificationParser.defaultWhitelistedPackages.toList();
    } on PlatformException {
      return BankNotificationParser.defaultWhitelistedPackages.toList();
    }
  }

  /// Menyimpan daftar whitelist aktif ke `SharedPreferences` Android.
  Future<bool> setWhitelistedPackages(List<String> packages) async {
    if (!isAndroidPlatform) {
      return false;
    }
    try {
      final saved = await _channel.invokeMethod<bool>(
        'setWhitelistedPackages',
        <String, Object?>{'packages': packages},
      );
      return saved ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Menyinkronkan preferensi bahasa aktif (`id` / `en`) ke `SharedPreferences`
  /// native `CerahNotificationListener` agar judul, isi, dan nama channel notifikasi
  /// lokal Android selalu sesuai bahasa aplikasi (tanpa menyimpan konten sensitif).
  Future<bool> setNotificationLocale(String localeCode) async {
    if (!isAndroidPlatform) {
      return false;
    }
    final normalized =
        localeCode.trim().toLowerCase().startsWith('en') ? 'en' : 'id';
    try {
      final synced = await _channel.invokeMethod<bool>(
        'setNotificationLocale',
        <String, Object?>{'localeCode': normalized},
      );
      return synced ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Mengecek apakah service native `CerahNotificationListener` sedang terhubung di RAM
  /// (`onListenerConnected`). Jika izin akses notifikasi sudah aktif tetapi service
  /// belum terhubung (misal di Xiaomi MIUI/HyperOS), sisi native otomatis meminta `requestRebind`.
  Future<bool> isListenerServiceConnected() async {
    if (!isAndroidPlatform) {
      return false;
    }
    try {
      final connected =
          await _channel.invokeMethod<bool>('isListenerServiceConnected');
      return connected ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Mengirim 1 notifikasi lokal uji statis ke channel `cerah_tx_detection_v2`
  /// (melewati cache deduplikasi 10 detik) untuk memverifikasi izin & alur ketuk-untuk-catat.
  /// Mengembalikan `false` jika izin `POST_NOTIFICATIONS` belum diberikan.
  Future<bool> sendTestDetectionNotification() async {
    if (!isAndroidPlatform) {
      return false;
    }
    try {
      final sent =
          await _channel.invokeMethod<bool>('sendTestDetectionNotification');
      return sent ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Mengambil transaksi terdeteksi saat aplikasi dibuka lewat ketukan notifikasi (*Cold Start*).
  Future<DetectedTransactionPayload?> getInitialDetectedTransaction() async {
    if (!isAndroidPlatform) {
      return null;
    }
    try {
      final rawMap = await _channel
          .invokeMapMethod<Object?, Object?>('getInitialDetectedTransaction');
      if (rawMap == null || rawMap.isEmpty) {
        return null;
      }
      final payload = DetectedTransactionPayload.fromMap(rawMap);
      return payload.isValid ? payload : null;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Mendaftarkan listener *Warm Start* ketika user mengetuk notifikasi lokal Cerah.
  void listenForDetectedTransactions(
    void Function(DetectedTransactionPayload payload) onTransactionTapped,
  ) {
    if (!isAndroidPlatform) {
      return;
    }

    _channel.setMethodCallHandler((MethodCall call) async {
      if (call.method == 'onDetectedTransactionTapped') {
        final args = call.arguments;
        if (args is Map<Object?, Object?> && args.isNotEmpty) {
          final payload = DetectedTransactionPayload.fromMap(args);
          if (payload.isValid) {
            onTransactionTapped(payload);
          }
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

  /// Alias [clearListener] untuk konsistensi siklus hidup service.
  void dispose() => clearListener();
}
