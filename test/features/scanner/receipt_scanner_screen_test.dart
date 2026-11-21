import 'package:cerah/core/database/app_database.dart';
import 'package:cerah/core/engine/recalculation_engine.dart';
import 'package:cerah/core/providers/finance_providers.dart';
import 'package:cerah/core/repositories/finance_repository.dart';
import 'package:cerah/core/theme/app_theme.dart';
import 'package:cerah/features/home/presentation/home_screen.dart';
import 'package:cerah/features/scanner/presentation/receipt_scanner_screen.dart';
import 'package:cerah/features/transactions/presentation/widgets/quick_add_transaction_sheet.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const fixedNow = 1700000000000;

  Widget buildTestApp({
    required AppDatabase db,
    required RecalculationEngine engine,
    required FinanceRepository repo,
    Widget home = const HomeScreen(),
  }) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        recalculationEngineProvider.overrideWithValue(engine),
        financeRepositoryProvider.overrideWithValue(repo),
        currentTimeProvider.overrideWithValue(fixedNow),
        transactionClockProvider.overrideWithValue(() => fixedNow),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: home,
      ),
    );
  }

  testWidgets(
    '1. Navigasi dari tombol Scan Struk di HomeScreen ke ReceiptScannerScreen, pilih preset Minimarket Tunai -> Prefill QuickAdd -> Simpan',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      const engine = RecalculationEngine();
      final repo = FinanceRepository(db: db, engine: engine);
      await repo.initialize(currentTimestamp: fixedNow);

      await tester.pumpWidget(buildTestApp(db: db, engine: engine, repo: repo));
      await tester.pumpAndSettle();

      // Tombol Scan Struk ada di BottomActionDock
      expect(find.byTooltip('Scan Struk'), findsOneWidget);
      await tester.tap(find.byKey(const Key('btn_scan_qris')));
      await tester.pumpAndSettle();

      // Berada di ReceiptScannerScreen dengan judul AppBar ringkas
      expect(find.text('Pindai Struk'), findsOneWidget);

      // Pilih preset Struk Minimarket (Tunai)
      final sampleMinimarketBtn = find.byKey(const Key('btn_sample_minimarket'));
      await tester.ensureVisible(sampleMinimarketBtn);
      await tester.tap(sampleMinimarketBtn);
      await tester.pumpAndSettle();

      // Hasil ekstraksi tampil pada form editable: 38.500, Indomaret Point Sudirman, Akun Tunai
      final editAmountField = tester.widget<TextFormField>(
        find.byKey(const Key('ocr_edit_amount_field')),
      );
      expect(editAmountField.controller?.text, equals('38.500'));
      final editMerchantField = tester.widget<TextFormField>(
        find.byKey(const Key('ocr_edit_merchant_field')),
      );
      expect(
        editMerchantField.controller?.text,
        equals('Indomaret Point Sudirman'),
      );
      final ocrTunaiChip = tester.widget<ChoiceChip>(
        find.byKey(const Key('ocr_account_account_tunai')),
      );
      expect(ocrTunaiChip.selected, isTrue);

      // Ketuk Lanjut ke Catat Transaksi
      final proceedBtn = find.byKey(const Key('btn_proceed_to_quick_add'));
      await tester.ensureVisible(proceedBtn);
      await tester.tap(proceedBtn);
      await tester.pumpAndSettle();

      // Verifikasi QuickAddTransactionSheet terbuka dengan data ter-prefill
      expect(find.text('Catat Transaksi'), findsOneWidget);
      final amountField = tester.widget<TextField>(
        find.byKey(const Key('quick_add_amount_field')),
      );
      expect(amountField.controller?.text, equals('38.500'));

      final noteField = tester.widget<TextField>(
        find.byKey(const Key('quick_add_note_field')),
      );
      expect(noteField.controller?.text, equals('Indomaret Point Sudirman'));

      // Verifikasi chip akun Tunai terpilih otomatis
      final tunaiChip = tester.widget<ChoiceChip>(
        find.byKey(const Key('chip_account_account_tunai')),
      );
      expect(tunaiChip.selected, isTrue);

      // Simpan transaksi
      final submitBtn = find.byKey(const Key('btn_submit_transaction'));
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      // Verifikasi transaksi tersimpan di repository
      final recentTxs = await repo.getTransactions();
      expect(recentTxs, hasLength(1));
      expect(recentTxs.first.amount, equals(38500));
      expect(recentTxs.first.merchantOrNote, equals('Indomaret Point Sudirman'));
      expect(recentTxs.first.accountId, equals('account_tunai'));

      await db.close();
    },
  );

  testWidgets(
    '2. Preservasi initialAccountId untuk akun LIABILITY (Shopee PayLater) menampilkan info pill akrual PayLater, dan fallback ke default jika ID tidak dikenal',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      const engine = RecalculationEngine();
      final repo = FinanceRepository(db: db, engine: engine);
      await repo.initialize(currentTimestamp: fixedNow);

      await tester.pumpWidget(
        buildTestApp(
          db: db,
          engine: engine,
          repo: repo,
          home: const ReceiptScannerScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Masukkan teks struk Shopee PayLater
      await tester.enterText(
        find.byKey(const Key('input_raw_ocr_text')),
        'Tujuan: Toko Buku Gramedia\nMetode: Shopee PayLater\nGrand Total: Rp 145.000,-',
      );
      final parseBtn = find.byKey(const Key('btn_parse_ocr_text'));
      await tester.ensureVisible(parseBtn);
      await tester.tap(parseBtn);
      await tester.pumpAndSettle();

      final editAmountField = tester.widget<TextFormField>(
        find.byKey(const Key('ocr_edit_amount_field')),
      );
      expect(editAmountField.controller?.text, equals('145.000'));
      final editMerchantField = tester.widget<TextFormField>(
        find.byKey(const Key('ocr_edit_merchant_field')),
      );
      expect(editMerchantField.controller?.text, equals('Toko Buku Gramedia'));

      final proceedBtn = find.byKey(const Key('btn_proceed_to_quick_add'));
      await tester.ensureVisible(proceedBtn);
      await tester.tap(proceedBtn);
      await tester.pumpAndSettle();

      // Verifikasi chip Shopee PayLater terpilih dan info pill akrual PayLater tampil
      final spayChip = tester.widget<ChoiceChip>(
        find.byKey(const Key('chip_account_account_shopee_paylater')),
      );
      expect(spayChip.selected, isTrue);
      expect(
        find.textContaining('Belanja PayLater otomatis mengunci dana tunai'),
        findsOneWidget,
      );

      await db.close();
    },
  );

  testWidgets(
    '3. Jika nominal tidak terbaca dari struk, fokus kursor diarahkan ke field nominal pada QuickAddTransactionSheet',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      const engine = RecalculationEngine();
      final repo = FinanceRepository(db: db, engine: engine);
      await repo.initialize(currentTimestamp: fixedNow);

      await tester.pumpWidget(
        buildTestApp(
          db: db,
          engine: engine,
          repo: repo,
          home: const ReceiptScannerScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Teks struk pudar tanpa angka nominal
      await tester.enterText(
        find.byKey(const Key('input_raw_ocr_text')),
        'APOTEK SEHAT SENTOSA\nJL. MERDEKA NO. 10\nTERIMA KASIH',
      );
      final parseBtn = find.byKey(const Key('btn_parse_ocr_text'));
      await tester.ensureVisible(parseBtn);
      await tester.tap(parseBtn);
      await tester.pumpAndSettle();

      final editMerchantField = tester.widget<TextFormField>(
        find.byKey(const Key('ocr_edit_merchant_field')),
      );
      expect(editMerchantField.controller?.text, equals('Apotek Sehat Sentosa'));
      expect(
        find.textContaining('Nominal belum terbaca'),
        findsOneWidget,
      );

      final proceedBtn = find.byKey(const Key('btn_proceed_to_quick_add'));
      await tester.ensureVisible(proceedBtn);
      await tester.tap(proceedBtn);
      await tester.pumpAndSettle();

      final amountField = tester.widget<TextField>(
        find.byKey(const Key('quick_add_amount_field')),
      );
      expect(amountField.controller?.text, isEmpty);
      expect(amountField.focusNode?.hasFocus, isTrue);

      final noteField = tester.widget<TextField>(
        find.byKey(const Key('quick_add_note_field')),
      );
      expect(noteField.controller?.text, equals('Apotek Sehat Sentosa'));

      // Akun fallback ke default payment (Bank Jago)
      final jagoChip = tester.widget<ChoiceChip>(
        find.byKey(const Key('chip_account_account_bank_jago')),
      );
      expect(jagoChip.selected, isTrue);

      await db.close();
    },
  );

  testWidgets(
    '4. Mode Android menangani pembatalan ImagePicker (null) secara bersih dan menangkap PlatformException dengan SnackBar ramah',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      const engine = RecalculationEngine();
      final repo = FinanceRepository(db: db, engine: engine);
      await repo.initialize(currentTimestamp: fixedNow);

      var shouldThrowPlatformException = false;

      await tester.pumpWidget(
        buildTestApp(
          db: db,
          engine: engine,
          repo: repo,
          home: ReceiptScannerScreen(
            debugIsAndroidOverride: true,
            customImageOcrPicker: (source) async {
              if (shouldThrowPlatformException) {
                throw PlatformException(
                  code: 'camera_access_denied',
                  message: 'Izin kamera ditolak',
                );
              }
              return null; // User batal memilih gambar
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tombol Kamera & Galeri tampil
      final cameraBtn = find.byKey(const Key('btn_ocr_camera'));
      final galleryBtn = find.byKey(const Key('btn_ocr_gallery'));
      expect(cameraBtn, findsOneWidget);
      expect(galleryBtn, findsOneWidget);

      // 1. User batal memilih gambar (returns null) -> tidak ada error/snackbar
      await tester.tap(galleryBtn);
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);

      // 2. PlatformException terjadi -> muncul SnackBar ramah
      shouldThrowPlatformException = true;
      await tester.tap(cameraBtn);
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsOneWidget);
      expect(
        find.textContaining('Gagal mengakses kamera/galeri'),
        findsOneWidget,
      );

      await db.close();
    },
  );

  testWidgets(
    '5. Fallback initialAccountId yang tidak ada di database kembali ke akun default payment (Bank Jago)',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      const engine = RecalculationEngine();
      final repo = FinanceRepository(db: db, engine: engine);
      await repo.initialize(currentTimestamp: fixedNow);

      await tester.pumpWidget(
        buildTestApp(
          db: db,
          engine: engine,
          repo: repo,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => showQuickAddTransactionSheet(
                    context,
                    initialAmount: 50000,
                    initialMerchantOrNote: 'Tes Fallback Akun',
                    initialAccountId: 'account_tidak_terdaftar',
                  ),
                  child: const Text('Buka Sheet'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Buka Sheet'));
      await tester.pumpAndSettle();

      final jagoChip = tester.widget<ChoiceChip>(
        find.byKey(const Key('chip_account_account_bank_jago')),
      );
      expect(jagoChip.selected, isTrue);

      await db.close();
    },
  );

  testWidgets(
    '6. Kartu Hasil Ekstraksi 100% Editable: pilih kandidat alternatif, ubah nominal, merchant & akun -> nilai editan terbaru teroper ke QuickAddTransactionSheet',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      const engine = RecalculationEngine();
      final repo = FinanceRepository(db: db, engine: engine);
      await repo.initialize(currentTimestamp: fixedNow);

      await tester.pumpWidget(
        buildTestApp(
          db: db,
          engine: engine,
          repo: repo,
          home: const ReceiptScannerScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Pilih preset Mechin Petshop (Grand Total 29.450, Subtotal 31.000, Kartu Debit)
      final mechinBtn = find.byKey(const Key('btn_sample_mechin'));
      await tester.ensureVisible(mechinBtn);
      await tester.tap(mechinBtn);
      await tester.pumpAndSettle();

      // Verifikasi awal: 29.450 (bukan 31.000), badge Terdeteksi: Kartu Debit, quick-pick chip 31.000 tampil
      final amountInput = find.byKey(const Key('ocr_edit_amount_field'));
      final merchantInput = find.byKey(const Key('ocr_edit_merchant_field'));
      expect(
        tester.widget<TextFormField>(amountInput).controller?.text,
        equals('29.450'),
      );
      expect(
        find.byKey(const Key('ocr_detected_payment_badge')),
        findsOneWidget,
      );
      expect(find.text('Terdeteksi: Kartu Debit'), findsOneWidget);
      expect(find.byKey(const Key('ocr_candidate_31000')), findsOneWidget);

      // 1-tap quick-pick ke 31.000 lalu koreksi manual menjadi 32.500
      await tester.ensureVisible(find.byKey(const Key('ocr_candidate_31000')));
      await tester.tap(find.byKey(const Key('ocr_candidate_31000')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextFormField>(amountInput).controller?.text,
        equals('31.000'),
      );

      await tester.enterText(amountInput, '32500');
      await tester.enterText(merchantInput, 'Mechin Petshop Sleman');
      await tester.pumpAndSettle();

      // Ubah akun menjadi GoPay
      final gopayAccountChip = find.byKey(const Key('ocr_account_account_gopay'));
      await tester.ensureVisible(gopayAccountChip);
      await tester.pumpAndSettle();
      await tester.tap(gopayAccountChip);
      await tester.pumpAndSettle();

      // Lanjut ke QuickAddTransactionSheet -> nilai editan terbaru harus teroper akurat
      final proceedBtn = find.byKey(const Key('btn_proceed_to_quick_add'));
      await tester.ensureVisible(proceedBtn);
      await tester.tap(proceedBtn);
      await tester.pumpAndSettle();

      final quickAmount = tester.widget<TextField>(
        find.byKey(const Key('quick_add_amount_field')),
      );
      expect(quickAmount.controller?.text, equals('32.500'));

      final quickNote = tester.widget<TextField>(
        find.byKey(const Key('quick_add_note_field')),
      );
      expect(quickNote.controller?.text, equals('Mechin Petshop Sleman'));

      final quickGopayChip = tester.widget<ChoiceChip>(
        find.byKey(const Key('chip_account_account_gopay')),
      );
      expect(quickGopayChip.selected, isTrue);

      await db.close();
    },
  );
}
