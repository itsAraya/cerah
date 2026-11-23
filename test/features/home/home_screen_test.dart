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
import 'package:cerah/core/utils/currency_formatter.dart';
import 'package:cerah/features/home/presentation/home_screen.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const fixedNow = 1700000000000;

  Widget buildTestApp({
    required AppDatabase db,
    required RecalculationEngine engine,
    required FinanceRepository repo,
    int nowTimestamp = fixedNow,
  }) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        recalculationEngineProvider.overrideWithValue(engine),
        financeRepositoryProvider.overrideWithValue(repo),
        currentTimeProvider.overrideWithValue(nowTimestamp),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: const HomeScreen(),
      ),
    );
  }

  test('CurrencyFormatter formats positive, zero, and negative Rupiah using int', () {
    expect(CurrencyFormatter.formatRupiah(0), equals('Rp 0'));
    expect(CurrencyFormatter.formatRupiah(285000), equals('Rp 285.000'));
    expect(CurrencyFormatter.formatRupiah(2500000), equals('Rp 2.500.000'));
    expect(CurrencyFormatter.formatRupiah(-50000), equals('-Rp 50.000'));
  });

  testWidgets('HomeScreen renders initial empty state (0 pockets, 0 transactions) and action dock',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const engine = RecalculationEngine();
    final repo = FinanceRepository(db: db, engine: engine);
    await repo.initialize(currentTimestamp: fixedNow);

    await tester.pumpWidget(buildTestApp(db: db, engine: engine, repo: repo));
    await tester.pumpAndSettle();

    // Header + Cycle Indicator + Pengaturan Siklus button
    expect(find.text('Cerah'), findsOneWidget);
    expect(find.text('Hari 1/14'), findsOneWidget);
    expect(find.text('Sisa 14 hr'), findsOneWidget);
    expect(find.byTooltip('Pengaturan Siklus'), findsOneWidget);

    // Hero Card
    expect(find.text('Uang Bebas Pakai'), findsOneWidget);
    expect(find.text('Batas aman hari ini: Rp 0 / hari'), findsOneWidget);
    expect(find.text('Total Saldo Bank: Rp 0'), findsOneWidget);
    expect(find.text('Terkunci di Pocket: Rp 0'), findsOneWidget);

    // Empty Pockets State
    expect(find.text('Kantong'), findsOneWidget);
    expect(find.text('Belum Ada Pocket Aktif'), findsOneWidget);
    expect(find.text('Tambah Pocket'), findsOneWidget);

    // Empty Recent Transactions State
    expect(find.text('Transaksi Terakhir'), findsOneWidget);
    expect(find.text('Belum Ada Transaksi'), findsOneWidget);

    // Bottom Action Dock (+ Catat & Scan Struk)
    expect(find.text('Catat'), findsOneWidget);
    expect(find.byTooltip('Scan Struk'), findsOneWidget);

    // Tap + Catat membuka Quick-Add Bottom Sheet
    await tester.tap(find.byKey(const Key('btn_quick_add')));
    await tester.pumpAndSettle();
    expect(find.text('Catat Transaksi'), findsOneWidget);

    // Tutup sheet
    await tester.tap(find.byTooltip('Tutup'));
    await tester.pumpAndSettle();

    // Tap Scan Struk menavigasi ke ReceiptScannerScreen
    await tester.tap(find.byKey(const Key('btn_scan_qris')));
    await tester.pumpAndSettle();
    expect(find.text('Pindai Struk'), findsOneWidget);

    await db.close();
  });

  testWidgets('HomeScreen renders normal positive state with custom pockets and recent transactions',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const engine = RecalculationEngine();
    final repo = FinanceRepository(db: db, engine: engine);
    await repo.initialize(currentTimestamp: fixedNow);

    await repo.createPocket(
      const PocketModel(
        id: 'pocket_kirim_kakak',
        name: 'Kirim Kakak',
        icon: 'family_restroom',
        behaviorType: 'FIXED_COMMITMENT',
        targetAmount: 200000,
        allocatedAmount: 0,
        allocationRule: 'AUTO_BY_CYCLE',
        isActive: true,
      ),
    );

    await repo.recordTransaction(
      TransactionModel(
        id: 'tx_gaji',
        type: 'INCOME',
        amount: 2500000,
        accountId: 'account_bank_jago',
        categoryId: 'cat_gaji',
        merchantOrNote: 'Gaji Pokok',
        isPrimaryIncome: true,
        timestamp: fixedNow,
      ),
    );

    await repo.recordTransaction(
      TransactionModel(
        id: 'tx_makan',
        type: 'EXPENSE',
        amount: 35000,
        accountId: 'account_bank_jago',
        categoryId: 'cat_makan',
        merchantOrNote: 'Tahu Walik',
        timestamp: fixedNow + 1000,
      ),
    );

    await tester.pumpWidget(buildTestApp(db: db, engine: engine, repo: repo));
    await tester.pumpAndSettle();

    // Liquid = 2.465.000, Locked = 100.000 -> Safe-to-Spend = 2.365.000
    // Daily Limit = 2.365.000 ~/ 14 = 168.928
    expect(find.text('Uang Bebas Pakai'), findsOneWidget);
    expect(find.text('Rp 2.365.000'), findsOneWidget);
    expect(find.text('Batas aman hari ini: Rp 168.928 / hari'), findsOneWidget);
    expect(find.text('Total Saldo Bank: Rp 2.465.000'), findsOneWidget);
    expect(find.text('Terkunci di Pocket: Rp 100.000'), findsOneWidget);

    // Hero Card has Blue Sky gradient (not deficit red)
    final heroContainer = tester.widget<Container>(find.byKey(const Key('hero_safe_to_spend_card')));
    final decoration = heroContainer.decoration as BoxDecoration;
    expect(decoration.gradient, isNotNull);
    expect(decoration.color, isNull);

    // Pocket Card & Tambah Pocket
    expect(find.text('Kirim Kakak'), findsOneWidget);
    expect(find.text('Rp 100.000 / Rp 200.000'), findsOneWidget);
    expect(find.text('Tambah Pocket'), findsOneWidget);

    // Recent Transactions
    expect(find.text('Tahu Walik'), findsOneWidget);
    expect(find.text('Gaji Pokok'), findsOneWidget);
    expect(find.text('Bank Jago'), findsWidgets);

    await db.close();
  });

  testWidgets('HomeScreen renders red deficit banner when Main_Safe_To_Spend < 0',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const engine = RecalculationEngine();
    final repo = FinanceRepository(db: db, engine: engine);
    await repo.initialize(currentTimestamp: fixedNow);

    // Saldo liquid Rp 100.000
    await repo.recordTransaction(
      TransactionModel(
        id: 'tx_income',
        type: 'INCOME',
        amount: 100000,
        accountId: 'account_tunai',
        categoryId: 'cat_gaji',
        merchantOrNote: 'Pemasukan Tunai',
        isPrimaryIncome: false,
        timestamp: fixedNow,
      ),
    );

    // Tambah Custom Pocket Rp 150.000 -> Main_Safe_To_Spend = -50.000
    await repo.createPocket(
      const PocketModel(
        id: 'pocket_kado',
        name: 'Kado Mendadak',
        icon: 'savings',
        behaviorType: 'SINKING_FUND',
        targetAmount: 150000,
        allocatedAmount: 150000,
        allocationRule: 'AUTO_BY_CYCLE',
        isActive: true,
      ),
    );

    await tester.pumpWidget(buildTestApp(db: db, engine: engine, repo: repo));
    await tester.pumpAndSettle();

    // Verify red deficit banner and honest negative amount
    expect(find.text('DEFISIT ANGGARAN'), findsOneWidget);
    expect(find.text('-Rp 50.000'), findsOneWidget);
    expect(find.text('Batas aman hari ini: Rp 0 / hari'), findsOneWidget);

    final heroContainer = tester.widget<Container>(find.byKey(const Key('hero_safe_to_spend_card')));
    final decoration = heroContainer.decoration as BoxDecoration;
    expect(decoration.color, equals(AppColors.deficitBackground));
    expect(decoration.gradient, isNull);

    final amountText = tester.widget<Text>(find.text('-Rp 50.000'));
    expect(amountText.style?.color, equals(AppColors.deficitAlert));

    await db.close();
  });

  testWidgets('HomeHeader safely clamps cycle day when overdue (EC-08)', (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const engine = RecalculationEngine();
    final repo = FinanceRepository(db: db, engine: engine);
    await repo.initialize(currentTimestamp: fixedNow);

    // 20 hari setelah siklus 14 hari dimulai (overdue)
    const overdueNow = fixedNow + (20 * 86400000);

    await tester.pumpWidget(
      buildTestApp(db: db, engine: engine, repo: repo, nowTimestamp: overdueNow),
    );
    await tester.pumpAndSettle();

    expect(find.text('Hari 14/14'), findsOneWidget);
    expect(find.text('Sisa 1 hr'), findsOneWidget);

    await db.close();
  });

  testWidgets(
      'RecentTransactionsSection renders on narrow 360x800 screen without overflow for 9-digit primary income and displays accurate TRANSFER fallback title',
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

    // 1. Transaksi INCOME (isPrimaryIncome = true) dengan nominal ratusan juta (123.445.599) dan tanpa catatan
    await repo.recordTransaction(
      const TransactionModel(
        id: 'tx_primary_income_large',
        type: 'INCOME',
        amount: 123445599,
        accountId: 'account_bank_jago',
        categoryId: 'cat_gaji',
        merchantOrNote: null,
        isPrimaryIncome: true,
        timestamp: fixedNow,
      ),
    );

    // 2. Transaksi TRANSFER tanpa catatan (merchantOrNote: null)
    await repo.recordTransaction(
      const TransactionModel(
        id: 'tx_transfer_no_note',
        type: 'TRANSFER',
        amount: 250000,
        accountId: 'account_bank_jago',
        categoryId: 'cat_cicilan',
        merchantOrNote: null,
        isPrimaryIncome: false,
        timestamp: fixedNow + 1000,
      ),
      destinationAccountId: 'account_gopay',
    );

    // 3. Transaksi EXPENSE tanpa catatan (merchantOrNote: '')
    await repo.recordTransaction(
      const TransactionModel(
        id: 'tx_expense_no_note',
        type: 'EXPENSE',
        amount: 45000,
        accountId: 'account_gopay',
        categoryId: 'cat_makan',
        merchantOrNote: '   ',
        isPrimaryIncome: false,
        timestamp: fixedNow + 2000,
      ),
    );

    await tester.pumpWidget(buildTestApp(db: db, engine: engine, repo: repo));
    await tester.pumpAndSettle();

    // Pastikan 0 RenderFlex overflow exception pada viewport sempit 360dp
    expect(tester.takeException(), isNull);

    // Pastikan badge akun & Pemasukan Utama beserta nominal panjang tampil lengkap
    expect(find.text('Pemasukan Utama'), findsOneWidget);
    expect(find.text('+Rp 123.445.599'), findsOneWidget);
    expect(find.text('⇄ Rp 250.000'), findsOneWidget);
    expect(find.text('-Rp 45.000'), findsOneWidget);

    // Pastikan ketiga judul fallback tampil sesuai tipe transaksi masing-masing
    expect(find.text('Pemasukan'), findsOneWidget);
    expect(find.text('Transfer'), findsOneWidget);
    expect(find.text('Pengeluaran'), findsOneWidget);

    await db.close();
  });

  testWidgets(
      'HeroSafeToSpendCard & PocketsGridSection render DEBT_PAYABLE and DEBT_RECEIVABLE accurately in normal and deficit modes with 0 overflow on 360x800',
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

    // Saldo awal Rp 500.000
    await repo.recordTransaction(
      const TransactionModel(
        id: 'tx_init_500k',
        type: 'INCOME',
        amount: 500000,
        accountId: 'account_bank_jago',
        categoryId: 'cat_gaji',
        isPrimaryIncome: false,
        timestamp: fixedNow,
      ),
    );

    await tester.pumpWidget(buildTestApp(db: db, engine: engine, repo: repo));
    await tester.pumpAndSettle();

    // Saat totalReceivables == 0, panel transparan tidak ditampilkan
    expect(find.byKey(const Key('hero_receivables_panel')), findsNothing);

    // Tambah pocket DEBT_PAYABLE (Terkunci 100.000 / Sisa 250.000) & DEBT_RECEIVABLE (Piutang aktif 150.000)
    await repo.createPocket(
      const PocketModel(
        id: 'pocket_hutang_budi',
        name: 'Hutang Budi',
        icon: 'handshake',
        behaviorType: PocketModel.behaviorDebtPayable,
        targetAmount: 250000,
        allocatedAmount: 100000,
        isActive: true,
      ),
    );
    await repo.createPocket(
      const PocketModel(
        id: 'pocket_piutang_andi',
        name: 'Piutang Andi',
        icon: 'handshake',
        behaviorType: PocketModel.behaviorDebtReceivable,
        targetAmount: 0,
        allocatedAmount: 150000,
        isActive: true,
      ),
    );
    await tester.pumpAndSettle();

    // Pastikan 0 overflow pada 360x800
    expect(tester.takeException(), isNull);

    // Main_Safe_To_Spend = 500.000 - 100.000 = 400.000 (Piutang 150.000 TIDAK mengurangi Main_Safe_To_Spend)
    // Total_Receivables = 150.000 -> Effective_Main = 550.000
    expect(find.text('Uang Bebas Pakai'), findsOneWidget);
    expect(find.text('Rp 400.000'), findsOneWidget);
    expect(find.text('Terkunci di Pocket: Rp 100.000'), findsOneWidget);
    expect(find.byKey(const Key('hero_receivables_panel')), findsOneWidget);
    expect(find.text('Dana talangan (piutang): +Rp 150.000'), findsOneWidget);
    expect(find.text('Total hak uangmu: Rp 550.000'), findsOneWidget);

    // Kartu pocket di PocketsGridSection menampilkan badge & status ringkas
    expect(find.text('Hutangku'), findsOneWidget);
    expect(find.text('Terkunci Rp 100.000 / Sisa Rp 250.000'), findsOneWidget);
    expect(find.text('Piutang'), findsOneWidget);
    expect(find.text('Piutang aktif: Rp 150.000'), findsOneWidget);

    // Ubah Hutang Budi menjadi Kunci Penuh 600.000 -> Main_Safe_To_Spend = -100.000 (Mode Defisit)
    // Effective_Main = -100.000 + 150.000 = +50.000
    await repo.updatePocket(
      const PocketModel(
        id: 'pocket_hutang_budi',
        name: 'Hutang Budi',
        icon: 'handshake',
        behaviorType: PocketModel.behaviorDebtPayable,
        targetAmount: 600000,
        allocatedAmount: 600000,
        isActive: true,
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('DEFISIT ANGGARAN'), findsOneWidget);
    expect(find.text('-Rp 100.000'), findsOneWidget);
    expect(find.byKey(const Key('hero_receivables_panel')), findsOneWidget);
    expect(find.text('Dana talangan (piutang): +Rp 150.000'), findsOneWidget);
    expect(find.text('Total hak uangmu: Rp 50.000'), findsOneWidget);

    await db.close();
  });

  testWidgets(
      'RecentTransactionsSection displays chronological timestamps (Today, Yesterday, Same Year, Previous Year) with 0 overflow at 360x800 across ID/EN & Light/Dark Mode',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final nowMs = DateTime(2026, 11, 22, 16, 0).millisecondsSinceEpoch;
    final todayMs = DateTime(2026, 11, 22, 4, 2).millisecondsSinceEpoch;
    final yesterdayMs = DateTime(2026, 11, 21, 19, 45).millisecondsSinceEpoch;
    final sameYearMs = DateTime(2026, 5, 10, 9, 5).millisecondsSinceEpoch;
    final prevYearMs = DateTime(2025, 12, 22, 21, 15).millisecondsSinceEpoch;

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const engine = RecalculationEngine();
    final repo = FinanceRepository(db: db, engine: engine);
    await repo.initialize(currentTimestamp: nowMs);

    // Masukkan tidak berurutan untuk memverifikasi urutan kronologis DESC
    await repo.recordTransaction(
      TransactionModel(
        id: 'tx_prev_year',
        type: 'EXPENSE',
        amount: 45000,
        accountId: 'account_bsi',
        categoryId: 'cat_belanja',
        merchantOrNote: 'Belanja Tahun Lalu Panjang Sekali',
        timestamp: prevYearMs,
      ),
    );
    await repo.recordTransaction(
      TransactionModel(
        id: 'tx_today',
        type: 'INCOME',
        amount: 123445599,
        accountId: 'account_bank_jago',
        categoryId: 'cat_gaji',
        merchantOrNote: 'Gaji Pokok Bulanan Sangat Panjang Sekali',
        isPrimaryIncome: true,
        timestamp: todayMs,
      ),
    );
    await repo.recordTransaction(
      TransactionModel(
        id: 'tx_same_year',
        type: 'EXPENSE',
        amount: 32000,
        accountId: 'account_shopeepay',
        categoryId: 'cat_makan',
        merchantOrNote: 'Kopi Mei',
        timestamp: sameYearMs,
      ),
    );
    await repo.recordTransaction(
      TransactionModel(
        id: 'tx_yesterday',
        type: 'EXPENSE',
        amount: 18500,
        accountId: 'account_gopay',
        categoryId: 'cat_makan',
        merchantOrNote: 'Tahu Walik Kemarin',
        timestamp: yesterdayMs,
      ),
    );

    for (final locale in [const Locale('id'), const Locale('en')]) {
      for (final isDark in [false, true]) {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final notifier = AppPreferencesNotifier(
          initialState: AppPreferencesState(
            themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
            locale: locale,
          ),
          prefs: prefs,
        );

        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              recalculationEngineProvider.overrideWithValue(engine),
              financeRepositoryProvider.overrideWithValue(repo),
              appPreferencesProvider.overrideWith((_) => notifier),
              currentTimeProvider.overrideWithValue(nowMs),
              transactionClockProvider.overrideWithValue(() => nowMs),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
              locale: locale,
              localizationsDelegates: AppStrings.localizationsDelegates,
              supportedLocales: AppStrings.supportedLocales,
              home: const HomeScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final isEn = locale.languageCode == 'en';
        expect(
          find.text(isEn ? 'Today • 04:02' : 'Hari ini • 04:02'),
          findsOneWidget,
        );
        expect(
          find.text(isEn ? 'Yesterday • 19:45' : 'Kemarin • 19:45'),
          findsOneWidget,
        );
        expect(
          find.text(isEn ? '10 May • 09:05' : '10 Mei • 09:05'),
          findsOneWidget,
        );
        expect(
          find.text(isEn ? '22 Dec 2025 • 21:15' : '22 Des 2025 • 21:15'),
          findsOneWidget,
        );

        // Verifikasi urutan vertikal kronologis DESC: today < yesterday < sameYear < prevYear
        final yToday =
            tester.getTopLeft(find.byKey(const Key('tx_timestamp_tx_today'))).dy;
        final yYesterday = tester
            .getTopLeft(find.byKey(const Key('tx_timestamp_tx_yesterday')))
            .dy;
        final ySameYear = tester
            .getTopLeft(find.byKey(const Key('tx_timestamp_tx_same_year')))
            .dy;
        final yPrevYear = tester
            .getTopLeft(find.byKey(const Key('tx_timestamp_tx_prev_year')))
            .dy;
        expect(yToday, lessThan(yYesterday));
        expect(yYesterday, lessThan(ySameYear));
        expect(ySameYear, lessThan(yPrevYear));
      }
    }

    await db.close();
  });

  testWidgets(
      'Reactive Clock (Tiket 5.1): AppLifecycleState.resumed & pull-to-refresh menyegarkan Hari X/Y, Daily Limit, dan label Hari ini -> Kemarin',
      (tester) async {
    var fakeNow = DateTime(2026, 11, 10, 10, 0).millisecondsSinceEpoch;
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const engine = RecalculationEngine();
    final repo = FinanceRepository(db: db, engine: engine);
    await repo.initialize(currentTimestamp: fakeNow);

    await repo.recordTransaction(
      TransactionModel(
        id: 'tx_gaji_day1',
        type: 'INCOME',
        amount: 1400000,
        accountId: 'account_bank_jago',
        categoryId: 'cat_gaji',
        merchantOrNote: 'Gaji Hari 1',
        isPrimaryIncome: true,
        timestamp: fakeNow,
      ),
    );

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final notifier = AppPreferencesNotifier(
      initialState: const AppPreferencesState(
        themeMode: ThemeMode.light,
        locale: Locale('id'),
      ),
      prefs: prefs,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          recalculationEngineProvider.overrideWithValue(engine),
          financeRepositoryProvider.overrideWithValue(repo),
          appPreferencesProvider.overrideWith((_) => notifier),
          // Sengaja hanya override transactionClockProvider (bukan currentTimeProvider)
          // agar alur AppClockNotifier -> currentTimeProvider teruji penuh.
          transactionClockProvider.overrideWithValue(() => fakeNow),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          locale: const Locale('id'),
          localizationsDelegates: AppStrings.localizationsDelegates,
          supportedLocales: AppStrings.supportedLocales,
          home: const HomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Hari 1: Hari 1/14, Sisa 14 hr, Daily Limit = 1.400.000 ~/ 14 = 100.000, label 'Hari ini • 10:00'
    expect(find.text('Hari 1/14'), findsOneWidget);
    expect(find.text('Sisa 14 hr'), findsOneWidget);
    expect(find.text('Batas aman hari ini: Rp 100.000 / hari'), findsOneWidget);
    expect(find.text('Hari ini • 10:00'), findsOneWidget);

    // 1. Pindah hari (+1 hari) -> trigger AppLifecycleState.resumed
    fakeNow = DateTime(2026, 11, 11, 10, 0).millisecondsSinceEpoch;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    // Hari 2: Hari 2/14, Sisa 13 hr, Daily Limit = 1.400.000 ~/ 13 = 107.692, label 'Kemarin • 10:00'
    expect(find.text('Hari 2/14'), findsOneWidget);
    expect(find.text('Sisa 13 hr'), findsOneWidget);
    expect(find.text('Batas aman hari ini: Rp 107.692 / hari'), findsOneWidget);
    expect(find.text('Kemarin • 10:00'), findsOneWidget);

    // 2. Pindah hari (+1 hari lagi) -> trigger pull-to-refresh di HomeScreen
    fakeNow = DateTime(2026, 11, 12, 10, 0).millisecondsSinceEpoch;
    await tester.fling(
      find.byType(SingleChildScrollView),
      const Offset(0, 350),
      1000,
    );
    await tester.pumpAndSettle();

    // Hari 3: Hari 3/14, Sisa 12 hr, Daily Limit = 1.400.000 ~/ 12 = 116.666, label '10 Nov • 10:00'
    expect(find.text('Hari 3/14'), findsOneWidget);
    expect(find.text('Sisa 12 hr'), findsOneWidget);
    expect(find.text('Batas aman hari ini: Rp 116.666 / hari'), findsOneWidget);
    expect(find.text('10 Nov • 10:00'), findsOneWidget);

    // Pastikan dispose membersihkan WidgetsBindingObserver tanpa error
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(tester.takeException(), isNull);

    await db.close();
  });
}
