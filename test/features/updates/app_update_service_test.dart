import 'dart:convert';

import 'package:cerah/features/updates/data/app_update_service.dart';
import 'package:cerah/features/updates/domain/app_update_models.dart';
import 'package:cerah/features/updates/domain/app_update_parser.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const sampleReleaseJson = '''
{
  "tag_name": "v1.2.0",
  "name": "Cerah v1.2.0",
  "draft": false,
  "prerelease": false,
  "html_url": "https://github.com/itsAraya/cerah/releases/tag/v1.2.0",
  "published_at": "2026-11-30T12:00:00Z",
  "body": "## What's Changed\\n- **Auto GitHub Releases** dengan unduhan APK 1-klik by @itsAraya in https://github.com/itsAraya/cerah/pull/42\\n* In-App Update Checker & Changelog (#43)\\n- Perbaikan [grafik arus kas](https://github.com/itsAraya/cerah/issues/10)\\n\\n**Full Changelog**: https://github.com/itsAraya/cerah/compare/v1.1.0...v1.2.0",
  "assets": [
    {
      "name": "SHA256SUMS.txt",
      "browser_download_url": "https://github.com/itsAraya/cerah/releases/download/v1.2.0/SHA256SUMS.txt"
    },
    {
      "name": "cerah-v1.2.0.apk",
      "browser_download_url": "https://github.com/itsAraya/cerah/releases/download/v1.2.0/cerah-v1.2.0.apk"
    }
  ]
}
''';

  group('AppUpdateParser — SemVer murni int', () {
    test('membandingkan versi major.minor.patch secara akurat tanpa double', () {
      expect(AppUpdateParser.compareSemVer('v1.0.0', 'v1.0.1'), lessThan(0));
      expect(AppUpdateParser.isUpdateAvailable('1.0.0', 'v1.0.1'), isTrue);

      // Pastikan perbandingan numerik int (10 > 2), bukan leksikografis string
      expect(AppUpdateParser.compareSemVer('v1.2.0', 'v1.10.0'), lessThan(0));
      expect(AppUpdateParser.isUpdateAvailable('v1.2.0', 'v1.10.0'), isTrue);

      // Versi sama atau lebih lama tidak memicu update
      expect(AppUpdateParser.compareSemVer('v1.2.0', '1.2.0'), equals(0));
      expect(AppUpdateParser.isUpdateAvailable('1.2.0', 'v1.2.0'), isFalse);
      expect(AppUpdateParser.compareSemVer('v2.0.0', 'v1.9.9'), greaterThan(0));
      expect(AppUpdateParser.isUpdateAvailable('2.0.0', 'v1.9.9'), isFalse);

      // Strip build metadata & pre-release
      expect(AppUpdateParser.parseSemVer('v1.3.2+10302'), equals([1, 3, 2]));
      expect(AppUpdateParser.parseSemVer('1.4.0-rc.1'), equals([1, 4, 0]));
      expect(AppUpdateParser.parseSemVer('1.5'), equals([1, 5, 0]));

      // Input tidak valid ditolak aman (return 0 -> tidak pernah false positive)
      expect(AppUpdateParser.parseSemVer('invalid'), isNull);
      expect(AppUpdateParser.parseSemVer('1.-2.0'), isNull);
      expect(AppUpdateParser.compareSemVer('1.0.0', 'not-a-ver'), equals(0));
      expect(AppUpdateParser.isUpdateAvailable('1.0.0', 'not-a-ver'), isFalse);
    });
  });

  group('AppUpdateParser — JSON GitHub Releases & URL Security', () {
    test('mengekstrak asset .apk terlebih dahulu & membersihkan bullet changelog', () {
      final info = AppUpdateParser.parseLatestReleaseJson(sampleReleaseJson);
      expect(info, isNotNull);
      expect(info!.tagName, 'v1.2.0');
      expect(info.versionName, '1.2.0');
      expect(info.releaseTitle, 'Cerah v1.2.0');
      expect(info.isDirectApkDownload, isTrue);
      expect(
        info.downloadUrl,
        'https://github.com/itsAraya/cerah/releases/download/v1.2.0/cerah-v1.2.0.apk',
      );
      expect(
        info.releasePageUrl,
        'https://github.com/itsAraya/cerah/releases/tag/v1.2.0',
      );
      expect(info.changelogLines, [
        'Auto GitHub Releases dengan unduhan APK 1-klik',
        'In-App Update Checker & Changelog',
        'Perbaikan grafik arus kas',
      ]);
    });

    test('fallback ke html_url ketika tidak ada asset .apk', () {
      final jsonNoApk = jsonEncode({
        'tag_name': 'v1.1.0',
        'name': '',
        'draft': false,
        'prerelease': false,
        'html_url': 'https://github.com/itsAraya/cerah/releases/tag/v1.1.0',
        'body': '- Perbaikan performa',
        'assets': [
          {
            'name': 'notes.txt',
            'browser_download_url':
                'https://github.com/itsAraya/cerah/releases/download/v1.1.0/notes.txt',
          },
        ],
      });

      final info = AppUpdateParser.parseLatestReleaseJson(jsonNoApk);
      expect(info, isNotNull);
      expect(info!.releaseTitle, 'v1.1.0');
      expect(info.isDirectApkDownload, isFalse);
      expect(
        info.downloadUrl,
        'https://github.com/itsAraya/cerah/releases/tag/v1.1.0',
      );
    });

    test('menolak draft, prerelease, dan JSON rusak', () {
      final draftJson = jsonEncode({
        'tag_name': 'v1.3.0',
        'draft': true,
        'prerelease': false,
        'html_url': 'https://github.com/itsAraya/cerah/releases/tag/v1.3.0',
      });
      final preJson = jsonEncode({
        'tag_name': 'v1.3.0-beta.1',
        'draft': false,
        'prerelease': true,
        'html_url':
            'https://github.com/itsAraya/cerah/releases/tag/v1.3.0-beta.1',
      });

      expect(AppUpdateParser.parseLatestReleaseJson(draftJson), isNull);
      expect(AppUpdateParser.parseLatestReleaseJson(preJson), isNull);
      expect(AppUpdateParser.parseLatestReleaseJson('{not valid json'), isNull);
      expect(AppUpdateParser.parseLatestReleaseJson('[]'), isNull);
    });

    test('validasi ketat hanya mengizinkan HTTPS github.com & objects.githubusercontent.com', () {
      expect(
        AppUpdateParser.isAllowedExternalReleaseUrl(
          'https://github.com/itsAraya/cerah/releases/download/v1.1.0/cerah-v1.1.0.apk',
        ),
        isTrue,
      );
      expect(
        AppUpdateParser.isAllowedExternalReleaseUrl(
          'https://objects.githubusercontent.com/github-production-release-asset-123/cerah.apk',
        ),
        isTrue,
      );

      // Skema & domain berbahaya wajib ditolak
      expect(
        AppUpdateParser.isAllowedExternalReleaseUrl(
          'http://github.com/itsAraya/cerah/releases',
        ),
        isFalse,
      );
      expect(
        AppUpdateParser.isAllowedExternalReleaseUrl('javascript:alert(1)'),
        isFalse,
      );
      expect(
        AppUpdateParser.isAllowedExternalReleaseUrl('file:///etc/passwd'),
        isFalse,
      );
      expect(
        AppUpdateParser.isAllowedExternalReleaseUrl(
          'intent://github.com/#Intent;scheme=https;end',
        ),
        isFalse,
      );
      expect(
        AppUpdateParser.isAllowedExternalReleaseUrl(
          'https://github.com.evil.com/cerah.apk',
        ),
        isFalse,
      );
      expect(
        AppUpdateParser.isAllowedExternalReleaseUrl(
          'https://attacker@github.com/itsAraya/cerah/releases',
        ),
        isFalse,
      );
    });
  });

  group('AppUpdateService — Throttle, Skip, Offline-Safe, & Platform Guard', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('throttle 24 jam pada auto-check & bypass pada cek manual', () async {
      var nowMs = DateTime(2026, 11, 30, 10, 0).millisecondsSinceEpoch;
      var fetchCount = 0;

      final service = AppUpdateService(
        currentVersionOverride: '1.0.0',
        clock: () => nowMs,
        customFetcher: (_) async {
          fetchCount++;
          return const ReleaseFetchResponse(
            statusCode: 200,
            body: sampleReleaseJson,
          );
        },
      );

      // Pengecekan otomatis pertama -> mengeksekusi fetch dan menemukan update
      final first = await service.checkForUpdate(isManual: false);
      expect(first.status, UpdateCheckStatus.updateAvailable);
      expect(first.release?.tagName, 'v1.2.0');
      expect(fetchCount, 1);

      // 2 jam kemudian -> auto-check diblokir throttle (tidak ada HTTP call baru)
      nowMs += 2 * 60 * 60 * 1000;
      final throttled = await service.checkForUpdate(isManual: false);
      expect(throttled.status, UpdateCheckStatus.throttled);
      expect(fetchCount, 1);

      // Cek manual -> tetap mengeksekusi fetch meski belum 24 jam
      final manual = await service.checkForUpdate(isManual: true);
      expect(manual.status, UpdateCheckStatus.updateAvailable);
      expect(fetchCount, 2);

      // Lewat 24 jam penuh -> auto-check kembali aktif
      nowMs += AppUpdateService.autoCheckThrottleMs;
      final after24h = await service.checkForUpdate(isManual: false);
      expect(after24h.status, UpdateCheckStatus.updateAvailable);
      expect(fetchCount, 3);
    });

    test('skipReleaseTag menahan auto-check tapi cek manual tetap menampilkan update', () async {
      var nowMs = DateTime(2026, 11, 30, 10, 0).millisecondsSinceEpoch;

      final service = AppUpdateService(
        currentVersionOverride: '1.0.0',
        clock: () => nowMs,
        customFetcher: (_) async => const ReleaseFetchResponse(
          statusCode: 200,
          body: sampleReleaseJson,
        ),
      );

      await service.skipReleaseTag('v1.2.0');
      expect(await service.getSkippedReleaseTag(), 'v1.2.0');

      final autoRes = await service.checkForUpdate(isManual: false);
      expect(autoRes.status, UpdateCheckStatus.skipped);
      expect(autoRes.hasAvailableUpdate, isFalse);

      // Cek manual tetap menampilkan update meski tag pernah di-skip
      final manualRes = await service.checkForUpdate(isManual: true);
      expect(manualRes.status, UpdateCheckStatus.updateAvailable);
      expect(manualRes.release?.tagName, 'v1.2.0');
    });

    test('offline, exception, rate limit (403), dan 404 ditangani aman tanpa crash', () async {
      final offlineService = AppUpdateService(
        currentVersionOverride: '1.0.0',
        customFetcher: (_) async => null,
      );
      expect(
        (await offlineService.checkForUpdate(isManual: false)).status,
        UpdateCheckStatus.offlineOrError,
      );

      final throwingService = AppUpdateService(
        currentVersionOverride: '1.0.0',
        customFetcher: (_) async => throw Exception('DNS failed'),
      );
      expect(
        (await throwingService.checkForUpdate(isManual: true)).status,
        UpdateCheckStatus.offlineOrError,
      );

      final rateLimitedService = AppUpdateService(
        currentVersionOverride: '1.0.0',
        customFetcher: (_) async => const ReleaseFetchResponse(statusCode: 403),
      );
      expect(
        (await rateLimitedService.checkForUpdate(isManual: true)).status,
        UpdateCheckStatus.offlineOrError,
      );

      final notFoundService = AppUpdateService(
        currentVersionOverride: '1.0.0',
        customFetcher: (_) async => const ReleaseFetchResponse(statusCode: 404),
      );
      expect(
        (await notFoundService.checkForUpdate(isManual: true)).status,
        UpdateCheckStatus.upToDate,
      );
    });

    test('openReleaseUrl memanggil MethodChannel di Android & menolak URL tak valid', () async {
      const channel = MethodChannel(AppUpdateService.externalUrlChannelName);
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return true;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });

      final service = AppUpdateService(
        debugIsAndroidOverride: true,
        debugIsLinuxOverride: false,
        customChannel: channel,
      );

      // URL berbahaya ditolak sebelum menyentuh MethodChannel
      expect(await service.openReleaseUrl('javascript:alert(1)'), isFalse);
      expect(await service.openReleaseUrl('https://evil.example/a.apk'), isFalse);
      expect(calls, isEmpty);

      // URL GitHub valid memanggil channel openUrl
      const validUrl =
          'https://github.com/itsAraya/cerah/releases/download/v1.2.0/cerah-v1.2.0.apk';
      expect(await service.openReleaseUrl(validUrl), isTrue);
      expect(calls.length, 1);
      expect(calls.first.method, 'openUrl');
      expect((calls.first.arguments as Map)['url'], validUrl);
    });
  });
}
