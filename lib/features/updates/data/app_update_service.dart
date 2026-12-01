import 'dart:async';
import 'dart:convert';
import 'dart:io' show HttpClient, HttpHeaders, Platform, Process, ProcessStartMode;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/app_update_models.dart';
import '../domain/app_update_parser.dart';

/// Hasil internal fetch HTTP read-only GitHub Releases.
class ReleaseFetchResponse {
  final int statusCode;
  final String? body;

  const ReleaseFetchResponse({
    required this.statusCode,
    this.body,
  });
}

typedef ReleaseJsonFetcher = Future<ReleaseFetchResponse?> Function(Uri uri);
typedef ExternalUrlOpener = Future<bool> Function(String url);

/// Service In-App Update Checker & External Release URL Opener.
///
/// - 100% read-only (`GET https://api.github.com/repos/itsAraya/cerah/releases/latest`),
///   nol data pengguna/keuangan dikirim, nol logging.
/// - 100% offline-safe: kegagalan jaringan/timeout tidak pernah menyebabkan crash.
/// - Seluruh channel Android dibungkus guard ketat `if (!kIsWeb && Platform.isAndroid)`.
class AppUpdateService {
  /// Harus selalu selaras dengan `version:` pada `pubspec.yaml`.
  static const String defaultAppVersion = '1.0.0';

  /// Diisi otomatis saat build tag GitHub Actions via `--dart-define=CERAH_APP_VERSION=...`.
  static const String compiledAppVersion = String.fromEnvironment(
    'CERAH_APP_VERSION',
    defaultValue: defaultAppVersion,
  );

  static const String latestReleaseEndpoint =
      'https://api.github.com/repos/itsAraya/cerah/releases/latest';
  static const String releasesPageUrl =
      'https://github.com/itsAraya/cerah/releases';
  static const String externalUrlChannelName = 'com.cerah.app/external_url';

  static const String prefKeyLastCheckMs = 'cerah_last_update_check_ms';
  static const String prefKeySkippedTag = 'cerah_skipped_release_tag';

  /// Batas throttle auto-check maksimal 1x per 24 jam (murni `int` ms).
  static const int autoCheckThrottleMs = 24 * 60 * 60 * 1000;

  static const Duration requestTimeout = Duration(seconds: 5);

  final String _fallbackVersion;
  final bool? debugIsAndroidOverride;
  final bool? debugIsLinuxOverride;
  final MethodChannel _channel;
  final ReleaseJsonFetcher? customFetcher;
  final ExternalUrlOpener? customUrlOpener;
  final int Function() _clock;

  String? _cachedInstalledVersion;
  Future<String>? _pendingVersionResolution;

  AppUpdateService({
    String? currentVersionOverride,
    this.debugIsAndroidOverride,
    this.debugIsLinuxOverride,
    MethodChannel? customChannel,
    this.customFetcher,
    this.customUrlOpener,
    int Function()? clock,
  })  : _fallbackVersion = AppUpdateParser.normalizeVersionName(
          (currentVersionOverride != null &&
                  currentVersionOverride.trim().isNotEmpty)
              ? currentVersionOverride
              : compiledAppVersion,
        ),
        _channel = customChannel ?? const MethodChannel(externalUrlChannelName),
        _clock = clock ?? (() => DateTime.now().millisecondsSinceEpoch);

  String get currentVersion => _cachedInstalledVersion ?? _fallbackVersion;

  String get displayVersion => 'v$currentVersion';

  bool get isAndroidPlatform =>
      debugIsAndroidOverride ?? (!kIsWeb && Platform.isAndroid);

  bool get isLinuxPlatform =>
      debugIsLinuxOverride ?? (!kIsWeb && Platform.isLinux);

  /// Membaca versi aplikasi terpasang aktual secara runtime (di-cache di memori).
  ///
  /// - Pada Android (`if (!kIsWeb && Platform.isAndroid)`), memanggil method
  ///   `getAppVersion` pada `MethodChannel('com.cerah.app/external_url')`.
  /// - Jika non-Android, `MissingPluginException`/`PlatformException`, atau nilai
  ///   kosong/bukan SemVer valid, fallback aman ke `compiledAppVersion` (atau
  ///   `currentVersionOverride` pada pengujian).
  Future<String> resolveInstalledVersion() {
    final cached = _cachedInstalledVersion;
    if (cached != null) {
      return Future<String>.value(cached);
    }
    final inFlight = _pendingVersionResolution;
    if (inFlight != null) {
      return inFlight;
    }

    final future = _resolveInstalledVersionInternal();
    _pendingVersionResolution = future;
    return future;
  }

