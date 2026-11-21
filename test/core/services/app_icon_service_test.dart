import 'package:cerah/core/database/app_database.dart';
import 'package:cerah/core/engine/recalculation_engine.dart';
import 'package:cerah/core/preferences/app_preferences_provider.dart';
import 'package:cerah/core/providers/finance_providers.dart';
import 'package:cerah/core/repositories/finance_repository.dart';
import 'package:cerah/core/services/app_icon_service.dart';
import 'package:cerah/main.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const fixedNow = 1700000000000;
  const appIconChannel = MethodChannel(AppIconService.channelName);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(appIconChannel, null);
  });

  group('AppIconService Unit Tests', () {
    test(
        'Non-Android guard returns false cleanly without invoking MethodChannel',
        () async {
      var invoked = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(appIconChannel, (_) async {
        invoked = true;
        return true;
      });

      final desktopService = AppIconService(debugIsAndroidOverride: false);

      expect(desktopService.isAndroidPlatform, isFalse);
      expect(await desktopService.syncLauncherIcon(isDark: true), isFalse);
      expect(await desktopService.syncLauncherIcon(isDark: false), isFalse);
      expect(desktopService.lastSyncedIsDark, isNull);
      expect(invoked, isFalse);
    });

    test(
        'Android mode deduplicates repeated syncLauncherIcon calls and syncs on Light -> Dark -> Light transitions',
        () async {
      final syncedValues = <bool>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(appIconChannel, (call) async {
        expect(call.method, equals('syncLauncherIcon'));
        final args = call.arguments as Map<Object?, Object?>;
        syncedValues.add(args['isDark'] as bool);
        return true;
      });

      final androidService = AppIconService(debugIsAndroidOverride: true);

      // 1. Sync awal Light -> terkirim
      expect(await androidService.syncLauncherIcon(isDark: false), isTrue);
      expect(syncedValues, equals([false]));

      // 2. Nilai sama Light -> dideduplikasi (tidak memanggil channel)
      expect(await androidService.syncLauncherIcon(isDark: false), isFalse);
      expect(syncedValues, equals([false]));

      // 3. Berubah ke Dark -> terkirim
      expect(await androidService.syncLauncherIcon(isDark: true), isTrue);
      expect(syncedValues, equals([false, true]));

      // 4. Nilai sama Dark -> dideduplikasi
      expect(await androidService.syncLauncherIcon(isDark: true), isFalse);
      expect(syncedValues, equals([false, true]));

      // 5. Kembali ke Light -> terkirim
      expect(await androidService.syncLauncherIcon(isDark: false), isTrue);
      expect(syncedValues, equals([false, true, false]));
      expect(androidService.lastSyncedIsDark, isFalse);
    });

    test(
        'Handles MissingPluginException and PlatformException safely without crashing',
        () async {
      final androidService = AppIconService(debugIsAndroidOverride: true);

      // Tanpa mock handler -> MissingPluginException ditangani aman
      expect(await androidService.syncLauncherIcon(isDark: true), isFalse);
      expect(androidService.lastSyncedIsDark, isNull);

      // PlatformException ditangani aman
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(appIconChannel, (_) async {
        throw PlatformException(code: 'ERR', message: 'simulated failure');
      });
      expect(await androidService.syncLauncherIcon(isDark: true), isFalse);
      expect(androidService.lastSyncedIsDark, isNull);
    });
  });

  group('AppIconThemeSynchronizer Integration Tests', () {
    testWidgets(
        'Syncs launcher icon reactively on CerahLogoThemeSwitch tap, Settings change, and OS brightness change in ThemeMode.system',
        (tester) async {
      final syncedValues = <bool>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(appIconChannel, (call) async {
        if (call.method == 'syncLauncherIcon') {
          final args = call.arguments as Map<Object?, Object?>;
          syncedValues.add(args['isDark'] as bool);
          return true;
        }
        return null;
      });

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      const engine = RecalculationEngine();
      final repo = FinanceRepository(db: db, engine: engine);
      await repo.initialize(currentTimestamp: fixedNow);

      final prefsNotifier = AppPreferencesNotifier(
        initialState: const AppPreferencesState(
          themeMode: ThemeMode.system,
          locale: Locale('id'),
        ),
      );
      final mockAndroidIconService =
          AppIconService(debugIsAndroidOverride: true);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            recalculationEngineProvider.overrideWithValue(engine),
            financeRepositoryProvider.overrideWithValue(repo),
            currentTimeProvider.overrideWithValue(fixedNow),
            appPreferencesProvider.overrideWith((_) => prefsNotifier),
            appIconServiceProvider.overrideWithValue(mockAndroidIconService),
          ],
          child: const CerahApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Awal: ThemeMode.system + OS Light -> sync isDark = false
      expect(syncedValues, equals([false]));

      // 1. Tap logo CerahLogoThemeSwitch -> Light -> Dark
      await tester.tap(find.byKey(const Key('btn_logo_theme_toggle')));
      await tester.pumpAndSettle();
      expect(syncedValues, equals([false, true]));

      // 2. Tap logo lagi -> Dark -> Light
      await tester.tap(find.byKey(const Key('btn_logo_theme_toggle')));
      await tester.pumpAndSettle();
      expect(syncedValues, equals([false, true, false]));

      // 3. Ubah bahasa (bukan perubahan brightness) -> tidak memicu channel duplikat
      await prefsNotifier.setLocale(const Locale('en'));
      await tester.pumpAndSettle();
      expect(syncedValues, equals([false, true, false]));

      // 4. Kembali ke ThemeMode.system lalu ubah platformBrightness OS ke Dark -> sync true
      await prefsNotifier.setThemeMode(ThemeMode.system);
      await tester.pumpAndSettle();
      expect(syncedValues, equals([false, true, false]));

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      expect(syncedValues, equals([false, true, false, true]));

      // 5. OS kembali ke Light -> sync false
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      await tester.pumpAndSettle();
      expect(syncedValues, equals([false, true, false, true, false]));

      await db.close();
    });
  });
}
