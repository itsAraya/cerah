import 'dart:async';
import 'dart:convert';

import 'package:cerah/core/database/app_database.dart';
import 'package:cerah/core/engine/recalculation_engine.dart';
import 'package:cerah/core/localization/app_strings.dart';
import 'package:cerah/core/preferences/app_preferences_provider.dart';
import 'package:cerah/core/providers/finance_providers.dart';
import 'package:cerah/core/repositories/finance_repository.dart';
import 'package:cerah/core/theme/app_theme.dart';
import 'package:cerah/core/widgets/theme_circular_reveal.dart';
import 'package:cerah/features/cycle_settings/presentation/cycle_settings_screen.dart';
import 'package:cerah/features/home/presentation/home_screen.dart';
import 'package:cerah/features/scanner/data/share_intake_service.dart';
import 'package:cerah/features/updates/data/app_update_service.dart';
import 'package:cerah/features/updates/domain/app_update_models.dart';
import 'package:cerah/features/updates/presentation/update_available_sheet.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeShareIntakeWithInitialPayload extends ShareIntakeService {
  final SharedPayload? initialPayload;
  _FakeShareIntakeWithInitialPayload(this.initialPayload)
      : super(debugIsAndroidOverride: true);

  @override
  Future<SharedPayload?> getInitialSharedPayload() async => initialPayload;
}

String _buildReleaseJson({
  String tag = 'v1.1.0',
  String body = '- Rilis otomatis GitHub Releases\n- Perbaikan UI Analitik',
}) {
  return jsonEncode({
    'tag_name': tag,
    'name': 'Cerah $tag',
    'draft': false,
    'prerelease': false,
    'html_url': 'https://github.com/itsAraya/cerah/releases/tag/$tag',
    'published_at': '2026-11-30T10:00:00Z',
    'body': body,
    'assets': [
      {
        'name': 'cerah-$tag.apk',
        'browser_download_url':
            'https://github.com/itsAraya/cerah/releases/download/$tag/cerah-$tag.apk',
      },
    ],
  });
}

Future<({AppDatabase db, FinanceRepository repo})> _createTestRepo() async {
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  final repo = FinanceRepository(db: db, engine: const RecalculationEngine());
  await repo.initialize();
  return (db: db, repo: repo);
}

Future<void> _disposeTestDb(WidgetTester tester, AppDatabase db) async {
  await db.close();
}