  Future<String> _resolveInstalledVersionInternal() async {
    try {
      var resolved = _fallbackVersion;
      if (isAndroidPlatform) {
        try {
          final rawVersion = await _channel
              .invokeMethod<String>('getAppVersion')
              .timeout(const Duration(seconds: 2));
          if (rawVersion != null && AppUpdateParser.parseSemVer(rawVersion) != null) {
            resolved = AppUpdateParser.normalizeVersionName(rawVersion);
          }
        } on MissingPluginException {
          // Fallback aman ke _fallbackVersion tanpa logging
        } on PlatformException {
          // Fallback aman ke _fallbackVersion tanpa logging
        } catch (_) {
          // Fallback aman ke _fallbackVersion tanpa logging (termasuk TimeoutException)
        }
      }
      _cachedInstalledVersion = resolved;
      return resolved;
    } finally {
      _pendingVersionResolution = null;
    }
  }

  /// Memeriksa pembaruan terbaru dari GitHub Releases.
  ///
  /// - Pada mode auto-check (`isManual: false`):
  ///   - Dibatasi maksimal 1x per 24 jam (`cerah_last_update_check_ms`), dan
  ///     timestamp throttle hanya disimpan ketika respons valid diterima.
  ///   - Menghormati versi yang dilewati user (`cerah_skipped_release_tag`).
  /// - Pada mode manual (`isManual: true`):
  ///   - Selalu memeriksa ke GitHub dan tetap menampilkan update meski sebelumnya
  ///     pernah dilewati.
  Future<AppUpdateCheckResult> checkForUpdate({bool isManual = false}) async {
    final installedVersion = await resolveInstalledVersion();

    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (_) {
      prefs = null;
    }

    final nowMs = _clock();

    if (!isManual && prefs != null) {
      final lastCheckMs = prefs.getInt(prefKeyLastCheckMs);
      if (lastCheckMs != null &&
          lastCheckMs > 0 &&
          nowMs >= lastCheckMs &&
          (nowMs - lastCheckMs) < autoCheckThrottleMs) {
        return AppUpdateCheckResult(
          status: UpdateCheckStatus.throttled,
          currentVersion: installedVersion,
        );
      }
    }

    final uri = Uri.parse(latestReleaseEndpoint);
    ReleaseFetchResponse? response;
    try {
      final fetcher = customFetcher ?? _defaultFetchLatestReleaseJson;
      response = await fetcher(uri);
    } catch (_) {
      response = null;
    }

    if (response == null) {
      return AppUpdateCheckResult(
        status: UpdateCheckStatus.offlineOrError,
        currentVersion: installedVersion,
      );
    }

    // Jika respons 404 (belum ada rilis yang diterbitkan di GitHub Releases),
    // anggap sudah versi terbaru dan catat timestamp throttle.
    if (response.statusCode == 404) {
      await _persistLastCheckMs(prefs, nowMs);
      return AppUpdateCheckResult(
        status: UpdateCheckStatus.upToDate,
        currentVersion: installedVersion,
      );
    }

    if (response.statusCode != 200 || response.body == null) {
      return AppUpdateCheckResult(
        status: UpdateCheckStatus.offlineOrError,
        currentVersion: installedVersion,
      );
    }

    final release = AppUpdateParser.parseLatestReleaseJson(response.body!);
    if (release == null) {
      // Jangan kunci throttle jika body 200 bukan payload release GitHub yang valid
      // (mis. JSON kosong atau HTML captive portal Wi-Fi).
      return AppUpdateCheckResult(
        status: UpdateCheckStatus.offlineOrError,
        currentVersion: installedVersion,
      );
    }

    await _persistLastCheckMs(prefs, nowMs);

    if (!AppUpdateParser.isUpdateAvailable(
      installedVersion,
      release.versionName,
    )) {
      return AppUpdateCheckResult(
        status: UpdateCheckStatus.upToDate,
        currentVersion: installedVersion,
        release: release,
      );
    }

    if (!isManual && prefs != null) {
      final skippedTag = prefs.getString(prefKeySkippedTag)?.trim();
      if (skippedTag != null &&
          skippedTag.isNotEmpty &&
          skippedTag == release.tagName) {
        return AppUpdateCheckResult(
          status: UpdateCheckStatus.skipped,
          currentVersion: installedVersion,
          release: release,
        );
      }
    }

    return AppUpdateCheckResult(
      status: UpdateCheckStatus.updateAvailable,
      currentVersion: installedVersion,
      release: release,
    );
  }

