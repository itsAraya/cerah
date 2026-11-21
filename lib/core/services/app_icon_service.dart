import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/finance_providers.dart';

/// Service lintas-platform untuk menyinkronkan ikon launcher APK Android
/// (Matahari <-> Bulan) mengikuti tema efektif aplikasi Cerah.
///
/// Seluruh panggilan `MethodChannel` dibungkus guard `if (!kIsWeb && Platform.isAndroid)`
/// sehingga Linux Desktop dan `flutter test` selalu aman tanpa `MissingPluginException`.
class AppIconService {
  static const String channelName = 'com.cerah.app/app_icon';
  static const MethodChannel _defaultChannel = MethodChannel(channelName);

  final MethodChannel _channel;
  final bool? debugIsAndroidOverride;

  bool? _lastSyncedIsDark;

  AppIconService({
    MethodChannel? channel,
    this.debugIsAndroidOverride,
  }) : _channel = channel ?? _defaultChannel;

  /// Menentukan apakah environment aktif berjalan di Android.
  bool get isAndroidPlatform {
    final override = debugIsAndroidOverride;
    if (override != null) {
      return override;
    }
    return !kIsWeb && Platform.isAndroid;
  }

  /// Status tema terakhir yang berhasil dikirim ke native Android (`null` jika belum pernah).
  bool? get lastSyncedIsDark => _lastSyncedIsDark;

  /// Mengantrekan sinkronisasi ikon launcher native (`MainActivityLight` <-> `MainActivityDark`).
  ///
  /// Mengembalikan `true` jika perintah baru berhasil dikirim ke channel Android,
  /// atau `false` jika di-skip karena bukan Android, terdeduplikasi, atau gagal aman.
  Future<bool> syncLauncherIcon({required bool isDark}) async {
    if (!isAndroidPlatform) {
      return false;
    }
    if (_lastSyncedIsDark == isDark) {
      return false;
    }

    try {
      final synced = await _channel.invokeMethod<bool>(
        'syncLauncherIcon',
        <String, Object>{'isDark': isDark},
      );
      if (synced ?? true) {
        _lastSyncedIsDark = isDark;
        return true;
      }
      return false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Mengatur ulang cache deduplikasi (berguna untuk pengujian).
  void resetSyncState() {
    _lastSyncedIsDark = null;
  }
}

/// Widget sinkronisasi reaktif yang mengamati brightness efektif `Theme.of(context)`
/// (mencakup tap logo `CerahLogoThemeSwitch`, pilihan manual di `CycleSettingsScreen`,
/// dan perubahan tema OS saat `ThemeMode.system`).
///
/// Side-effect dijadwalkan aman melalui `addPostFrameCallback` hanya ketika
/// brightness efektif benar-benar berubah, bukan di dalam `build()`.
class AppIconThemeSynchronizer extends ConsumerStatefulWidget {
  final Widget child;

  const AppIconThemeSynchronizer({
    super.key,
    required this.child,
  });

  @override
  ConsumerState<AppIconThemeSynchronizer> createState() =>
      _AppIconThemeSynchronizerState();
}

class _AppIconThemeSynchronizerState
    extends ConsumerState<AppIconThemeSynchronizer> {
  bool? _lastScheduledIsDark;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (_lastScheduledIsDark == isDark) {
      return;
    }
    _lastScheduledIsDark = isDark;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final service = ref.read(appIconServiceProvider);
      unawaited(service.syncLauncherIcon(isDark: isDark));
    });
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}
