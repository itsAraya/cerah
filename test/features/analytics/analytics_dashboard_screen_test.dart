import 'package:cerah/core/database/app_database.dart';
import 'package:cerah/core/engine/recalculation_engine.dart';
import 'package:cerah/core/localization/app_strings.dart';
import 'package:cerah/core/models/transaction_model.dart';
import 'package:cerah/core/preferences/app_preferences_provider.dart';
import 'package:cerah/core/providers/finance_providers.dart';
import 'package:cerah/core/repositories/finance_repository.dart';
import 'package:cerah/core/theme/app_theme.dart';
import 'package:cerah/features/analytics/data/csv_file_exporter.dart';
import 'package:cerah/features/analytics/presentation/analytics_dashboard_screen.dart';
import 'package:cerah/features/home/presentation/home_screen.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeCsvFileExporter extends CsvFileExporter {
  String? lastExportedFileName;
  String? lastExportedContent;
  String? lastCopiedContent;

  @override
  Future<CsvExportDeliveryResult> exportCsvFile({
    required String fileName,
    required String csvContent,
  }) async {
    lastExportedFileName = fileName;
    lastExportedContent = csvContent;
    return CsvExportDeliveryResult(
      fileName: fileName,
      filePath: '/tmp/downloads/$fileName',
      sharedViaSheet: false,
      message: 'CSV tersimpan di: /tmp/downloads/$fileName',
    );
  }

  @override
  Future<void> copyCsvToClipboard(String csvContent) async {
    lastCopiedContent = csvContent;
  }
}