  /// Menyimpan tag rilis yang ingin dilewati user pada auto-check berikutnya.
  Future<void> skipReleaseTag(String tagName) async {
    final trimmed = tagName.trim();
    if (trimmed.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefKeySkippedTag, trimmed);
    } catch (_) {
      // Abaikan kegagalan I/O preferensi secara aman tanpa logging
    }
  }

  /// Membaca tag rilis yang sedang dilewati user (jika ada).
  Future<String?> getSkippedReleaseTag() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(prefKeySkippedTag);
    } catch (_) {
      return null;
    }
  }

  /// Membuka tautan unduhan APK / halaman GitHub Release secara aman lintas platform.
  ///
  /// Menolak keras seluruh URL di luar `https://github.com/...` dan
  /// `https://objects.githubusercontent.com/...`.
  Future<bool> openReleaseUrl(String url) async {
    final trimmed = url.trim();
    if (!AppUpdateParser.isAllowedExternalReleaseUrl(trimmed)) {
      return false;
    }

    if (customUrlOpener != null) {
      try {
        return await customUrlOpener!(trimmed);
      } catch (_) {
        return false;
      }
    }

    if (isAndroidPlatform) {
      try {
        final opened = await _channel.invokeMethod<bool>(
          'openUrl',
          {'url': trimmed},
        );
        return opened ?? false;
      } on MissingPluginException {
        return false;
      } on PlatformException {
        return false;
      }
    }

    if (isLinuxPlatform) {
      try {
        await Process.start(
          'xdg-open',
          [trimmed],
          mode: ProcessStartMode.detached,
        );
        return true;
      } catch (_) {
        return false;
      }
    }

    return false;
  }

  Future<void> _persistLastCheckMs(SharedPreferences? prefs, int nowMs) async {
    if (prefs == null) return;
    try {
      await prefs.setInt(prefKeyLastCheckMs, nowMs);
    } catch (_) {
      // Abaikan tanpa logging
    }
  }

  static Future<ReleaseFetchResponse?> _defaultFetchLatestReleaseJson(
    Uri uri,
  ) async {
    if (kIsWeb) return null;

    final client = HttpClient();
    client.connectionTimeout = requestTimeout;
    try {
      final request = await client.getUrl(uri).timeout(requestTimeout);
      request.headers.set(
        HttpHeaders.acceptHeader,
        'application/vnd.github+json',
      );
      request.headers.set(HttpHeaders.userAgentHeader, 'Cerah-App');
      final response = await request.close().timeout(requestTimeout);
      final statusCode = response.statusCode;
      if (statusCode != 200) {
        await response.drain<void>().timeout(requestTimeout);
        return ReleaseFetchResponse(statusCode: statusCode);
      }
      final body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(requestTimeout);
      return ReleaseFetchResponse(statusCode: statusCode, body: body);
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// Contoh rilis simulasi untuk pratinjau UI di Linux Desktop `DevicePreview`.
  static AppReleaseInfo samplePreviewRelease({required bool isEn}) {
    if (isEn) {
      return const AppReleaseInfo(
        tagName: 'v1.2.0',
        versionName: '1.2.0',
        releaseTitle: 'Cerah v1.2.0',
        changelogLines: [
          'Automatic GitHub Releases with direct 1-click APK downloads',
          'In-App Update Checker with clean What\'s New changelog sheet',
          'Instant Rebind & OEM Autostart shortcut for Bank Notification Listener',
          'Flexible Analytics periods, auto-granularity & smooth custom projections',
        ],
        rawBody: '',
        downloadUrl:
            'https://github.com/itsAraya/cerah/releases/download/v1.2.0/cerah-v1.2.0.apk',
        releasePageUrl: 'https://github.com/itsAraya/cerah/releases/tag/v1.2.0',
        publishedAtIso: '2026-12-01T10:00:00Z',
      );
    }
    return const AppReleaseInfo(
      tagName: 'v1.2.0',
      versionName: '1.2.0',
      releaseTitle: 'Cerah v1.2.0',
      changelogLines: [
        'Rilis otomatis GitHub Releases dengan unduhan APK 1-klik tanpa login',
        'Pemeriksa Pembaruan otomatis di dalam aplikasi lengkap dengan catatan perubahan',
        'Tombol Sambungkan Ulang Instan & pintasan Autostart OEM untuk Notifikasi Bank',
        'Periode Analitik fleksibel, auto-granularity & proyeksi kustom halus',
      ],
      rawBody: '',
      downloadUrl:
          'https://github.com/itsAraya/cerah/releases/download/v1.2.0/cerah-v1.2.0.apk',
      releasePageUrl: 'https://github.com/itsAraya/cerah/releases/tag/v1.2.0',
      publishedAtIso: '2026-12-01T10:00:00Z',
    );
  }
}
