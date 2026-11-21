import 'dart:ui';

import 'package:cerah/core/database/app_database.dart';
import 'package:cerah/core/engine/recalculation_engine.dart';
import 'package:cerah/core/localization/app_strings.dart';
import 'package:cerah/core/models/pocket_model.dart';
import 'package:cerah/core/models/transaction_model.dart';
import 'package:cerah/core/preferences/app_preferences_provider.dart';
import 'package:cerah/core/providers/finance_providers.dart';
import 'package:cerah/core/repositories/finance_repository.dart';
import 'package:cerah/core/theme/app_colors.dart';
import 'package:cerah/core/theme/app_theme.dart';
import 'package:cerah/core/widgets/cerah_logo_theme_switch.dart';
import 'package:cerah/core/widgets/theme_circular_reveal.dart';
import 'package:cerah/features/analytics/presentation/analytics_dashboard_screen.dart';
import 'package:cerah/features/cycle_settings/presentation/cycle_settings_screen.dart';
import 'package:cerah/features/home/presentation/widgets/hero_safe_to_spend_card.dart';
import 'package:cerah/features/home/presentation/widgets/home_header.dart';
import 'package:cerah/features/notifications/data/notification_listener_service.dart';
import 'package:cerah/features/notifications/presentation/notification_settings_screen.dart';
import 'package:cerah/features/pockets/presentation/split_bill_screen.dart';
import 'package:cerah/features/scanner/presentation/receipt_scanner_screen.dart';
import 'package:cerah/main.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const fixedNow = 1700000000000;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
      'AppPreferencesNotifier loads defaults and persists ThemeMode (system/light/dark) and Locale (id/en) to SharedPreferences',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final initialLoaded = await AppPreferencesNotifier.loadFromPrefs(prefs);
    expect(initialLoaded.themeMode, equals(ThemeMode.system));
    expect(initialLoaded.locale, equals(const Locale('id')));
    expect(initialLoaded.isEnglish, isFalse);

    final notifier = AppPreferencesNotifier(
      initialState: initialLoaded,
      prefs: prefs,
    );

    // Ubah ke Dark Mode & English
    await notifier.setThemeMode(ThemeMode.dark);
    await notifier.setLocale(const Locale('en'));

    expect(notifier.state.themeMode, equals(ThemeMode.dark));
    expect(notifier.state.locale, equals(const Locale('en')));
    expect(notifier.state.isEnglish, isTrue);

    // Pastikan tersimpan di SharedPreferences dan dapat dimuat ulang
    final reloaded = await AppPreferencesNotifier.loadFromPrefs(prefs);
    expect(reloaded.themeMode, equals(ThemeMode.dark));
    expect(reloaded.locale, equals(const Locale('en')));

    // Ubah kembali ke Light Mode & Bahasa Indonesia
    await notifier.setThemeMode(ThemeMode.light);
    await notifier.setLocale(const Locale('id'));
    final reloadedLightId = await AppPreferencesNotifier.loadFromPrefs(prefs);
    expect(reloadedLightId.themeMode, equals(ThemeMode.light));
    expect(reloadedLightId.locale, equals(const Locale('id')));

    // Uji toggleLightDark tidak pernah masuk ke ThemeMode.system
    await notifier.setThemeMode(ThemeMode.system);
    await notifier.toggleLightDark(isCurrentlyDark: false);
    expect(notifier.state.themeMode, equals(ThemeMode.dark));
    await notifier.toggleLightDark(isCurrentlyDark: true);
    expect(notifier.state.themeMode, equals(ThemeMode.light));

    // Verifikasi global chipTheme.side == BorderSide.none pada Light & Dark Theme
    expect(AppTheme.lightTheme.chipTheme.side, equals(BorderSide.none));
    expect(AppTheme.darkTheme.chipTheme.side, equals(BorderSide.none));
  });

  testWidgets(
      'HeroSafeToSpendCard triggers shining sheen animation on tap and mouse hover and disposes cleanly without ticker leaks',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const engine = RecalculationEngine();
    final repo = FinanceRepository(db: db, engine: engine);
    await repo.initialize(currentTimestamp: fixedNow);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          recalculationEngineProvider.overrideWithValue(engine),
          financeRepositoryProvider.overrideWithValue(repo),
          currentTimeProvider.overrideWithValue(fixedNow),
        ],
        child: const CerahApp(),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Verifikasi logo interaktif vektor tampil di HomeHeader
    expect(find.byKey(const Key('btn_logo_theme_toggle')), findsOneWidget);

    // 2. Verifikasi posisi awal shining layer = 0.0
    double readSheenProgress() {
      final paintWidget = tester.widget<CustomPaint>(
        find.byKey(const Key('hero_shining_sheen_layer')),
      );
      final painter = paintWidget.painter! as HeroDiagonalSheenPainter;
      return painter.progress;
    }

    expect(readSheenProgress(), equals(0.0));

    // 3. Tap pada HeroSafeToSpendCard memicu animasi shining
    await tester.tap(find.byKey(const Key('hero_safe_to_spend_tap_target')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));
    final midTapProgress = readSheenProgress();
    expect(midTapProgress, greaterThan(0.15));

    // Tap beruntun saat animasi masih berjalan aman & tidak crash
    await tester.tap(find.byKey(const Key('hero_safe_to_spend_tap_target')));
    await tester.pumpAndSettle();
    expect(readSheenProgress(), equals(0.0));

    // 4. Hover mouse (Desktop) memicu animasi shining
    final mouseGesture = await tester.createGesture(
      kind: PointerDeviceKind.mouse,
    );
    await mouseGesture.addPointer(location: Offset.zero);
    addTearDown(mouseGesture.removePointer);

    final heroCenter = tester.getCenter(
      find.byKey(const Key('hero_safe_to_spend_mouse_region')),
    );
    await mouseGesture.moveTo(heroCenter);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));
    expect(readSheenProgress(), greaterThan(0.15));

    await tester.pumpAndSettle();
    expect(readSheenProgress(), equals(0.0));

    // 5. Unmount widget tree untuk memastikan AnimationController.dispose() bersih tanpa ticker leak
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();

    await db.close();
  });

  testWidgets(
      'Switching ThemeMode (Light/Dark/System) and Locale (id/en) in CycleSettingsScreen reactively updates HomeScreen and Deficit Dark Theme',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const engine = RecalculationEngine();
    final repo = FinanceRepository(db: db, engine: engine);
    await repo.initialize(currentTimestamp: fixedNow);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          recalculationEngineProvider.overrideWithValue(engine),
          financeRepositoryProvider.overrideWithValue(repo),
          currentTimeProvider.overrideWithValue(fixedNow),
        ],
        child: const CerahApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Default bahasa Indonesia
    expect(find.text('Uang Bebas Pakai'), findsOneWidget);
    expect(find.text('Kantong'), findsOneWidget);
    expect(find.text('Transaksi Terakhir'), findsOneWidget);
    expect(find.text('Hari 1/14'), findsOneWidget);
    expect(find.text('Sisa 14 hr'), findsOneWidget);

    // Buka halaman Pengaturan dengan mengetuk indikator siklus langsung
    await tester.tap(find.byKey(const Key('cycle_status_indicator')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('appearance_and_language_card')), findsOneWidget);
    expect(find.text('Tampilan & Tema'), findsOneWidget);
    expect(find.text('Bahasa'), findsOneWidget);

    // Pilih tema Gelap (Dark) dan bahasa Inggris (English)
    await tester.tap(find.byKey(const Key('theme_mode_dark')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('locale_en')));
    await tester.pumpAndSettle();

    // Verifikasi teks halaman Pengaturan langsung berubah ke Bahasa Inggris
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Appearance & Theme'), findsOneWidget);
    expect(find.text('Income Cycle Duration'), findsOneWidget);
    expect(find.text('Save Cycle Settings'), findsOneWidget);

    // Kembali ke HomeScreen
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Verifikasi HomeScreen tampil dalam Bahasa Inggris & Dark Mode
    expect(find.text('Safe-to-Spend'), findsOneWidget);
    expect(find.text('Today\'s safe limit: Rp 0 / day'), findsOneWidget);
    expect(find.text('Pockets'), findsOneWidget);
    expect(find.text('Recent Transactions'), findsOneWidget);
    expect(find.text('Record'), findsOneWidget);
    expect(find.text('Day 1/14'), findsOneWidget);
    expect(find.text('14d left'), findsOneWidget);

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(scaffold.backgroundColor, equals(AppColors.darkBackgroundCanvas));

    // Buat kondisi defisit dan verifikasi warna defisit Dark Mode (#3B1220 / #FB7185)
    await repo.createPocket(
      const PocketModel(
        id: 'pocket_deficit_dark',
        name: 'Emergency Lock',
        icon: 'savings',
        behaviorType: 'SINKING_FUND',
        targetAmount: 100000,
        allocatedAmount: 100000,
        isActive: true,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('BUDGET DEFICIT'), findsOneWidget);
    expect(find.text('CHECK POCKETS'), findsOneWidget);
    final heroContainer = tester.widget<Container>(
      find.byKey(const Key('hero_safe_to_spend_card')),
    );
    final decoration = heroContainer.decoration! as BoxDecoration;
    expect(decoration.color, equals(AppColors.darkDeficitBackground));

    await db.close();
  });

  testWidgets(
      'Renders with 0 overflow on narrow 360x800 screen across both languages (id & en) and both themes (Light & Dark) with large millions amounts',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const engine = RecalculationEngine();
    final repo = FinanceRepository(db: db, engine: engine);
    await repo.initialize(currentTimestamp: fixedNow);

    // Pemasukan ratusan juta agar kapsul batas harian bernominal jutaan (Rp 10.714.285 / hari)
    await repo.recordTransaction(
      const TransactionModel(
        id: 'tx_large_income',
        type: 'INCOME',
        amount: 150000000,
        accountId: 'account_bank_jago',
        categoryId: 'cat_gaji',
        merchantOrNote: 'Bonus Tahunan',
        isPrimaryIncome: true,
        timestamp: fixedNow,
      ),
    );
    await repo.createPocket(
      const PocketModel(
        id: 'pocket_debt',
        name: 'Cicilan Motor',
        icon: 'handshake',
        behaviorType: PocketModel.behaviorDebtPayable,
        targetAmount: 5000000,
        allocatedAmount: 2500000,
        isActive: true,
      ),
    );
    await repo.createPocket(
      const PocketModel(
        id: 'pocket_receivable',
        name: 'Talangan Kantor',
        icon: 'handshake',
        behaviorType: PocketModel.behaviorDebtReceivable,
        targetAmount: 0,
        allocatedAmount: 1750000,
        isActive: true,
      ),
    );

    final prefsNotifier = AppPreferencesNotifier();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          recalculationEngineProvider.overrideWithValue(engine),
          financeRepositoryProvider.overrideWithValue(repo),
          currentTimeProvider.overrideWithValue(fixedNow),
          appPreferencesProvider.overrideWith((ref) => prefsNotifier),
        ],
        child: const CerahApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Kombinasi 2: ID + Dark Mode
    await prefsNotifier.setThemeMode(ThemeMode.dark);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Kombinasi 3: EN + Dark Mode
    await prefsNotifier.setLocale(const Locale('en'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      find.text('Today\'s safe limit: Rp 10.535.714 / day'),
      findsOneWidget,
    );

    // Kombinasi 4: EN + Light Mode
    await prefsNotifier.setThemeMode(ThemeMode.light);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Navigasi ke CycleSettingsScreen pada 360x800 dalam bahasa Inggris
    await tester.tap(find.byKey(const Key('btn_cycle_settings')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await db.close();
  });

  testWidgets(
      'CycleProgressRing calculates dynamic arc progress accurately for 1/14, 7/14 (0.5), 14/14 (1.0), and 15/30 (0.5)',
      (tester) async {
    expect(CycleProgressRing.computeProgress(1, 14), closeTo(1 / 14, 1e-6));
    expect(CycleProgressRing.computeProgress(7, 14), closeTo(0.5, 1e-6));
    expect(CycleProgressRing.computeProgress(14, 14), closeTo(1.0, 1e-6));
    expect(CycleProgressRing.computeProgress(20, 14), closeTo(1.0, 1e-6));
    expect(CycleProgressRing.computeProgress(15, 30), closeTo(0.5, 1e-6));

    double readRingPainterProgress() {
      final paintWidget = tester.widget<CustomPaint>(
        find.byKey(const Key('cycle_progress_ring_paint')),
      );
      final painter = paintWidget.painter! as CycleProgressRingPainter;
      return painter.progress;
    }

    // 1. Hari ke-1 dari 14 -> 1/14
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CycleProgressRing(currentDay: 1, cycleDurationDays: 14),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(readRingPainterProgress(), closeTo(1 / 14, 1e-6));

    // 2. Hari ke-7 dari 14 -> 0.5 (setengah lingkaran)
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CycleProgressRing(currentDay: 7, cycleDurationDays: 14),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(readRingPainterProgress(), closeTo(0.5, 1e-6));

    // 3. Hari ke-14 dari 14 -> 1.0 (lingkaran penuh)
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CycleProgressRing(currentDay: 14, cycleDurationDays: 14),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(readRingPainterProgress(), closeTo(1.0, 1e-6));

    // 4. Siklus 30 hari, hari ke-15 -> 0.5
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CycleProgressRing(currentDay: 15, cycleDurationDays: 30),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(readRingPainterProgress(), closeTo(0.5, 1e-6));
  });

  testWidgets(
      'CerahLogoThemeSwitch toggles Light <-> Dark with 2-phase sun-moon animation, switches directly from System mode, keeps all 3 Settings options, and disposes cleanly',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const engine = RecalculationEngine();
    final repo = FinanceRepository(db: db, engine: engine);
    await repo.initialize(currentTimestamp: fixedNow);

    // Default ThemeMode.system dengan platformBrightness = light
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    final prefsNotifier = AppPreferencesNotifier(
      initialState: const AppPreferencesState(
        themeMode: ThemeMode.system,
        locale: Locale('id'),
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          recalculationEngineProvider.overrideWithValue(engine),
          financeRepositoryProvider.overrideWithValue(repo),
          currentTimeProvider.overrideWithValue(fixedNow),
          appPreferencesProvider.overrideWith((ref) => prefsNotifier),
        ],
        child: const CerahApp(),
      ),
    );
    await tester.pumpAndSettle();

    double readLogoProgress() {
      final paintWidget = tester.widget<CustomPaint>(
        find.byKey(const Key('cerah_logo_vector_paint')),
      );
      final painter = paintWidget.painter! as CerahLogoPainter;
      return painter.progress;
    }

    // Awal: ThemeMode.system + OS light -> progress = 0.0 (matahari)
    expect(prefsNotifier.state.themeMode, equals(ThemeMode.system));
    expect(readLogoProgress(), equals(0.0));

    // Tap 1 (dari System/Light) -> langsung ke ThemeMode.dark & animasi ke bulan (1.0)
    await tester.tap(find.byKey(const Key('btn_logo_theme_toggle')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(prefsNotifier.state.themeMode, equals(ThemeMode.dark));
    expect(readLogoProgress(), greaterThan(0.1));
    expect(readLogoProgress(), lessThan(1.0));
    await tester.pumpAndSettle();
    expect(readLogoProgress(), equals(1.0));

    // Tap 2 (dari Dark) -> langsung ke ThemeMode.light & animasi kembali ke matahari (0.0)
    await tester.tap(find.byKey(const Key('btn_logo_theme_toggle')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(prefsNotifier.state.themeMode, equals(ThemeMode.light));
    expect(readLogoProgress(), greaterThan(0.0));
    expect(readLogoProgress(), lessThan(0.9));
    await tester.pumpAndSettle();
    expect(readLogoProgress(), equals(0.0));

    // Uji System + OS dark -> tap logo langsung ke ThemeMode.light
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await prefsNotifier.setThemeMode(ThemeMode.system);
    await tester.pumpAndSettle();
    expect(readLogoProgress(), equals(1.0));

    await tester.tap(find.byKey(const Key('btn_logo_theme_toggle')));
    await tester.pumpAndSettle();
    expect(prefsNotifier.state.themeMode, equals(ThemeMode.light));
    expect(readLogoProgress(), equals(0.0));

    // Pastikan di halaman Settings ketiga opsi tema tetap tersedia (Light, Dark, System)
    await tester.tap(find.byKey(const Key('btn_cycle_settings')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('theme_mode_light')), findsOneWidget);
    expect(find.byKey(const Key('theme_mode_dark')), findsOneWidget);
    expect(find.byKey(const Key('theme_mode_system')), findsOneWidget);

    // Unmount widget tree -> pastikan AnimationController dispose bersih tanpa ticker leak
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();

    await db.close();
  });

  testWidgets(
      'CerahLogoThemeSwitch luminous halo ring responds to mouse hover bloom and preserves cloudBottomFactor without pumpAndSettle timeout',
      (tester) async {
    expect(CerahLogoThemeSwitch.cloudBottomFactor, equals(0.87));

    var isDark = false;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          return MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
            home: Scaffold(
              body: Center(
                child: CerahLogoThemeSwitch(
                  key: const Key('test_luminous_logo'),
                  size: 44,
                  onToggle: () => setState(() => isDark = !isDark),
                ),
              ),
            ),
          );
        },
      ),
    );
    await tester.pumpAndSettle();

    CerahLogoPainter readPainter() {
      final paintWidget = tester.widget<CustomPaint>(
        find.byKey(const Key('cerah_logo_vector_paint')),
      );
      return paintWidget.painter! as CerahLogoPainter;
    }

    expect(readPainter().progress, equals(0.0));
    expect(readPainter().hoverProgress, equals(0.0));

    // Simulasikan hover di Desktop -> hoverProgress bloom ke 1.0 tanpa timeout pumpAndSettle
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await tester.pump();

    await gesture.moveTo(tester.getCenter(find.byKey(const Key('test_luminous_logo'))));
    await tester.pumpAndSettle();
    expect(readPainter().hoverProgress, equals(1.0));

    // Toggle ke Dark Mode (Bulan dengan halo biru-es) -> settle bersih tanpa timeout
    await tester.tap(find.byKey(const Key('test_luminous_logo')));
    await tester.pumpAndSettle();
    expect(readPainter().progress, equals(1.0));
    expect(readPainter().isDarkSurface, isTrue);

    // Keluar hover -> hoverProgress kembali 0.0
    await gesture.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    expect(readPainter().hoverProgress, equals(0.0));

    // Unmount bersih tanpa ticker leak
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets(
      'ThemeCircularRevealScope triggers 650ms circular reveal from CerahLogoThemeSwitch, ignores double tap, respects disableAnimations, and disposes cleanly without ticker leaks',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const engine = RecalculationEngine();
    final repo = FinanceRepository(db: db, engine: engine);
    await repo.initialize(currentTimestamp: fixedNow);

    final prefsNotifier = AppPreferencesNotifier(
      initialState: const AppPreferencesState(
        themeMode: ThemeMode.light,
        locale: Locale('id'),
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          recalculationEngineProvider.overrideWithValue(engine),
          financeRepositoryProvider.overrideWithValue(repo),
          currentTimeProvider.overrideWithValue(fixedNow),
          appPreferencesProvider.overrideWith((ref) => prefsNotifier),
        ],
        child: const CerahApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ThemeCircularRevealScope), findsOneWidget);
    expect(find.byKey(const Key('theme_circular_reveal_overlay')), findsNothing);

    // Tap logo -> Light -> Dark memicu overlay Circular Reveal (clip + wave)
    await tester.tap(find.byKey(const Key('btn_logo_theme_toggle')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));

    expect(prefsNotifier.state.themeMode, equals(ThemeMode.dark));
    expect(
      find.byKey(const Key('theme_circular_reveal_overlay')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('theme_circular_reveal_clip')), findsOneWidget);
    expect(find.byKey(const Key('theme_circular_reveal_wave')), findsOneWidget);

    // Tap ganda saat animasi masih berjalan harus diabaikan (tema tetap dark)
    await tester.tap(find.byKey(const Key('btn_logo_theme_toggle')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(prefsNotifier.state.themeMode, equals(ThemeMode.dark));

    // Setelah animasi 650ms selesai, overlay & snapshot dibersihkan tuntas
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('theme_circular_reveal_overlay')), findsNothing);
    expect(prefsNotifier.state.themeMode, equals(ThemeMode.dark));

    // Tap kembali -> Dark -> Light juga memicu circular reveal & settle bersih
    await tester.tap(find.byKey(const Key('btn_logo_theme_toggle')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    expect(prefsNotifier.state.themeMode, equals(ThemeMode.light));
    expect(
      find.byKey(const Key('theme_circular_reveal_overlay')),
      findsOneWidget,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('theme_circular_reveal_overlay')), findsNothing);

    // Unmount bersih tanpa ticker leak
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();

    // Uji mode aksesibilitas disableAnimations: langsung toggle tanpa overlay reveal
    var toggleCount = 0;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          home: ThemeCircularRevealScope(
            child: Scaffold(
              body: Center(
                child: CerahLogoThemeSwitch(
                  key: const Key('reduced_motion_logo'),
                  onToggle: () => toggleCount++,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('reduced_motion_logo')));
    await tester.pump();
    expect(toggleCount, equals(1));
    expect(find.byKey(const Key('theme_circular_reveal_overlay')), findsNothing);
    await tester.pumpAndSettle();

    await db.close();
  });

  testWidgets(
      'All AppBar titles fit cleanly with 0 overflow and 0 ellipsis truncation at 360x800 across ID/EN and Light/Dark themes',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    // Verifikasi standarisasi global appBarTheme di Light & Dark Theme
    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      expect(theme.appBarTheme.titleSpacing, equals(4));
      expect(theme.appBarTheme.titleTextStyle?.fontSize, equals(18.5));
      expect(theme.appBarTheme.titleTextStyle?.fontWeight, equals(FontWeight.w700));
      expect(theme.appBarTheme.titleTextStyle?.letterSpacing, equals(-0.2));
    }

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const engine = RecalculationEngine();
    final repo = FinanceRepository(db: db, engine: engine);
    await repo.initialize(currentTimestamp: fixedNow);
    final desktopNotifService =
        NotificationListenerService(debugIsAndroidOverride: false);

    final screens = <({
      Widget Function() builder,
      String idTitle,
      String enTitle,
    })>[
      (
        builder: () => const NotificationSettingsScreen(),
        idTitle: 'Notifikasi Bank',
        enTitle: 'Bank Notifications',
      ),
      (
        builder: () => const AnalyticsDashboardScreen(),
        idTitle: 'Analitik',
        enTitle: 'Analytics',
      ),
      (
        builder: () => const CycleSettingsScreen(),
        idTitle: 'Pengaturan',
        enTitle: 'Settings',
      ),
      (
        builder: () => const ReceiptScannerScreen(),
        idTitle: 'Pindai Struk',
        enTitle: 'Scan Receipt',
      ),
      (
        builder: () => const SplitBillScreen(),
        idTitle: 'Patungan',
        enTitle: 'Split Bill',
      ),
    ];

    for (final locale in [const Locale('id'), const Locale('en')]) {
      for (final isDark in [false, true]) {
        for (final entry in screens) {
          final expectedTitle =
              locale.languageCode == 'en' ? entry.enTitle : entry.idTitle;
          final prefsNotifier = AppPreferencesNotifier(
            initialState: AppPreferencesState(
              themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
              locale: locale,
            ),
          );

          // Simulasikan halaman hasil push agar leading BackButton (56dp) ikut terhitung
          await tester.pumpWidget(
            ProviderScope(
              key: ValueKey('${locale.languageCode}_${isDark}_${entry.enTitle}'),
              overrides: [
                appDatabaseProvider.overrideWithValue(db),
                recalculationEngineProvider.overrideWithValue(engine),
                financeRepositoryProvider.overrideWithValue(repo),
                currentTimeProvider.overrideWithValue(fixedNow),
                transactionClockProvider.overrideWithValue(() => fixedNow),
                notificationListenerServiceProvider
                    .overrideWithValue(desktopNotifService),
                appPreferencesProvider.overrideWith((_) => prefsNotifier),
              ],
              child: MaterialApp(
                theme: AppTheme.lightTheme,
                darkTheme: AppTheme.darkTheme,
                themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
                locale: locale,
                supportedLocales: AppStrings.supportedLocales,
                localizationsDelegates: AppStrings.localizationsDelegates,
                home: Navigator(
                  pages: [
                    const MaterialPage<void>(child: Scaffold()),
                    MaterialPage<void>(child: entry.builder()),
                  ],
                  onDidRemovePage: (_) {},
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          final appBarTitleFinder = find.descendant(
            of: find.byType(AppBar),
            matching: find.text(expectedTitle),
          );
          expect(
            appBarTitleFinder,
            findsOneWidget,
            reason:
                'Expected AppBar title "$expectedTitle" (${locale.languageCode}, dark=$isDark)',
          );

          // Verifikasi tidak ada override fontSize lokal & properti overflow aman terpasang
          final titleWidget = tester.widget<Text>(appBarTitleFinder);
          expect(titleWidget.style, isNull);
          expect(titleWidget.maxLines, equals(1));
          expect(titleWidget.overflow, equals(TextOverflow.ellipsis));

          // Verifikasi ruang lebar slot AppBar pada 360x800 mencukupi tanpa elipsis
          // (Cat: flutter_test memakai font Ahem 1.0em persegi per huruf, sehingga
          // kita memverifikasi constraints.maxWidth slot aktual terhadap batas atas
          // lebar font proporsional w700 18.5sp sebesar 0.62em/karakter + margin lega).
          final titleElement = tester.element(appBarTitleFinder);
          final renderBox = titleElement.renderObject! as RenderBox;
          final availableSlotWidth = renderBox.constraints.maxWidth;
          final defaultStyle = DefaultTextStyle.of(titleElement).style;
          expect(defaultStyle.fontSize, equals(18.5));

          final estimatedProportionalWidth =
              expectedTitle.length * (18.5 * 0.62);
          expect(
            estimatedProportionalWidth + 24.0,
            lessThanOrEqualTo(availableSlotWidth),
            reason:
                'AppBar title "$expectedTitle" too wide for 360x800 slot (est=$estimatedProportionalWidth, available=$availableSlotWidth)',
          );
        }
      }
    }

    await db.close();
  });
}