void main() {
  final fixedNow = DateTime(2026, 11, 19, 12, 0).millisecondsSinceEpoch;

  Widget buildTestApp({
    required AppDatabase db,
    required RecalculationEngine engine,
    required FinanceRepository repo,
    required FakeCsvFileExporter fakeExporter,
    int nowTimestamp = 0,
  }) {
    final effectiveNow = nowTimestamp == 0 ? fixedNow : nowTimestamp;
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        recalculationEngineProvider.overrideWithValue(engine),
        financeRepositoryProvider.overrideWithValue(repo),
        currentTimeProvider.overrideWithValue(effectiveNow),
        transactionClockProvider.overrideWithValue(() => effectiveNow),
        csvFileExporterProvider.overrideWithValue(fakeExporter),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: const HomeScreen(),
      ),
    );
  }

  testWidgets(
      'Navigates from HomeHeader to AnalyticsDashboardScreen and renders clean empty state & disabled CSV export when 0 transactions',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const engine = RecalculationEngine();
    final repo = FinanceRepository(db: db, engine: engine);
    final fakeExporter = FakeCsvFileExporter();
    await repo.initialize(currentTimestamp: fixedNow);

    await tester.pumpWidget(
      buildTestApp(
        db: db,
        engine: engine,
        repo: repo,
        fakeExporter: fakeExporter,
      ),
    );
    await tester.pumpAndSettle();

    // Pastikan tombol Analitik tampil di HomeHeader
    final analyticsBtn = find.byKey(const Key('btn_analytics_dashboard'));
    expect(analyticsBtn, findsOneWidget);

    await tester.tap(analyticsBtn);
    await tester.pumpAndSettle();

    // Berada di AnalyticsDashboardScreen
    expect(find.text('Analitik'), findsOneWidget);
    expect(find.text('Kekayaan Bersih Saat Ini'), findsOneWidget);
    expect(find.text('Savings Rate: —'), findsOneWidget);
    expect(find.byKey(const Key('cashflow_chart_empty_state')), findsOneWidget);
    expect(find.byKey(const Key('early_estimate_banner')), findsOneWidget);

    // Pastikan banner Early Estimate memakai Icons.info_outline_rounded (bukan auto_awesome_rounded)
    expect(
      find.descendant(
        of: find.byKey(const Key('early_estimate_banner')),
        matching: find.byIcon(Icons.info_outline_rounded),
      ),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.auto_awesome_rounded), findsNothing);

    // Scroll ke bawah untuk memeriksa empty state kategori
    await tester.scrollUntilVisible(
      find.byKey(const Key('category_breakdown_empty_state')),
      200,
    );
    expect(
      find.byKey(const Key('category_breakdown_empty_state')),
      findsOneWidget,
    );

    // Buka sheet Ekspor CSV saat 0 transaksi
    await tester.tap(find.byKey(const Key('btn_open_csv_export_sheet')));
    await tester.pumpAndSettle();

    expect(find.text('Ekspor CSV Ramah AI'), findsOneWidget);
    expect(
      find.text('Belum ada transaksi pada rentang waktu ini'),
      findsOneWidget,
    );

    final exportBtn = tester.widget<FilledButton>(
      find.byKey(const Key('btn_export_csv_file')),
    );
    final copyBtn = tester.widget<OutlinedButton>(
      find.byKey(const Key('btn_copy_csv_clipboard')),
    );
    expect(exportBtn.onPressed, isNull);
    expect(copyBtn.onPressed, isNull);

    await db.close();
  });

  testWidgets(
      'AnalyticsDashboardScreen switches cashflow range, switches projection horizons (3/6/12/36 months), exports CSV, and copies CSV with 0 overflow on 360x800',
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
    final fakeExporter = FakeCsvFileExporter();
    await repo.initialize(currentTimestamp: fixedNow);

    const day = 86400000;

    // 1. Transaksi 40 hari lalu (masuk di filter 1 Tahun & Semua Data, di luar 1 Minggu & 1 Bulan)
    await repo.recordTransaction(
      TransactionModel(
        id: 'tx_40d_income',
        type: 'INCOME',
        amount: 3000000,
        accountId: 'account_bank_jago',
        categoryId: 'cat_gaji',
        merchantOrNote: 'Gaji Oktober',
        isPrimaryIncome: true,
        timestamp: fixedNow - (40 * day),
      ),
    );

    // 2. Transaksi 15 hari lalu (masuk di 1 Bulan, di luar 1 Minggu)
    await repo.recordTransaction(
      TransactionModel(
        id: 'tx_15d_expense',
        type: 'EXPENSE',
        amount: 500000,
        accountId: 'account_bank_jago',
        categoryId: 'cat_makan',
        merchantOrNote: 'Belanja Dapur, "Segar"',
        timestamp: fixedNow - (15 * day),
      ),
    );

    // 3. Transaksi 2 hari lalu (masuk di 1 Minggu)
    await repo.recordTransaction(
      TransactionModel(
        id: 'tx_2d_paylater',
        type: 'EXPENSE',
        amount: 200000,
        accountId: 'account_shopee_paylater',
        categoryId: 'cat_belanja',
        merchantOrNote: 'Sepatu Lari',
        timestamp: fixedNow - (2 * day),
      ),
    );

    await tester.pumpWidget(
      buildTestApp(
        db: db,
        engine: engine,
        repo: repo,
        fakeExporter: fakeExporter,
      ),
    );
    await tester.pumpAndSettle();

    // Pastikan HomeScreen bebas overflow di 360x800 dengan 2 tombol ikon di HomeHeader
    expect(tester.takeException(), isNull);

    // Masuk ke AnalyticsDashboardScreen
    await tester.tap(find.byKey(const Key('btn_analytics_dashboard')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Net Worth: Liquid (3.000.000 - 500.000 = 2.500.000) - Liability (200.000) = Rp 2.300.000
    expect(find.text('Rp 2.300.000'), findsWidgets);

    // Toggle rentang diagram arus kas: 3 Bln -> 1 Thn -> 6 Bln
    await tester.tap(find.byKey(const Key('cashflow_range_3')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('cashflow_range_12')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Scroll ke Kartu Proyeksi Pertumbuhan dan ganti horizon 3 Bln, 6 Bln, 1 Thn, 3 Thn
    await tester.scrollUntilVisible(
      find.byKey(const Key('growth_projection_card')),
      180,
    );
    await tester.pumpAndSettle();

    // Histori 40 hari (>= 30 hari): totalNet = 3.000.000 - 700.000 = 2.300.000
    // averageMonthlyNet = (2.300.000 * 30) ~/ 40 = 1.725.000 / bln
    // Horizon 3 Bln: 2.300.000 + (1.725.000 * 3) = Rp 7.475.000
    await tester.tap(find.byKey(const Key('projection_horizon_3')));
    await tester.pumpAndSettle();
    expect(find.text('Rp 7.475.000'), findsOneWidget);

    // Horizon 6 Bln: 2.300.000 + (1.725.000 * 6) = Rp 12.650.000
    await tester.tap(find.byKey(const Key('projection_horizon_6')));
    await tester.pumpAndSettle();
    expect(find.text('Rp 12.650.000'), findsOneWidget);

    // Horizon 36 Bln (3 Thn): 2.300.000 + (1.725.000 * 36) = Rp 64.400.000
    await tester.tap(find.byKey(const Key('projection_horizon_36')));
    await tester.pumpAndSettle();
    expect(find.text('Rp 64.400.000'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Scroll ke Rincian Pengeluaran per Kategori
    await tester.scrollUntilVisible(
      find.byKey(const Key('category_breakdown_card')),
      180,
    );
    await tester.pumpAndSettle();
    expect(find.text('Makan & Jajan'), findsOneWidget);
    expect(find.text('Belanja'), findsOneWidget);

    // Buka sheet Ekspor CSV dan uji pergantian filter periode
    await tester.tap(find.byKey(const Key('btn_open_csv_export_sheet')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Default: 1 Bulan -> cocok 2 transaksi (15 hari lalu & 2 hari lalu)
    expect(find.text('2 transaksi siap diekspor'), findsOneWidget);

    // Ganti ke 1 Minggu -> cocok 1 transaksi (2 hari lalu)
    await tester.tap(find.byKey(const Key('csv_period_chip_weekly')));
    await tester.pumpAndSettle();
    expect(find.text('1 transaksi siap diekspor'), findsOneWidget);

    // Ganti ke 1 Tahun -> cocok 3 transaksi
    await tester.tap(find.byKey(const Key('csv_period_chip_yearly')));
    await tester.pumpAndSettle();
    expect(find.text('3 transaksi siap diekspor'), findsOneWidget);

    // Klik Simpan / Bagikan File .CSV
    await tester.tap(find.byKey(const Key('btn_export_csv_file')));
    await tester.pumpAndSettle();

    expect(
      fakeExporter.lastExportedFileName,
      equals('cerah_transaksi_tahunan_20261119.csv'),
    );
    expect(fakeExporter.lastExportedContent, contains('Gaji Oktober'));
    expect(
      fakeExporter.lastExportedContent,
      contains('"Belanja Dapur, ""Segar"""'),
    );
    expect(
      find.text(
        'CSV tersimpan di: /tmp/downloads/cerah_transaksi_tahunan_20261119.csv',
      ),
      findsOneWidget,
    );

    // Buka kembali sheet Ekspor CSV dan uji tombol Salin Teks CSV
    await tester.tap(find.byKey(const Key('btn_open_csv_export_sheet')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('csv_period_chip_all')));
    await tester.pumpAndSettle();
    expect(find.text('3 transaksi siap diekspor'), findsOneWidget);

    await tester.tap(find.byKey(const Key('btn_copy_csv_clipboard')));
    await tester.pumpAndSettle();

    expect(fakeExporter.lastCopiedContent, isNotNull);
    expect(fakeExporter.lastCopiedContent, contains('Sepatu Lari'));

    await db.close();
  });

  testWidgets(
      '1 Yr cashflow X-axis avoids OktNov collision, uses info_outline_rounded (no auto_awesome), and syncs EN/ID chart localization on 360x800 Light & Dark',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    // Gunakan Desember 2026 agar 12 bulan mencakup Feb, Apr, Jun, Aug/Agu, Oct/Okt, Dec/Des
    final decNow = DateTime(2026, 12, 15, 12, 0).millisecondsSinceEpoch;
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const engine = RecalculationEngine();
    final repo = FinanceRepository(db: db, engine: engine);
    final fakeExporter = FakeCsvFileExporter();
    await repo.initialize(currentTimestamp: decNow);

    // Transaksi 5 hari lalu (< 30 hari) agar early_estimate_banner tampil + grafik arus kas terisi
    await repo.recordTransaction(
      TransactionModel(
        id: 'tx_dec_income',
        type: 'INCOME',
        amount: 2500000,
        accountId: 'account_bank_jago',
        categoryId: 'cat_gaji',
        merchantOrNote: 'Gaji Desember',
        isPrimaryIncome: true,
        timestamp: decNow - (5 * 86400000),
      ),
    );
    await repo.recordTransaction(
      TransactionModel(
        id: 'tx_dec_expense',
        type: 'EXPENSE',
        amount: 500000,
        accountId: 'account_bank_jago',
        categoryId: 'cat_makan',
        merchantOrNote: 'Makan Siang',
        timestamp: decNow - (2 * 86400000),
      ),
    );

    Future<void> pumpAnalytics({
      required Locale locale,
      required bool isDark,
      required int nowMs,
    }) async {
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
            currentTimeProvider.overrideWithValue(nowMs),
            transactionClockProvider.overrideWithValue(() => nowMs),
            csvFileExporterProvider.overrideWithValue(fakeExporter),
            appPreferencesProvider.overrideWith((_) => notifier),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
            locale: locale,
            localizationsDelegates: AppStrings.localizationsDelegates,
            supportedLocales: AppStrings.supportedLocales,
            home: AnalyticsDashboardScreen(key: UniqueKey()),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    // 1. Uji English (Light & Dark) pada 360x800
    for (final isDark in [false, true]) {
      await pumpAnalytics(
        locale: const Locale('en'),
        isDark: isDark,
        nowMs: decNow,
      );
      expect(tester.takeException(), isNull);

      // Pilih rentang 1 Yr (12 bulan: Jan..Dec -> indeks 1,3,5,7,9,11 = Feb, Apr, Jun, Aug, Oct, Dec)
      await tester.tap(find.byKey(const Key('cashflow_range_12')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      expect(find.text('Feb'), findsOneWidget);
      expect(find.text('Apr'), findsOneWidget);
      expect(find.text('Jun'), findsOneWidget);
      expect(find.text('Aug'), findsOneWidget);
      expect(find.text('Oct'), findsOneWidget);
      expect(find.text('Dec'), findsOneWidget);
      // Pastikan label Indonesia & bulan genap sebelumnya (Nov) tidak tampil/bertabrakan
      expect(find.text('Agu'), findsNothing);
      expect(find.text('Okt'), findsNothing);
      expect(find.text('Des'), findsNothing);
      expect(find.text('Nov'), findsNothing);

      // Pastikan label sumbu Y English memakai akhiran k/M (bukan rb/jt)
      final enTexts = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data ?? '')
          .toList();
      expect(
        enTexts.any((s) => RegExp(r'^-?\d+(?:\.\d)?[kMB]$').hasMatch(s)),
        isTrue,
      );
      expect(
        enTexts.any((s) => RegExp(r'^-?\d+(?:,\d)?(?:rb|jt)$').hasMatch(s)),
        isFalse,
      );

      // Scroll ke Growth Projection -> pastikan +6M / +12M tampil, tidak ada +6B / +12B,
      // dan early_estimate_banner memakai Icons.info_outline_rounded (bukan auto_awesome_rounded)
      await tester.scrollUntilVisible(
        find.byKey(const Key('early_estimate_banner')),
        180,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      expect(find.text('+6M'), findsOneWidget);
      expect(find.text('+12M'), findsOneWidget);
      expect(find.text('+6B'), findsNothing);
      expect(find.text('+12B'), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const Key('early_estimate_banner')),
          matching: find.byIcon(Icons.info_outline_rounded),
        ),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.auto_awesome_rounded), findsNothing);

      // Ganti ke horizon 36 bulan (3 Yrs) -> +18M & +36M
      await tester.ensureVisible(
        find.byKey(const Key('projection_horizon_36')),
      );
      await tester.tap(find.byKey(const Key('projection_horizon_36')));
      await tester.pumpAndSettle();
      expect(find.text('+18M'), findsOneWidget);
      expect(find.text('+36M'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }

    // 2. Uji Bahasa Indonesia (Light & Dark) dengan akhir November 2026 -> bebas tabrakan OktNov!
    // Tambahkan transaksi di November 2026 agar chart 1 Thn (Des 2025..Nov 2026) terisi penuh
    await repo.recordTransaction(
      TransactionModel(
        id: 'tx_nov_income',
        type: 'INCOME',
        amount: 1500000,
        accountId: 'account_bank_jago',
        categoryId: 'cat_gaji',
        merchantOrNote: 'Gaji November',
        isPrimaryIncome: true,
        timestamp: fixedNow - (3 * 86400000),
      ),
    );

    for (final isDark in [false, true]) {
      await pumpAnalytics(
        locale: const Locale('id'),
        isDark: isDark,
        nowMs: fixedNow,
      );
      expect(tester.takeException(), isNull);

      // Pilih 1 Thn pada akhir Nov 2026 -> 12 bulan (Des 2025..Nov 2026) -> indeks 1,3,5,7,9,11 = Jan, Mar, Mei, Jul, Sep, Nov
      await tester.tap(find.byKey(const Key('cashflow_range_12')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      expect(find.text('Jan'), findsOneWidget);
      expect(find.text('Mar'), findsOneWidget);
      expect(find.text('Mei'), findsOneWidget);
      expect(find.text('Jul'), findsOneWidget);
      expect(find.text('Sep'), findsOneWidget);
      expect(find.text('Nov'), findsOneWidget);
      // Indeks 10 ('Okt') wajib disembunyikan agar tidak dempet dengan indeks 11 ('Nov')
      expect(find.text('Okt'), findsNothing);

      // Pastikan label sumbu Y Indonesia memakai akhiran rb/jt (bukan k)
      final idTexts = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data ?? '')
          .toList();
      expect(
        idTexts.any((s) => RegExp(r'^-?\d+(?:,\d)?(?:rb|jt)$').hasMatch(s)),
        isTrue,
      );
      expect(
        idTexts.any((s) => RegExp(r'^-?\d+k$').hasMatch(s)),
        isFalse,
      );

      // Scroll ke Growth Projection -> pastikan label ID tetap +6B & +12B
      await tester.scrollUntilVisible(
        find.byKey(const Key('early_estimate_banner')),
        180,
      );
      await tester.pumpAndSettle();
      expect(find.text('+6B'), findsOneWidget);
      expect(find.text('+12B'), findsOneWidget);
      expect(find.text('+6M'), findsNothing);
      expect(find.text('+12M'), findsNothing);
      expect(tester.takeException(), isNull);
    }

    await db.close();
  });

  testWidgets(
    'Unified historical period selector syncs summary/chart/categories (Siklus Ini, 1 Bln Weekly, Custom) & supports flexible projection horizons (1 Bln & Custom 18 Bln) with 0 overflow on 360x800 ID/EN Light/Dark',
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
      final fakeExporter = FakeCsvFileExporter();
      await repo.initialize(currentTimestamp: fixedNow);
      const day = 86400000;

      // Transaksi 40 hari lalu (Oktober): masuk 6 Bln, TIDAK masuk 1 Bln / Siklus Ini
      await repo.recordTransaction(
        TransactionModel(
          id: 'tx_oct_inc',
          type: 'INCOME',
          amount: 4000000,
          accountId: 'account_bank_jago',
          categoryId: 'cat_gaji',
          merchantOrNote: 'Gaji Okt',
          isPrimaryIncome: true,
          timestamp: fixedNow - (40 * day),
        ),
      );
      await repo.recordTransaction(
        TransactionModel(
          id: 'tx_oct_exp',
          type: 'EXPENSE',
          amount: 800000,
          accountId: 'account_bank_jago',
          categoryId: 'cat_transport',
          merchantOrNote: 'Tiket Kereta',
          timestamp: fixedNow - (38 * day),
        ),
      );
      // Transaksi 3 hari lalu (dalam Siklus Ini & 1 Bln)
      await repo.recordTransaction(
        TransactionModel(
          id: 'tx_now_exp',
          type: 'EXPENSE',
          amount: 200000,
          accountId: 'account_bank_jago',
          categoryId: 'cat_makan',
          merchantOrNote: 'Makan Malam',
          timestamp: fixedNow - (3 * day),
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            recalculationEngineProvider.overrideWithValue(engine),
            financeRepositoryProvider.overrideWithValue(repo),
            currentTimeProvider.overrideWithValue(fixedNow),
            transactionClockProvider.overrideWithValue(() => fixedNow),
            csvFileExporterProvider.overrideWithValue(fakeExporter),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const AnalyticsDashboardScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Default 6 Bln -> Bulanan, kategori mencakup Transport & Makan
      expect(find.byKey(const Key('analytics_period_selector_card')), findsOneWidget);
      expect(find.text('Bulanan'), findsOneWidget);

      // 1. Ganti ke 1 Bln (30 hari -> Mingguan: Mgg 1..4) -> Transport (38 hari lalu) hilang!
      await tester.tap(find.byKey(const Key('period_preset_1m')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Mingguan'), findsOneWidget);
      expect(find.text('Mgg 1'), findsOneWidget);
      expect(find.text('Mgg 4'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const Key('category_breakdown_card')),
        180,
      );
      await tester.pumpAndSettle();
      expect(find.text('Makan & Jajan'), findsOneWidget);
      expect(find.text('Transport'), findsNothing);

      // 2. Kembali ke atas dan pilih Siklus Ini (14 hari -> Harian + badge rentang aktif)
      await tester.scrollUntilVisible(
        find.byKey(const Key('analytics_period_selector_card')),
        -250,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('period_preset_cycle')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Harian'), findsOneWidget);
      expect(find.byKey(const Key('active_period_range_badge')), findsOneWidget);

      // 3. Scroll ke Growth Projection: uji 1 Bln (+2 Mgg & +1B), tinggi kartu stabil, lalu Kustom 18 Bln
      await tester.scrollUntilVisible(
        find.byKey(const Key('growth_projection_card')),
        180,
      );
      await tester.pumpAndSettle();

      final boxHeightBefore = tester
          .getSize(find.byKey(const Key('projection_estimate_summary_box')))
          .height;

      await tester.tap(find.byKey(const Key('projection_horizon_1')));
      await tester.pumpAndSettle();
      expect(find.text('+2 Mgg'), findsOneWidget);
      expect(find.text('+1B'), findsOneWidget);

      final boxHeightAfter1M = tester
          .getSize(find.byKey(const Key('projection_estimate_summary_box')))
          .height;
      expect((boxHeightAfter1M - boxHeightBefore).abs(), lessThan(2));

      // Pilih Kustom horizon -> masukkan 18 bulan -> Terapkan
      await tester.tap(find.byKey(const Key('projection_horizon_custom')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('custom_horizon_sheet')), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('custom_horizon_input')),
        '18',
      );
      await tester.pumpAndSettle();
      expect(find.text('18 bulan (1 thn 6 bln)'), findsOneWidget);

      await tester.tap(find.byKey(const Key('btn_apply_custom_horizon')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('custom_horizon_sheet')), findsNothing);
      expect(find.text('+9B'), findsOneWidget);
      expect(find.text('+18B'), findsOneWidget);

      // Verifikasi nilai proyeksi 18 bulan:
      // Net worth = 4.000.000 - 1.000.000 = 3.000.000
      // Histori 40 hari -> avgMonthlyNet = (3.000.000 * 30) ~/ 40 = 2.250.000
      // 18 bulan -> 3.000.000 + (2.250.000 * 18) = Rp 43.500.000
      expect(find.text('Rp 43.500.000'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await db.close();
    },
  );
}
