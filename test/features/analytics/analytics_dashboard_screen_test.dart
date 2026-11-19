import 'package:cerah/core/database/app_database.dart';
import 'package:cerah/core/engine/recalculation_engine.dart';
import 'package:cerah/core/models/transaction_model.dart';
import 'package:cerah/core/providers/finance_providers.dart';
import 'package:cerah/core/repositories/finance_repository.dart';
import 'package:cerah/core/theme/app_theme.dart';
import 'package:cerah/features/analytics/data/csv_file_exporter.dart';
import 'package:cerah/features/home/presentation/home_screen.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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
    expect(find.text('Analitik & Proyeksi'), findsOneWidget);
    expect(find.text('Kekayaan Bersih Saat Ini'), findsOneWidget);
    expect(find.text('Savings Rate: —'), findsOneWidget);
    expect(find.byKey(const Key('cashflow_chart_empty_state')), findsOneWidget);
    expect(find.byKey(const Key('early_estimate_banner')), findsOneWidget);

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
}
