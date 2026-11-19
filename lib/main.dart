import 'dart:io';

import 'package:device_preview/device_preview.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/database/app_database.dart';
import 'core/engine/recalculation_engine.dart';
import 'core/providers/finance_providers.dart';
import 'core/repositories/finance_repository.dart';
import 'core/theme/app_theme.dart';
import 'features/home/presentation/home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Gunakan 1 instance AppDatabase tunggal agar Drift tidak membuka koneksi ganda.
  final db = AppDatabase();
  const engine = RecalculationEngine();
  final repository = FinanceRepository(db: db, engine: engine);

  // Inisialisasi database dan seeder otomatis jika masih kosong.
  await repository.initialize();

  final isDesktopPreview =
      !kIsWeb && (Platform.isWindows || Platform.isMacOS || Platform.isLinux);

  runApp(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        recalculationEngineProvider.overrideWithValue(engine),
        financeRepositoryProvider.overrideWithValue(repository),
      ],
      child: DevicePreview(
        enabled: !kReleaseMode && isDesktopPreview,
        builder: (context) => const CerahApp(),
      ),
    ),
  );
}

class CerahApp extends StatelessWidget {
  const CerahApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cerah',
      debugShowCheckedModeBanner: false,
      locale: DevicePreview.locale(context),
      builder: DevicePreview.appBuilder,
      theme: AppTheme.lightTheme,
      home: const HomeScreen(),
    );
  }
}
