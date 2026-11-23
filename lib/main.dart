import 'dart:async';
import 'dart:io';

import 'package:device_preview/device_preview.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/database/app_database.dart';
import 'core/engine/recalculation_engine.dart';
import 'core/localization/app_strings.dart';
import 'core/preferences/app_preferences_provider.dart';
import 'core/providers/finance_providers.dart';
import 'core/repositories/finance_repository.dart';
import 'core/services/app_icon_service.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/theme_circular_reveal.dart';
import 'features/home/presentation/home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Gunakan 1 instance AppDatabase tunggal agar Drift tidak membuka koneksi ganda.
  final db = AppDatabase();
  const engine = RecalculationEngine();
  final repository = FinanceRepository(db: db, engine: engine);

  // Inisialisasi database dan seeder otomatis jika masih kosong.
  await repository.initialize();

  // Muat preferensi tema & bahasa lokal dari SharedPreferences dan sinkronkan
  // bahasa notifikasi lokal Android (aman no-op pada Desktop/Web).
  final initialPrefs = await AppPreferencesNotifier.loadFromPrefs();
  final preferencesNotifier =
      AppPreferencesNotifier(initialState: initialPrefs);
  unawaited(preferencesNotifier.syncNotificationLocale());

  final isDesktopPreview =
      !kIsWeb && (Platform.isWindows || Platform.isMacOS || Platform.isLinux);

  runApp(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        recalculationEngineProvider.overrideWithValue(engine),
        financeRepositoryProvider.overrideWithValue(repository),
        appPreferencesProvider.overrideWith(
          (ref) => preferencesNotifier,
        ),
      ],
      child: DevicePreview(
        enabled: !kReleaseMode && isDesktopPreview,
        builder: (context) => const CerahApp(),
      ),
    ),
  );
}

class CerahApp extends ConsumerWidget {
  const CerahApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(appPreferencesProvider);

    return MaterialApp(
      title: 'Cerah',
      debugShowCheckedModeBanner: false,
      locale: prefs.locale,
      supportedLocales: AppStrings.supportedLocales,
      localizationsDelegates: AppStrings.localizationsDelegates,
      builder: (context, child) {
        return DevicePreview.appBuilder(
          context,
          AppIconThemeSynchronizer(
            child: ThemeCircularRevealScope(
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        );
      },
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: prefs.themeMode,
      themeAnimationDuration: Duration.zero,
      home: const HomeScreen(),
    );
  }
}