Widget _wrapTestApp({
  required AppDatabase db,
  required FinanceRepository repo,
  required Widget home,
  required AppUpdateService updateService,
  ShareIntakeService? shareIntakeService,
  ThemeMode themeMode = ThemeMode.light,
  Locale locale = const Locale('id'),
}) {
  final prefsNotifier = AppPreferencesNotifier(
    initialState: AppPreferencesState(themeMode: themeMode, locale: locale),
  );
  return ProviderScope(
    overrides: [
      appDatabaseProvider.overrideWithValue(db),
      financeRepositoryProvider.overrideWithValue(repo),
      appUpdateServiceProvider.overrideWithValue(updateService),
      if (shareIntakeService != null)
        shareIntakeServiceProvider.overrideWithValue(shareIntakeService),
      appPreferencesProvider.overrideWith((ref) => prefsNotifier),
    ],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: locale,
      supportedLocales: AppStrings.supportedLocales,
      localizationsDelegates: AppStrings.localizationsDelegates,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      builder: (context, child) =>
          ThemeCircularRevealScope(child: child ?? const SizedBox.shrink()),
      home: home,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('HomeScreen silent auto-check & UpdateAvailableSheet', () {
    testWidgets(
      'HomeScreen membuka UpdateAvailableSheet saat ada rilis lebih baru & tombol Unduh/Lewati bekerja',
      (tester) async {
        final ctx = await _createTestRepo();
        try {
          String? openedUrl;
          final updateService = AppUpdateService(
            currentVersionOverride: '1.0.0',
            customFetcher: (_) async => ReleaseFetchResponse(
              statusCode: 200,
              body: _buildReleaseJson(tag: 'v1.1.0'),
            ),
            customUrlOpener: (url) async {
              openedUrl = url;
              return true;
            },
          );

          await tester.pumpWidget(_wrapTestApp(
            db: ctx.db,
            repo: ctx.repo,
            home: const HomeScreen(),
            updateService: updateService,
          ));
          await tester.pumpAndSettle();

          // Sheet muncul otomatis
          expect(find.byKey(const Key('update_available_sheet')), findsOneWidget);
          expect(find.text('v1.0.0 → v1.1.0'), findsOneWidget);
          expect(find.text('Rilis otomatis GitHub Releases'), findsOneWidget);

          // Ketuk Unduh Update (APK) -> memanggil openReleaseUrl & menutup sheet
          await tester.tap(find.byKey(const Key('btn_update_download')));
          await tester.pumpAndSettle();
          expect(
            openedUrl,
            'https://github.com/itsAraya/cerah/releases/download/v1.1.0/cerah-v1.1.0.apk',
          );
          expect(find.byKey(const Key('update_available_sheet')), findsNothing);
        } finally {
          await _disposeTestDb(tester, ctx.db);
        }
      },
    );

    testWidgets(
      'Lewati Versi Ini menyimpan skipped_release_tag & menahan auto-check berikutnya',
      (tester) async {
        final ctx = await _createTestRepo();
        try {
          final updateService = AppUpdateService(
            currentVersionOverride: '1.0.0',
            customFetcher: (_) async => ReleaseFetchResponse(
              statusCode: 200,
              body: _buildReleaseJson(tag: 'v1.1.0'),
            ),
          );

          await tester.pumpWidget(_wrapTestApp(
            db: ctx.db,
            repo: ctx.repo,
            home: const HomeScreen(),
            updateService: updateService,
          ));
          await tester.pumpAndSettle();

          expect(find.byKey(const Key('update_available_sheet')), findsOneWidget);
          await tester.tap(find.byKey(const Key('btn_update_skip')));
          await tester.pumpAndSettle();

          expect(find.byKey(const Key('update_available_sheet')), findsNothing);
          expect(await updateService.getSkippedReleaseTag(), 'v1.1.0');
        } finally {
          await _disposeTestDb(tester, ctx.db);
        }
      },
    );

    testWidgets(
      'HomeScreen tidak membuka UpdateAvailableSheet ketika ada ShareIntake cold start aktif',
      (tester) async {
        final ctx = await _createTestRepo();
        try {
          var updateCheckCalled = false;
          final updateService = AppUpdateService(
            currentVersionOverride: '1.0.0',
            customFetcher: (_) async {
              updateCheckCalled = true;
              return ReleaseFetchResponse(
                statusCode: 200,
                body: _buildReleaseJson(tag: 'v1.1.0'),
              );
            },
          );
          final fakeShare = _FakeShareIntakeWithInitialPayload(
            const SharedPayload(
              type: 'text',
              text: 'Pembayaran berhasil Rp 25.000 di Kopi Kenangan',
            ),
          );

          await tester.pumpWidget(_wrapTestApp(
            db: ctx.db,
            repo: ctx.repo,
            home: const HomeScreen(),
            updateService: updateService,
            shareIntakeService: fakeShare,
          ));
          await tester.pumpAndSettle();

          expect(updateCheckCalled, isFalse);
          expect(find.byKey(const Key('update_available_sheet')), findsNothing);
        } finally {
          await _disposeTestDb(tester, ctx.db);
        }
      },
    );

    testWidgets(
      'Warm-resume (AppLifecycleState.resumed) memicu silent check pasca-gagal offline, menghormati throttle 24 jam, dan mencegah request paralel/sheet ganda',
      (tester) async {
        final ctx = await _createTestRepo();
        try {
          var isOnline = false;
          var fetchCount = 0;
          Completer<ReleaseFetchResponse?>? inFlightCompleter;

          final updateService = AppUpdateService(
            currentVersionOverride: '1.0.0',
            debugIsAndroidOverride: false,
            customFetcher: (_) {
              fetchCount++;
              if (!isOnline) {
                return Future<ReleaseFetchResponse?>.value(null);
              }
              if (inFlightCompleter != null) {
                return inFlightCompleter.future;
              }
              return Future<ReleaseFetchResponse?>.value(
                ReleaseFetchResponse(
                  statusCode: 200,
                  body: _buildReleaseJson(tag: 'v1.1.0'),
                ),
              );
            },
          );

          // 1. Cold start saat offline -> gagal diam-diam (sheet tidak muncul, throttle tidak terkunci)
          await tester.pumpWidget(_wrapTestApp(
            db: ctx.db,
            repo: ctx.repo,
            home: const HomeScreen(),
            updateService: updateService,
          ));
          await tester.pumpAndSettle();
          expect(fetchCount, 1);
          expect(find.byKey(const Key('update_available_sheet')), findsNothing);

          // 2. Kembali online dengan request in-flight -> dua kali warm-resume berturut-turut
          //    hanya menjalankan 1 request (tidak ada request paralel & tidak ada sheet ganda)
          isOnline = true;
          inFlightCompleter = Completer<ReleaseFetchResponse?>();

          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.inactive,
          );
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.hidden,
          );
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.paused,
          );
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.hidden,
          );
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.inactive,
          );
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          );
          await tester.pump();
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.inactive,
          );
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          );
          await tester.pump();

          expect(fetchCount, 2);

          inFlightCompleter.complete(
            ReleaseFetchResponse(
              statusCode: 200,
              body: _buildReleaseJson(tag: 'v1.1.0'),
            ),
          );
          inFlightCompleter = null;
          await tester.pumpAndSettle();

          expect(find.byKey(const Key('update_available_sheet')), findsOneWidget);

          // 3. Saat sheet masih terbuka, warm-resume tidak memicu request atau sheet kedua
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.inactive,
          );
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          );
          await tester.pumpAndSettle();
          expect(fetchCount, 2);
          expect(find.byKey(const Key('update_available_sheet')), findsOneWidget);

          // 4. Tutup sheet, lalu warm-resume lagi -> tetap menghormati throttle 24 jam (0 HTTP call tambahan)
          await tester.tap(find.byKey(const Key('btn_update_later')));
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('update_available_sheet')), findsNothing);

          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.inactive,
          );
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.hidden,
          );
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.paused,
          );
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.hidden,
          );
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.inactive,
          );
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          );
          await tester.pumpAndSettle();
          expect(fetchCount, 2);
          expect(find.byKey(const Key('update_available_sheet')), findsNothing);
        } finally {
          await _disposeTestDb(tester, ctx.db);
        }
      },
    );

    testWidgets(
      'Warm-resume tidak menyelonong membuka UpdateAvailableSheet ketika user sedang di halaman lain (isCurrent == false)',
      (tester) async {
        final ctx = await _createTestRepo();
        try {
          var isOnline = false;
          var fetchCount = 0;

          final updateService = AppUpdateService(
            currentVersionOverride: '1.0.0',
            debugIsAndroidOverride: false,
            customFetcher: (_) async {
              fetchCount++;
              if (!isOnline) return null;
              return ReleaseFetchResponse(
                statusCode: 200,
                body: _buildReleaseJson(tag: 'v1.1.0'),
              );
            },
          );

          await tester.pumpWidget(_wrapTestApp(
            db: ctx.db,
            repo: ctx.repo,
            home: const HomeScreen(),
            updateService: updateService,
          ));
          await tester.pumpAndSettle();
          expect(fetchCount, 1);

          // Navigasi ke halaman Pengaturan (HomeScreen tidak lagi isCurrent)
          await tester.tap(find.byKey(const Key('btn_cycle_settings')));
          await tester.pumpAndSettle();
          expect(find.byType(CycleSettingsScreen), findsOneWidget);

          // User kembali dari Android Settings (resumed) saat online
          isOnline = true;
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.inactive,
          );
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.hidden,
          );
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.paused,
          );
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.hidden,
          );
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.inactive,
          );
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          );
          await tester.pumpAndSettle();

          // Tidak boleh memanggil auto-check maupun membuka sheet di atas CycleSettingsScreen
          expect(fetchCount, 1);
          expect(find.byKey(const Key('update_available_sheet')), findsNothing);
        } finally {
          await _disposeTestDb(tester, ctx.db);
        }
      },
    );
  });

  group('CycleSettingsScreen — Pembaruan Aplikasi & Simulator Desktop', () {
    testWidgets(
      'CycleSettingsScreen menyelaraskan label versi dari getAppVersion runtime Android tanpa berkedip kosong',
      (tester) async {
        final ctx = await _createTestRepo();
        const channel = MethodChannel(AppUpdateService.externalUrlChannelName);
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'getAppVersion') return '1.4.0';
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(channel, null);
        });

        try {
          final service = AppUpdateService(
            currentVersionOverride: '1.0.0',
            debugIsAndroidOverride: true,
            customChannel: channel,
            customFetcher: (_) async => ReleaseFetchResponse(
              statusCode: 200,
              body: _buildReleaseJson(tag: 'v1.4.0'),
            ),
          );

          await tester.pumpWidget(_wrapTestApp(
            db: ctx.db,
            repo: ctx.repo,
            home: const CycleSettingsScreen(),
            updateService: service,
          ));
          await tester.pumpAndSettle();

          expect(find.text('v1.4.0'), findsOneWidget);
          await tester.ensureVisible(
            find.byKey(const Key('btn_check_for_updates')),
          );
          await tester.tap(find.byKey(const Key('btn_check_for_updates')));
          await tester.pumpAndSettle();
          expect(
            find.textContaining('sudah menggunakan versi terbaru (v1.4.0)'),
            findsOneWidget,
          );
        } finally {
          await _disposeTestDb(tester, ctx.db);
        }
      },
    );
    testWidgets(
      'Cek Pembaruan manual menampilkan UpdateAvailableSheet meski pernah di-skip & Simulator Desktop bekerja',
      (tester) async {
        final ctx = await _createTestRepo();
        try {
          SharedPreferences.setMockInitialValues({
            AppUpdateService.prefKeySkippedTag: 'v1.1.0',
          });

          final updateAvailableService = AppUpdateService(
            currentVersionOverride: '1.0.0',
            debugIsAndroidOverride: false,
            customFetcher: (_) async => ReleaseFetchResponse(
              statusCode: 200,
              body: _buildReleaseJson(tag: 'v1.1.0'),
            ),
          );

          await tester.pumpWidget(_wrapTestApp(
            db: ctx.db,
            repo: ctx.repo,
            home: const CycleSettingsScreen(),
            updateService: updateAvailableService,
          ));
          await tester.pumpAndSettle();

          expect(find.byKey(const Key('card_app_updates')), findsOneWidget);
          expect(find.text('v1.0.0'), findsOneWidget);
          // Pada Desktop preview, tombol Simulasi Pratinjau Update tampil
          expect(
            find.byKey(const Key('btn_preview_update_sheet')),
            findsOneWidget,
          );

          await tester.ensureVisible(
            find.byKey(const Key('btn_check_for_updates')),
          );
          await tester.tap(find.byKey(const Key('btn_check_for_updates')));
          await tester.pumpAndSettle();

          expect(find.byKey(const Key('update_available_sheet')), findsOneWidget);
          await tester.tap(find.byKey(const Key('btn_update_later')));
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('update_available_sheet')), findsNothing);

          // Tombol Simulasi Pratinjau Update juga membuka sheet pratinjau
          await tester.ensureVisible(
            find.byKey(const Key('btn_preview_update_sheet')),
          );
          await tester.tap(find.byKey(const Key('btn_preview_update_sheet')));
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('update_available_sheet')), findsOneWidget);
          await tester.tap(find.byKey(const Key('btn_update_close')));
          await tester.pumpAndSettle();
        } finally {
          await _disposeTestDb(tester, ctx.db);
        }
      },
    );

    testWidgets(
      'Cek Pembaruan manual menampilkan SnackBar versi terbaru & sembunyikan simulasi di mode Android',
      (tester) async {
        final ctx = await _createTestRepo();
        try {
          final upToDateService = AppUpdateService(
            currentVersionOverride: '1.1.0',
            debugIsAndroidOverride: true,
            customFetcher: (_) async => ReleaseFetchResponse(
              statusCode: 200,
              body: _buildReleaseJson(tag: 'v1.1.0'),
            ),
          );

          await tester.pumpWidget(_wrapTestApp(
            db: ctx.db,
            repo: ctx.repo,
            home: const CycleSettingsScreen(),
            updateService: upToDateService,
          ));
          await tester.pumpAndSettle();

          expect(find.byKey(const Key('btn_preview_update_sheet')), findsNothing);
          await tester.ensureVisible(
            find.byKey(const Key('btn_check_for_updates')),
          );
          await tester.tap(find.byKey(const Key('btn_check_for_updates')));
          await tester.pumpAndSettle();

          expect(
            find.textContaining('sudah menggunakan versi terbaru (v1.1.0)'),
            findsOneWidget,
          );
        } finally {
          await _disposeTestDb(tester, ctx.db);
        }
      },
    );

    testWidgets(
      'Cek Pembaruan manual menampilkan SnackBar offline ramah saat gagal jaringan tanpa crash',
      (tester) async {
        final ctx = await _createTestRepo();
        try {
          final offlineService = AppUpdateService(
            currentVersionOverride: '1.0.0',
            debugIsAndroidOverride: true,
            customFetcher: (_) async => null,
          );

          await tester.pumpWidget(_wrapTestApp(
            db: ctx.db,
            repo: ctx.repo,
            home: const CycleSettingsScreen(),
            updateService: offlineService,
          ));
          await tester.pumpAndSettle();

          await tester.ensureVisible(
            find.byKey(const Key('btn_check_for_updates')),
          );
          await tester.tap(find.byKey(const Key('btn_check_for_updates')));
          await tester.pumpAndSettle();

          expect(
            find.textContaining('Tidak dapat memeriksa pembaruan'),
            findsOneWidget,
          );
        } finally {
          await _disposeTestDb(tester, ctx.db);
        }
      },
    );
  });

  group('Regression 360x800 (ID/EN & Light/Dark) — 0 overflow', () {
    for (final locale in const [Locale('id'), Locale('en')]) {
      for (final themeMode in const [ThemeMode.light, ThemeMode.dark]) {
        testWidgets(
          'CycleSettingsScreen & UpdateAvailableSheet 0 overflow (${locale.languageCode}, ${themeMode.name})',
          (tester) async {
            tester.view.physicalSize = const Size(360, 800);
            tester.view.devicePixelRatio = 1.0;
            addTearDown(() {
              tester.view.resetPhysicalSize();
              tester.view.resetDevicePixelRatio();
            });

            final ctx = await _createTestRepo();
            try {
              final longRelease = AppReleaseInfo(
                tagName: 'v1.2.0',
                versionName: '1.2.0',
                releaseTitle:
                    'Cerah v1.2.0 — Major Polish & Reliability Update',
                changelogLines: List.generate(
                  10,
                  (i) =>
                      'Improvement #${i + 1}: Longer release note item describing safe-to-spend and offline-first updates.',
                ),
                rawBody: '',
                downloadUrl:
                    'https://github.com/itsAraya/cerah/releases/download/v1.2.0/cerah-v1.2.0.apk',
                releasePageUrl:
                    'https://github.com/itsAraya/cerah/releases/tag/v1.2.0',
                publishedAtIso: '2026-11-30T10:00:00Z',
              );

              final service = AppUpdateService(
                currentVersionOverride: '1.0.0',
                debugIsAndroidOverride: false,
              );

              await tester.pumpWidget(_wrapTestApp(
                db: ctx.db,
                repo: ctx.repo,
                home: const CycleSettingsScreen(),
                updateService: service,
                themeMode: themeMode,
                locale: locale,
              ));
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);

              // Render UpdateAvailableSheet secara langsung di dalam bottom sheet
              await tester.pumpWidget(_wrapTestApp(
                db: ctx.db,
                repo: ctx.repo,
                home: Scaffold(
                  body: Align(
                    alignment: Alignment.bottomCenter,
                    child: UpdateAvailableSheet(
                      currentVersion: '1.0.0',
                      release: longRelease,
                    ),
                  ),
                ),
                updateService: service,
                themeMode: themeMode,
                locale: locale,
              ));
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
              expect(
                find.byKey(const Key('update_available_sheet')),
                findsOneWidget,
              );
              expect(find.text('v1.0.0 → v1.2.0'), findsOneWidget);
            } finally {
              await _disposeTestDb(tester, ctx.db);
            }
          },
        );
      }
    }
  });
}
