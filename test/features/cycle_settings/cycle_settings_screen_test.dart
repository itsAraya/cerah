import 'package:cerah/core/database/app_database.dart';
import 'package:cerah/core/engine/recalculation_engine.dart';
import 'package:cerah/core/models/pocket_model.dart';
import 'package:cerah/core/models/transaction_model.dart';
import 'package:cerah/core/providers/finance_providers.dart';
import 'package:cerah/core/repositories/finance_repository.dart';
import 'package:cerah/core/theme/app_theme.dart';
import 'package:cerah/features/home/presentation/home_screen.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final fixedNow = DateTime(2026, 2, 15).millisecondsSinceEpoch;

  Widget buildTestApp({
    required AppDatabase db,
    required RecalculationEngine engine,
    required FinanceRepository repo,
    int? nowTimestamp,
  }) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        recalculationEngineProvider.overrideWithValue(engine),
        financeRepositoryProvider.overrideWithValue(repo),
        currentTimeProvider.overrideWithValue(nowTimestamp ?? fixedNow),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: const HomeScreen(),
      ),
    );
  }

  testWidgets('HomeHeader navigates to CycleSettingsScreen and shows empty simulation state',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const engine = RecalculationEngine();
    final repo = FinanceRepository(db: db, engine: engine);
    await repo.initialize(currentTimestamp: fixedNow);

    await tester.pumpWidget(buildTestApp(db: db, engine: engine, repo: repo));
    await tester.pumpAndSettle();

    // Tap Pengaturan Siklus icon in HomeHeader
    await tester.tap(find.byKey(const Key('btn_cycle_settings')));
    await tester.pumpAndSettle();

    expect(find.text('Pengaturan Siklus'), findsOneWidget);
    expect(find.text('Durasi Siklus Pemasukan'), findsOneWidget);
    expect(find.byKey(const Key('live_simulation_empty_state')), findsOneWidget);
    expect(find.text('Belum Ada Pocket Kewajiban Aktif'), findsOneWidget);

    // Default mode EVENT_DRIVEN -> fixed_day_picker tidak tampil
    expect(find.byKey(const Key('fixed_day_picker')), findsNothing);

    await db.close();
  });

  testWidgets('Live Simulation Preview updates real-time on preset 14/30 and custom 23 days',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const engine = RecalculationEngine();
    final repo = FinanceRepository(db: db, engine: engine);
    await repo.initialize(currentTimestamp: fixedNow);

    await repo.createPocket(
      const PocketModel(
        id: 'pocket_kakak',
        name: 'Kirim Kakak',
        icon: 'family_restroom',
        behaviorType: 'FIXED_COMMITMENT',
        targetAmount: 200000,
        allocatedAmount: 0,
        allocationRule: 'AUTO_BY_CYCLE',
        isActive: true,
      ),
    );
    await repo.createPocket(
      const PocketModel(
        id: 'pocket_servis',
        name: 'Servis Laptop',
        icon: 'build',
        behaviorType: 'SINKING_FUND',
        targetAmount: 300000,
        allocatedAmount: 0,
        allocationRule: 'AUTO_BY_CYCLE',
        isActive: true,
      ),
    );
    // Pocket akrual PayLater murni (targetAmount == 0) tidak boleh masuk simulasi potongan
    await repo.createPocket(
      const PocketModel(
        id: 'pocket_paylater',
        name: 'Cadangan PayLater',
        icon: 'credit_card',
        behaviorType: 'INSTALLMENT_RESERVE',
        targetAmount: 0,
        allocatedAmount: 0,
        allocationRule: 'AUTO_BY_CYCLE',
        isActive: true,
      ),
    );

    await tester.pumpWidget(buildTestApp(db: db, engine: engine, repo: repo));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('btn_cycle_settings')));
    await tester.pumpAndSettle();

    // Awal 14 hari -> 50%: Kakak Rp 100.000, Servis Rp 150.000, Total Rp 250.000
    expect(find.text('Kirim Kakak'), findsOneWidget);
    expect(find.text('Servis Laptop'), findsOneWidget);
    expect(find.text('Cadangan PayLater'), findsNothing);
    expect(find.text('Rp 100.000'), findsOneWidget);
    expect(find.text('Rp 150.000'), findsOneWidget);
    expect(find.text('Rp 250.000'), findsOneWidget);

    // Pilih preset 30 Hari -> 100%: Kakak Rp 200.000, Servis Rp 300.000, Total Rp 500.000
    await tester.ensureVisible(find.byKey(const Key('preset_30_days')));
    await tester.tap(find.byKey(const Key('preset_30_days')));
    await tester.pumpAndSettle();
    expect(find.text('Rp 200.000'), findsOneWidget);
    expect(find.text('Rp 300.000'), findsOneWidget);
    expect(find.text('Rp 500.000'), findsOneWidget);

    // Input angka kustom 23 Hari -> Kakak (200000*23)~/30 = 153.333, Servis 230.000, Total 383.333
    await tester.enterText(find.byKey(const Key('input_cycle_duration')), '23');
    await tester.pumpAndSettle();
    expect(find.text('Rp 153.333'), findsOneWidget);
    expect(find.text('Rp 230.000'), findsOneWidget);
    expect(find.text('Rp 383.333'), findsOneWidget);

    // Validasi input tidak valid (0 atau > 365) menonaktifkan tombol Simpan
    await tester.enterText(find.byKey(const Key('input_cycle_duration')), '0');
    await tester.pumpAndSettle();
    expect(find.text('Masukkan angka antara 1 sampai 365 hari'), findsOneWidget);
    final disabledBtn0 = tester.widget<FilledButton>(
      find.byKey(const Key('btn_save_cycle_settings')),
    );
    expect(disabledBtn0.onPressed, isNull);

    await tester.enterText(find.byKey(const Key('input_cycle_duration')), '400');
    await tester.pumpAndSettle();
    final disabledBtn400 = tester.widget<FilledButton>(
      find.byKey(const Key('btn_save_cycle_settings')),
    );
    expect(disabledBtn400.onPressed, isNull);

    await db.close();
  });

  testWidgets('Saving cycle settings reactively updates HomeHeader and Hero Daily_Spending_Limit',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const engine = RecalculationEngine();
    final repo = FinanceRepository(db: db, engine: engine);
    await repo.initialize(currentTimestamp: fixedNow);

    // Saldo liquid Rp 300.000 -> 14 hari = Rp 21.428/hari; jika diubah ke 30 hari = Rp 10.000/hari
    await repo.recordTransaction(
      TransactionModel(
        id: 'tx_seed',
        type: 'INCOME',
        amount: 300000,
        accountId: 'account_bank_jago',
        categoryId: 'cat_gaji',
        merchantOrNote: 'Gaji',
        isPrimaryIncome: true,
        timestamp: fixedNow,
      ),
    );

    await tester.pumpWidget(buildTestApp(db: db, engine: engine, repo: repo));
    await tester.pumpAndSettle();

    expect(find.text('Hari 1/14'), findsOneWidget);
    expect(find.text('Sisa 14 hr'), findsOneWidget);
    expect(find.text('Batas aman hari ini: Rp 21.428 / hari'), findsOneWidget);

    // Buka CycleSettingsScreen, pilih 30 Hari, lalu Simpan
    await tester.tap(find.byKey(const Key('btn_cycle_settings')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('preset_30_days')));
    await tester.tap(find.byKey(const Key('preset_30_days')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('btn_save_cycle_settings')));
    await tester.pumpAndSettle();

    // Kembali ke HomeScreen -> badge siklus & batas harian langsung ter-update reaktif
    expect(find.text('Hari 1/30'), findsOneWidget);
    expect(find.text('Sisa 30 hr'), findsOneWidget);
    expect(find.text('Batas aman hari ini: Rp 10.000 / hari'), findsOneWidget);

    await db.close();
  });

  testWidgets('Switching to FIXED_DATE shows day picker and persists February 31 edge-case',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const engine = RecalculationEngine();
    final repo = FinanceRepository(db: db, engine: engine);
    await repo.initialize(currentTimestamp: fixedNow); // 15 Feb 2026

    await tester.pumpWidget(buildTestApp(db: db, engine: engine, repo: repo));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('btn_cycle_settings')));
    await tester.pumpAndSettle();

    // Pilih mode FIXED_DATE
    await tester.ensureVisible(find.byKey(const Key('mode_fixed_date')));
    await tester.tap(find.byKey(const Key('mode_fixed_date')));
    await tester.pumpAndSettle();

    // Pemilih tanggal 1-31 tampil
    expect(find.byKey(const Key('fixed_day_picker')), findsOneWidget);

    // Pilih tanggal 31
    await tester.ensureVisible(find.byKey(const Key('fixed_day_picker')));
    await tester.tap(find.byKey(const Key('fixed_day_picker')));
    await tester.pumpAndSettle();

    final day31Item = find.text('Tanggal 31 setiap bulan').last;
    await tester.scrollUntilVisible(
      day31Item,
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(day31Item);
    await tester.pumpAndSettle();

    // Catatan penyesuaian bulan pendek tampil untuk tgl >= 29
    expect(
      find.textContaining('otomatis disesuaikan ke hari terakhir bulan tersebut'),
      findsOneWidget,
    );

    // Simpan
    await tester.tap(find.byKey(const Key('btn_save_cycle_settings')));
    await tester.pumpAndSettle();

    // Verifikasi persistensi di SQLite: 15 Feb 2026 dengan fixedDay=31 -> 31 Jan 2026 s.d. 28 Feb 2026
    final saved = await repo.getCycleSettings();
    expect(saved.triggerMode, equals('FIXED_DATE'));
    expect(saved.fixedDayOfMonth, equals(31));
    expect(saved.activeCycleStart, equals(DateTime(2026, 1, 31).millisecondsSinceEpoch));
    expect(saved.activeCycleEnd, equals(DateTime(2026, 2, 28).millisecondsSinceEpoch));

    await db.close();
  });

  testWidgets(
      'Editable Active Cycle Start (Lupa Recycle): memilih 3 hari lalu memperbarui CycleProgressRing (Hari 4/14, Sisa 11 hr) & Daily_Spending_Limit secara reaktif',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const engine = RecalculationEngine();
    final repo = FinanceRepository(db: db, engine: engine);
    await repo.initialize(currentTimestamp: fixedNow);

    // Saldo Rp 220.000 -> pada sisa 14 hari = Rp 15.714/hari; jika dimundurkan 3 hari (sisa 11 hari) = Rp 20.000/hari
    await repo.recordTransaction(
      TransactionModel(
        id: 'tx_seed_cycle_edit',
        type: 'INCOME',
        amount: 220000,
        accountId: 'account_bank_jago',
        categoryId: 'cat_gaji',
        isPrimaryIncome: true,
        timestamp: fixedNow,
      ),
    );

    await tester.pumpWidget(buildTestApp(db: db, engine: engine, repo: repo));
    await tester.pumpAndSettle();

    expect(find.text('Hari 1/14'), findsOneWidget);
    expect(find.text('Sisa 14 hr'), findsOneWidget);
    expect(find.text('Batas aman hari ini: Rp 15.714 / hari'), findsOneWidget);

    // Buka CycleSettingsScreen
    await tester.tap(find.byKey(const Key('btn_cycle_settings')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('active_cycle_start_section')), findsOneWidget);
    expect(find.text('Hari ke-1 dari 14 • Sisa 14 hari'), findsOneWidget);

    // Tap chip pintasan "3 hari lalu"
    await tester.ensureVisible(find.byKey(const Key('cycle_start_preset_3')));
    await tester.tap(find.byKey(const Key('cycle_start_preset_3')));
    await tester.pumpAndSettle();

    // Pratinjau langsung berubah ke Hari ke-4 dari 14 • Sisa 11 hari
    expect(find.text('Hari ke-4 dari 14 • Sisa 11 hari'), findsOneWidget);

    // Simpan pengaturan siklus
    await tester.tap(find.byKey(const Key('btn_save_cycle_settings')));
    await tester.pumpAndSettle();

    // HomeHeader & HeroSafeToSpendCard langsung berubah reaktif
    expect(find.text('Hari 4/14'), findsOneWidget);
    expect(find.text('Sisa 11 hr'), findsOneWidget);
    expect(find.text('Batas aman hari ini: Rp 20.000 / hari'), findsOneWidget);

    await db.close();
  });
}
