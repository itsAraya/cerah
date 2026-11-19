import 'dart:async';
import 'dart:io';

import 'package:cerah/core/database/app_database.dart';
import 'package:cerah/core/engine/recalculation_engine.dart';
import 'package:cerah/core/providers/finance_providers.dart';
import 'package:cerah/core/repositories/finance_repository.dart';
import 'package:cerah/core/theme/app_theme.dart';
import 'package:cerah/features/home/presentation/home_screen.dart';
import 'package:cerah/features/scanner/data/share_intake_service.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const fixedNow = 1700000000000;
  const shareChannel = MethodChannel(ShareIntakeService.channelName);

  Widget buildTestApp({
    required AppDatabase db,
    required RecalculationEngine engine,
    required FinanceRepository repo,
    required ShareIntakeService shareService,
  }) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        recalculationEngineProvider.overrideWithValue(engine),
        financeRepositoryProvider.overrideWithValue(repo),
        shareIntakeServiceProvider.overrideWithValue(shareService),
        currentTimeProvider.overrideWithValue(fixedNow),
        transactionClockProvider.overrideWithValue(() => fixedNow),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: const HomeScreen(),
      ),
    );
  }

  Future<void> sendPlatformMethodCall(
    String method,
    Map<String, dynamic> arguments,
  ) async {
    final byteData = const StandardMethodCodec().encodeMethodCall(
      MethodCall(method, arguments),
    );
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
      ShareIntakeService.channelName,
      byteData,
      (_) {},
    );
  }

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(shareChannel, null);
  });

  group('ShareIntakeService Unit Tests', () {
    test(
      '1. Non-Android guard (Linux Desktop) mengembalikan null tanpa memanggil MethodChannel',
      () async {
        var channelInvoked = false;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(shareChannel, (call) async {
          channelInvoked = true;
          return {'type': 'text', 'text': 'Total Rp 50.000'};
        });

        final desktopService = ShareIntakeService(
          debugIsAndroidOverride: false,
        );

        final payload = await desktopService.getInitialSharedPayload();
        expect(payload, isNull);
        expect(channelInvoked, isFalse);
      },
    );

    test(
      '2. Payload text/plain langsung diekstrak via ReceiptOcrParser di RAM tanpa memanggil extractor gambar',
      () async {
        var imageExtractorCalled = false;
        final service = ShareIntakeService(
          debugIsAndroidOverride: true,
          customImageTextExtractor: (_) async {
            imageExtractorCalled = true;
            return '';
          },
        );

        const sharedText = '''
Bank Jago
Transaksi Berhasil
Penerima: Tahu Walik Pak Eko
Total Transaksi
Rp 125.000,00
''';

        final result = await service.processPayload(
          const SharedPayload.text(sharedText),
        );

        expect(imageExtractorCalled, isFalse);
        expect(result.amount, equals(125000));
        expect(result.merchantOrNote, equals('Tahu Walik Pak Eko'));
        expect(result.suggestedAccountId, equals('account_bank_jago'));
      },
    );

    test(
      '3. Payload image menjalankan extractor dan WAJIB menghapus file sementara di blok finally (saat sukses maupun saat OCR gagal)',
      () async {
        final tempDir = await Directory.systemTemp.createTemp('cerah_share_test_');
        addTearDown(() async {
          if (await tempDir.exists()) {
            await tempDir.delete(recursive: true);
          }
        });

        // Kasus A: Ekstraksi OCR sukses -> file sementara wajib terhapus
        final successFile = File('${tempDir.path}/shared_receipt_success.png');
        await successFile.writeAsBytes([137, 80, 78, 71]);
        expect(successFile.existsSync(), isTrue);

        final successService = ShareIntakeService(
          debugIsAndroidOverride: true,
          customImageTextExtractor: (path) async {
            expect(path, equals(successFile.path));
            return '''
INDOMARET POINT SUDIRMAN
TOTAL                     38.500
TUNAI                     50.000
KEMBALI                   11.500
''';
          },
        );

        final result = await successService.processPayload(
          SharedPayload.image(successFile.path),
        );

        expect(result.amount, equals(38500));
        expect(result.merchantOrNote, equals('Indomaret Point Sudirman'));
        expect(result.suggestedAccountId, equals('account_tunai'));
        expect(successFile.existsSync(), isFalse);

        // Kasus B: Ekstraksi OCR gagal (throw exception) -> file sementara TETAP wajib terhapus di finally
        final errorFile = File('${tempDir.path}/shared_receipt_error.jpg');
        await errorFile.writeAsBytes([255, 216, 255]);
        expect(errorFile.existsSync(), isTrue);

        final failingService = ShareIntakeService(
          debugIsAndroidOverride: true,
          customImageTextExtractor: (_) async {
            throw Exception('ML Kit corrupt image');
          },
        );

        await expectLater(
          () => failingService.processPayload(
            SharedPayload.image(errorFile.path),
          ),
          throwsException,
        );
        expect(errorFile.existsSync(), isFalse);
      },
    );
  });

  group('HomeScreen Share-to-Cerah Widget Integration Tests', () {
    testWidgets(
      '4. Cold Start: Share gambar bukti transfer menampilkan loading banner, menghapus file cache, dan otomatis membuka QuickAddTransactionSheet ter-prefill',
      (tester) async {
        final tempDir =
            Directory.systemTemp.createTempSync('cerah_cold_share_');
        addTearDown(() {
          if (tempDir.existsSync()) {
            tempDir.deleteSync(recursive: true);
          }
        });

        final tempReceiptFile =
            File('${tempDir.path}/shared_receipt_cold.png');
        tempReceiptFile.writeAsBytesSync([1, 2, 3, 4]);

        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(shareChannel, (call) async {
          if (call.method == 'getInitialSharedPayload') {
            return <String, String>{
              'type': 'image',
              'imagePath': tempReceiptFile.path,
            };
          }
          return null;
        });

        final ocrCompleter = Completer<String>();
        final shareService = ShareIntakeService(
          debugIsAndroidOverride: true,
          customImageTextExtractor: (_) => ocrCompleter.future,
        );

        final db = AppDatabase.forTesting(NativeDatabase.memory());
        const engine = RecalculationEngine();
        final repo = FinanceRepository(db: db, engine: engine);
        await repo.initialize(currentTimestamp: fixedNow);

        await tester.pumpWidget(
          buildTestApp(
            db: db,
            engine: engine,
            repo: repo,
            shareService: shareService,
          ),
        );
        // Pump frame agar postFrameCallback menjalankan _checkInitialSharedPayload
        await tester.pump();
        await tester.pump();

        // Verifikasi indikator loading tampil selama ekstraksi berjalan
        expect(
          find.byKey(const Key('share_intake_loading_banner')),
          findsOneWidget,
        );
        expect(
          find.text('Memproses struk yang dibagikan...'),
          findsOneWidget,
        );

        // Selesaikan ekstraksi OCR
        ocrCompleter.complete('''
Bank Jago
Transaksi Berhasil
Penerima
Tahu Walik Pak Eko
Total Transaksi
Rp125,000.00
''');
        await tester.pumpAndSettle();

        // Loading banner hilang & file cache sementara sudah dihapus
        expect(
          find.byKey(const Key('share_intake_loading_banner')),
          findsNothing,
        );
        expect(tempReceiptFile.existsSync(), isFalse);

        // QuickAddTransactionSheet otomatis terbuka dengan data prefill
        expect(find.text('Catat Transaksi'), findsOneWidget);

        final amountField = tester.widget<TextField>(
          find.byKey(const Key('quick_add_amount_field')),
        );
        expect(amountField.controller?.text, equals('125.000'));

        final noteField = tester.widget<TextField>(
          find.byKey(const Key('quick_add_note_field')),
        );
        expect(noteField.controller?.text, equals('Tahu Walik Pak Eko'));

        final jagoChip = tester.widget<ChoiceChip>(
          find.byKey(const Key('chip_account_account_bank_jago')),
        );
        expect(jagoChip.selected, isTrue);

        await db.close();
      },
    );

    testWidgets(
      '5. Warm Start & Anti-Duplikasi: Menerima onSharedPayloadReceived saat HomeScreen aktif, mencegah sheet ganda, dan menyimpan transaksi',
      (tester) async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(shareChannel, (call) async {
          if (call.method == 'getInitialSharedPayload') {
            return null;
          }
          return null;
        });

        final shareService = ShareIntakeService(
          debugIsAndroidOverride: true,
        );

        final db = AppDatabase.forTesting(NativeDatabase.memory());
        const engine = RecalculationEngine();
        final repo = FinanceRepository(db: db, engine: engine);
        await repo.initialize(currentTimestamp: fixedNow);

        await tester.pumpWidget(
          buildTestApp(
            db: db,
            engine: engine,
            repo: repo,
            shareService: shareService,
          ),
        );
        await tester.pumpAndSettle();

        // Pastikan awalnya tidak ada bottom sheet terbuka
        expect(find.text('Catat Transaksi'), findsNothing);

        // Kirim event Warm Start dari Android onNewIntent
        await sendPlatformMethodCall(
          'onSharedPayloadReceived',
          <String, dynamic>{
            'type': 'text',
            'text': '''
GoPay
Pembayaran Berhasil
Merchant: Kopi Tuku Cipete
Total Pembayaran
Rp 28.000,-
''',
          },
        );
        await tester.pumpAndSettle();

        // QuickAddTransactionSheet terbuka otomatis dengan data GoPay
        expect(find.text('Catat Transaksi'), findsOneWidget);
        final amountField = tester.widget<TextField>(
          find.byKey(const Key('quick_add_amount_field')),
        );
        expect(amountField.controller?.text, equals('28.000'));

        final noteField = tester.widget<TextField>(
          find.byKey(const Key('quick_add_note_field')),
        );
        expect(noteField.controller?.text, equals('Kopi Tuku Cipete'));

        final gopayChip = tester.widget<ChoiceChip>(
          find.byKey(const Key('chip_account_account_gopay')),
        );
        expect(gopayChip.selected, isTrue);

        // Kirim payload kedua saat sheet pertama masih terbuka -> harus diabaikan (anti-duplikasi)
        await sendPlatformMethodCall(
          'onSharedPayloadReceived',
          <String, dynamic>{
            'type': 'text',
            'text': 'Merchant: Duplikat\nTotal Rp 99.000',
          },
        );
        await tester.pumpAndSettle();

        // Nilai pada sheet tetap transaksi pertama (tidak tertumpuk sheet kedua)
        expect(find.text('Catat Transaksi'), findsOneWidget);
        expect(noteField.controller?.text, equals('Kopi Tuku Cipete'));

        // Simpan transaksi dari sheet
        final submitBtn = find.byKey(const Key('btn_submit_transaction'));
        await tester.ensureVisible(submitBtn);
        await tester.tap(submitBtn);
        await tester.pumpAndSettle();

        final txs = await repo.getTransactions();
        expect(txs, hasLength(1));
        expect(txs.first.amount, equals(28000));
        expect(txs.first.merchantOrNote, equals('Kopi Tuku Cipete'));
        expect(txs.first.accountId, equals('account_gopay'));

        await db.close();
      },
    );

    testWidgets(
      '6. Menampilkan SnackBar ramah jika gambar yang dibagikan gagal dibaca atau tidak mengandung teks transaksi',
      (tester) async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(shareChannel, (call) async => null);

        final shareService = ShareIntakeService(
          debugIsAndroidOverride: true,
          customImageTextExtractor: (_) async => '   ***   ',
        );

        final db = AppDatabase.forTesting(NativeDatabase.memory());
        const engine = RecalculationEngine();
        final repo = FinanceRepository(db: db, engine: engine);
        await repo.initialize(currentTimestamp: fixedNow);

        await tester.pumpWidget(
          buildTestApp(
            db: db,
            engine: engine,
            repo: repo,
            shareService: shareService,
          ),
        );
        await tester.pumpAndSettle();

        await sendPlatformMethodCall(
          'onSharedPayloadReceived',
          <String, dynamic>{
            'type': 'image',
            'imagePath': '/tmp/non_existent_blank_receipt.jpg',
          },
        );
        await tester.pumpAndSettle();

        // Sheet tidak dibuka, melainkan muncul SnackBar peringatan ramah
        expect(find.text('Catat Transaksi'), findsNothing);
        expect(find.byType(SnackBar), findsOneWidget);
        expect(
          find.textContaining('Gagal membaca nominal atau nama merchant'),
          findsOneWidget,
        );

        await db.close();
      },
    );
  });
}
