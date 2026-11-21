import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

/// Service lintas-platform untuk mengatur kecerahan layar jendela Android
/// secara temporer (misalnya maksimal `1.0` saat membuka **My QRIS**) dan
/// memulihkannya ke setelan asli/auto pengguna (`BRIGHTNESS_OVERRIDE_NONE`).
///
/// Seluruh pemanggilan `MethodChannel` dibungkus guard ketat
/// `if (!kIsWeb && Platform.isAndroid)` agar Linux Desktop dan `flutter test`
/// selalu aman tanpa `MissingPluginException`.
class ScreenBrightnessService {
  static const String channelName = 'com.cerah.app/screen_brightness';
  static const MethodChannel _defaultChannel = MethodChannel(channelName);

  final MethodChannel _channel;
  final bool? debugIsAndroidOverride;

  const ScreenBrightnessService({
    MethodChannel? channel,
    this.debugIsAndroidOverride,
  }) : _channel = channel ?? _defaultChannel;

  /// Menentukan apakah environment aktif berjalan di perangkat Android.
  bool get isAndroidPlatform {
    final override = debugIsAndroidOverride;
    if (override != null) {
      return override;
    }
    return !kIsWeb && Platform.isAndroid;
  }

  /// Mengatur kecerahan jendela aktif pada rentang `0.0`–`1.0`.
  Future<bool> setBrightness(double brightness) async {
    if (!isAndroidPlatform) {
      return false;
    }
    if (brightness.isNaN) {
      return false;
    }

    final clamped = brightness.clamp(0.0, 1.0).toDouble();
    try {
      final applied = await _channel.invokeMethod<bool>(
        'setBrightness',
        <String, Object>{'brightness': clamped},
      );
      return applied ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Menaikkan kecerahan jendela ke maksimal (`1.0`) agar QRIS mudah dipindai.
  Future<bool> boostForQris() => setBrightness(1.0);

  /// Mengembalikan kecerahan jendela ke setelan asli/auto sistem Android.
  Future<bool> restoreBrightness() async {
    if (!isAndroidPlatform) {
      return false;
    }
    try {
      final restored = await _channel.invokeMethod<bool>('resetBrightness');
      return restored ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }
}
