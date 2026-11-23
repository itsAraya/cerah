import 'dart:io';

import 'package:cerah/core/database/app_database.dart';
import 'package:cerah/core/engine/recalculation_engine.dart';
import 'package:cerah/core/localization/app_strings.dart';
import 'package:cerah/core/models/pocket_model.dart';
import 'package:cerah/core/models/receivable_participant_model.dart';
import 'package:cerah/core/preferences/app_preferences_provider.dart';
import 'package:cerah/core/providers/finance_providers.dart';
import 'package:cerah/core/repositories/finance_repository.dart';
import 'package:cerah/core/services/screen_brightness_service.dart';
import 'package:cerah/core/theme/app_theme.dart';
import 'package:cerah/features/cycle_settings/presentation/cycle_settings_screen.dart';
import 'package:cerah/features/home/presentation/home_screen.dart';
import 'package:cerah/features/pockets/presentation/split_bill_screen.dart';
import 'package:cerah/features/pockets/presentation/widgets/receivable_detail_sheet.dart';
import 'package:cerah/features/qris/data/my_qris_service.dart';
import 'package:cerah/features/qris/presentation/my_qris_sheet.dart';
import 'package:cerah/features/scanner/presentation/receipt_scanner_screen.dart';
import 'package:cerah/features/transactions/presentation/widgets/quick_add_transaction_sheet.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

// 1x1 PNG transparan valid untuk unit/widget test tanpa tergantung file asset
final Uint8List _kSamplePngBytes = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
  0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
  0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const fixedNow = 1700000000000;
  const mediaStoreChannel = MethodChannel(MyQrisService.mediaStoreChannelName);
  const brightnessChannel = MethodChannel(ScreenBrightnessService.channelName);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(mediaStoreChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(brightnessChannel, null);
  });

  Future<(AppDatabase, FinanceRepository)> createSeededRepo() async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const engine = RecalculationEngine();
    final repo = FinanceRepository(db: db, engine: engine);
    await repo.initialize(currentTimestamp: fixedNow);
    return (db, repo);
  }

  group('MyQrisService Unit Tests (User-Uploaded Only)', () {
    test(
      'Default empty state (null), file 0-byte aman null, unggah lokal, share, download Desktop/Android, & hapus lokal',
      () async {
        final tempDocs = Directory.systemTemp.createTempSync('cerah_qris_docs_');
        final tempDownloads =
            Directory.systemTemp.createTempSync('cerah_qris_dl_');
        addTearDown(() {
          if (tempDocs.existsSync()) tempDocs.deleteSync(recursive: true);
          if (tempDownloads.existsSync()) {
            tempDownloads.deleteSync(recursive: true);
          }
        });

        String? capturedShareCaption;
        Uint8List? capturedShareBytes;

        final desktopService = MyQrisService(
          debugIsAndroidOverride: false,
          customDocumentsDirProvider: () async => tempDocs,
          customDownloadsDirProvider: () async => tempDownloads,
          customImagePicker: () async => _kSamplePngBytes,
          customShareHandler: (bytes, caption) async {
            capturedShareBytes = bytes;
            capturedShareCaption = caption;
          },
        );

        // 1. Default tanpa file lokal -> null (tidak ada aset QRIS pribadi di APK)
        expect(await desktopService.loadQrisImage(), isNull);
        await expectLater(
          () => desktopService.shareQris(),
          throwsA(isA<StateError>()),
        );
        await expectLater(
          () => desktopService.downloadQris(),
          throwsA(isA<StateError>()),
        );

        // 1B. File kosong (0 byte) di disk -> aman mengembalikan null
        final emptyFile =
            File(p.join(tempDocs.path, MyQrisService.customFileName));
        emptyFile.writeAsBytesSync(const []);
        expect(await desktopService.loadQrisImage(), isNull);

        // 2. Pick & save custom QRIS locally
        final customData = await desktopService.pickAndSaveCustomQris();
        expect(customData, isNotNull);
        expect(File(customData!.localFilePath).existsSync(), isTrue);

        final reloaded = await desktopService.loadQrisImage();
        expect(reloaded, isNotNull);
        expect(reloaded!.bytes, equals(_kSamplePngBytes));

        // 3. Share QRIS with bill caption
        await desktopService.shareQris(
          imageData: reloaded,
          caption: 'Tagihan Futsal Rp 10.500',
        );
        expect(capturedShareBytes, equals(_kSamplePngBytes));
        expect(capturedShareCaption, equals('Tagihan Futsal Rp 10.500'));

        // 4. Desktop download writes PNG to Downloads directory
        final downloadedPath =
            await desktopService.downloadQris(imageData: reloaded);
        expect(File(downloadedPath).existsSync(), isTrue);
        expect(downloadedPath, endsWith('.png'));

        // 5. Android download invokes MediaStore MethodChannel
        String? savedFileNameOnAndroid;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(mediaStoreChannel, (call) async {
          if (call.method == 'saveImageToGallery') {
            final args = call.arguments as Map<Object?, Object?>;
            savedFileNameOnAndroid = args['fileName']?.toString();
            return 'Pictures/Cerah/$savedFileNameOnAndroid';
          }
          return null;
        });

        final androidService = MyQrisService(
          debugIsAndroidOverride: true,
          customDocumentsDirProvider: () async => tempDocs,
        );
        final galleryPath = await androidService.downloadQris();
        expect(savedFileNameOnAndroid, startsWith('Cerah_QRIS_'));
        expect(galleryPath, startsWith('Pictures/Cerah/'));

        // 6. Delete local QRIS returns to null
        await desktopService.deleteCustomQris();
        expect(File(customData.localFilePath).existsSync(), isFalse);
        expect(await desktopService.loadQrisImage(), isNull);
      },
    );
  });

  group('MyQrisSheet Widget & Integration Tests', () {
    testWidgets(
      '1. Membuka MyQrisSheet dari HomeHeader & CycleSettingsScreen: Empty State -> Unggah -> Share/Download/Change -> Hapus kembali ke Empty State',
      (tester) async {
        final (db, repo) = await createSeededRepo();
        final tempDocs = Directory.systemTemp.createTempSync('cerah_qris_ui_');
        final tempDownloads =
            Directory.systemTemp.createTempSync('cerah_qris_ui_dl_');
        addTearDown(() {
          if (tempDocs.existsSync()) tempDocs.deleteSync(recursive: true);
          if (tempDownloads.existsSync()) {
            tempDownloads.deleteSync(recursive: true);
          }
        });

        var shareCalled = false;
        final mockQrisService = MyQrisService(
          debugIsAndroidOverride: false,
          customDocumentsDirProvider: () async => tempDocs,
          customDownloadsDirProvider: () async => tempDownloads,
          customImagePicker: () async => _kSamplePngBytes,
          customShareHandler: (_, _) async {
            shareCalled = true;
          },
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              financeRepositoryProvider.overrideWithValue(repo),
              myQrisServiceProvider.overrideWithValue(mockQrisService),
              currentTimeProvider.overrideWithValue(fixedNow),
              transactionClockProvider.overrideWithValue(() => fixedNow),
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

        // Buka dari HomeHeader -> default menampilkan Empty State
        await tester.tap(find.byKey(const Key('btn_my_qris')));
        await tester.pumpAndSettle();

        expect(find.byType(MyQrisSheet), findsOneWidget);
        expect(find.byKey(const Key('my_qris_empty_state')), findsOneWidget);
        expect(find.byKey(const Key('btn_upload_my_qris')), findsOneWidget);
        expect(find.byKey(const Key('my_qris_white_card')), findsNothing);

        // Pilih & simpan gambar QRIS lokal -> berpindah ke kartu putih #FFFFFF
        await tester.tap(find.byKey(const Key('btn_upload_my_qris')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('my_qris_empty_state')), findsNothing);
        expect(find.byKey(const Key('my_qris_white_card')), findsOneWidget);
        expect(find.byKey(const Key('btn_delete_my_qris')), findsOneWidget);

        // Uji tombol Share, Download, dan Ganti QRIS
        await tester.ensureVisible(find.byKey(const Key('btn_share_my_qris')));
        await tester.tap(find.byKey(const Key('btn_share_my_qris')));
        await tester.pumpAndSettle();
        expect(shareCalled, isTrue);

        await tester
            .ensureVisible(find.byKey(const Key('btn_download_my_qris')));
        await tester.tap(find.byKey(const Key('btn_download_my_qris')));
        await tester.pumpAndSettle();
        expect(find.byType(SnackBar), findsOneWidget);

        await tester.ensureVisible(find.byKey(const Key('btn_change_my_qris')));
        await tester.tap(find.byKey(const Key('btn_change_my_qris')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('my_qris_white_card')), findsOneWidget);

        // Uji Hapus QRIS melalui dialog konfirmasi -> kembali ke Empty State
        await tester.ensureVisible(find.byKey(const Key('btn_delete_my_qris')));
        await tester.tap(find.byKey(const Key('btn_delete_my_qris')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('btn_confirm_delete_qris')), findsOneWidget);

        await tester.tap(find.byKey(const Key('btn_confirm_delete_qris')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('my_qris_empty_state')), findsOneWidget);
        expect(find.byKey(const Key('my_qris_white_card')), findsNothing);

        // Tutup sheet, navigasi ke CycleSettingsScreen dan buka My QRIS dari sana
        Navigator.of(tester.element(find.byType(MyQrisSheet))).pop();
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('btn_cycle_settings')));
        await tester.pumpAndSettle();
        expect(find.byType(CycleSettingsScreen), findsOneWidget);

        await tester.ensureVisible(find.byKey(const Key('btn_settings_my_qris')));
        await tester.tap(find.byKey(const Key('btn_settings_my_qris')));
        await tester.pumpAndSettle();
        expect(find.byType(MyQrisSheet), findsOneWidget);
        expect(find.byKey(const Key('my_qris_empty_state')), findsOneWidget);

        await db.close();
      },
    );

    testWidgets(
      '2. Membuka MyQrisSheet dari ReceivableDetailSheet membawa judul, nominal sisa tagihan, dan caption rincian WhatsApp',
      (tester) async {
        final (db, repo) = await createSeededRepo();
        final tempDocs = Directory.systemTemp.createTempSync('cerah_qris_rec_');
        addTearDown(() {
          if (tempDocs.existsSync()) tempDocs.deleteSync(recursive: true);
        });

        await repo.saveSplitBillReceivable(
          title: 'Lapangan Futsal',
          icon: 'handshake',
          participants: const [
            ReceivableParticipantModel(
              id: 'rp_me',
              pocketId: '',
              name: 'Aku',
              shareAmount: 10500,
              paidAmount: 0,
              isMe: true,
              createdAt: fixedNow,
            ),
            ReceivableParticipantModel(
              id: 'rp_budi',
              pocketId: '',
              name: 'Budi',
              shareAmount: 10500,
              paidAmount: 0,
              isMe: false,
              createdAt: fixedNow + 1,
            ),
          ],
          recordExpenseNow: false,
          totalBillAmount: 21000,
          timestamp: fixedNow,
        );

        final pockets = await repo.getPockets();
        final futsalPocket = pockets.firstWhere(
          (p) => p.behaviorType == PocketModel.behaviorDebtReceivable,
        );

        String? sharedCaption;
        final mockQrisService = MyQrisService(
          debugIsAndroidOverride: false,
          customDocumentsDirProvider: () async => tempDocs,
          customImagePicker: () async => _kSamplePngBytes,
          customShareHandler: (_, caption) async {
            sharedCaption = caption;
          },
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              financeRepositoryProvider.overrideWithValue(repo),
              myQrisServiceProvider.overrideWithValue(mockQrisService),
              currentTimeProvider.overrideWithValue(fixedNow),
              transactionClockProvider.overrideWithValue(() => fixedNow),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              locale: const Locale('id'),
              localizationsDelegates: AppStrings.localizationsDelegates,
              supportedLocales: AppStrings.supportedLocales,
              home: Scaffold(
                body: Builder(
                  builder: (context) => Center(
                    child: FilledButton(
                      onPressed: () => showReceivableDetailSheet(
                        context,
                        pocket: futsalPocket,
                      ),
                      child: const Text('Open Detail'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Open Detail'));
        await tester.pumpAndSettle();

        // Tap Tampilkan QRIS Saya dari ReceivableDetailSheet
        await tester
            .tap(find.byKey(const Key('btn_show_my_qris_from_receivable')));
        await tester.pumpAndSettle();

        expect(find.byType(MyQrisSheet), findsOneWidget);
        expect(find.byKey(const Key('my_qris_bill_header')), findsOneWidget);
        expect(
          find.text('Tagihan: Lapangan Futsal • Rp 10.500'),
          findsOneWidget,
        );
        expect(find.byKey(const Key('my_qris_empty_state')), findsOneWidget);

        // Unggah QRIS langsung dari sheet -> lalu bagikan dengan caption WhatsApp
        await tester.tap(find.byKey(const Key('btn_upload_my_qris')));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byKey(const Key('btn_share_my_qris')));
        await tester.tap(find.byKey(const Key('btn_share_my_qris')));
        await tester.pumpAndSettle();
        expect(sharedCaption, isNotNull);
        expect(sharedCaption, contains('Lapangan Futsal'));
        expect(sharedCaption, contains('Budi'));

        await db.close();
      },
    );

    testWidgets(
      '3. Regression 360x800: 0 overflow pada HomeHeader, MyQrisSheet (empty state & kartu putih #FFFFFF di Dark Mode), & ReceiptScannerScreen untuk ID/EN & Light/Dark',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final (db, repo) = await createSeededRepo();
        final tempDocs = Directory.systemTemp.createTempSync('cerah_qris_360_');
        addTearDown(() {
          if (tempDocs.existsSync()) tempDocs.deleteSync(recursive: true);
        });

        final mockQrisService = MyQrisService(
          debugIsAndroidOverride: false,
          customDocumentsDirProvider: () async => tempDocs,
          customImagePicker: () async => _kSamplePngBytes,
        );

        for (final locale in [const Locale('id'), const Locale('en')]) {
          for (final isDark in [false, true]) {
            await mockQrisService.deleteCustomQris();

            SharedPreferences.setMockInitialValues({});
            final prefs = await SharedPreferences.getInstance();
            final notifier = AppPreferencesNotifier(
              initialState: AppPreferencesState(
                themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
                locale: locale,
              ),
              prefs: prefs,
            );

            // A. HomeScreen + MyQrisSheet (verifikasi 0 overflow di empty state & populated white card)
            await tester.pumpWidget(
              ProviderScope(
                key: UniqueKey(),
                overrides: [
                  appDatabaseProvider.overrideWithValue(db),
                  financeRepositoryProvider.overrideWithValue(repo),
                  myQrisServiceProvider.overrideWithValue(mockQrisService),
                  appPreferencesProvider.overrideWith((_) => notifier),
                  currentTimeProvider.overrideWithValue(fixedNow),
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

            await tester.tap(find.byKey(const Key('btn_my_qris')));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(find.byKey(const Key('my_qris_empty_state')), findsOneWidget);

            // Unggah QRIS -> pastikan kartu QRIS selalu putih murni (#FFFFFF) meski Dark Mode
            await tester.tap(find.byKey(const Key('btn_upload_my_qris')));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            final whiteCard = tester.widget<Container>(
              find.byKey(const Key('my_qris_white_card')),
            );
            final boxDecoration = whiteCard.decoration! as BoxDecoration;
            expect(boxDecoration.color, equals(Colors.white));

            // B. ReceiptScannerScreen dengan form editable terbuka di 360x800
            final scannerNotifier = AppPreferencesNotifier(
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
                  financeRepositoryProvider.overrideWithValue(repo),
                  appPreferencesProvider.overrideWith((_) => scannerNotifier),
                ],
                child: MaterialApp(
                  theme: AppTheme.lightTheme,
                  darkTheme: AppTheme.darkTheme,
                  themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
                  locale: locale,
                  localizationsDelegates: AppStrings.localizationsDelegates,
                  supportedLocales: AppStrings.supportedLocales,
                  home: const ReceiptScannerScreen(),
                ),
              ),
            );
            await tester.pumpAndSettle();
            await tester.tap(find.byKey(const Key('btn_sample_mechin')));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }
        }

        await db.close();
      },
    );

    testWidgets(
      '4. Auto-Brightness MyQrisSheet: setBrightness(1.0) & resetBrightness() tepat sekali saat ditutup dari empty state maupun setelah unggah/hapus (Android), serta aman di non-Android',
      (tester) async {
        final (db, repo) = await createSeededRepo();
        final tempDocs = Directory.systemTemp.createTempSync('cerah_qris_br_');
        addTearDown(() {
          if (tempDocs.existsSync()) tempDocs.deleteSync(recursive: true);
        });

        final brightnessCalls = <(String, Object?)>[];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(brightnessChannel, (call) async {
          brightnessCalls.add((call.method, call.arguments));
          return true;
        });

        final mockQrisService = MyQrisService(
          debugIsAndroidOverride: false,
          customDocumentsDirProvider: () async => tempDocs,
          customImagePicker: () async => _kSamplePngBytes,
        );

        // A. Mode Android: boost 1.0 saat dibuka di empty state, restore tepat 1x saat ditutup
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              financeRepositoryProvider.overrideWithValue(repo),
              myQrisServiceProvider.overrideWithValue(mockQrisService),
              screenBrightnessServiceProvider.overrideWithValue(
                const ScreenBrightnessService(debugIsAndroidOverride: true),
              ),
              currentTimeProvider.overrideWithValue(fixedNow),
              transactionClockProvider.overrideWithValue(() => fixedNow),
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
        expect(brightnessCalls, isEmpty);

        // Sesi 1: Tutup langsung dari Empty State
        await tester.tap(find.byKey(const Key('btn_my_qris')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('my_qris_empty_state')), findsOneWidget);

        expect(brightnessCalls.length, equals(1));
        expect(brightnessCalls.first.$1, equals('setBrightness'));
        expect(
          (brightnessCalls.first.$2! as Map<Object?, Object?>)['brightness'],
          equals(1.0),
        );

        Navigator.of(tester.element(find.byType(MyQrisSheet))).pop();
        await tester.pumpAndSettle();
        expect(find.byType(MyQrisSheet), findsNothing);
        expect(brightnessCalls.length, equals(2));
        expect(brightnessCalls[1].$1, equals('resetBrightness'));

        // Sesi 2: Buka -> unggah -> hapus -> tutup -> tetap boost 1x & restore 1x
        brightnessCalls.clear();
        await tester.tap(find.byKey(const Key('btn_my_qris')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('btn_upload_my_qris')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(const Key('btn_delete_my_qris')));
        await tester.tap(find.byKey(const Key('btn_delete_my_qris')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('btn_confirm_delete_qris')));
        await tester.pumpAndSettle();

        Navigator.of(tester.element(find.byType(MyQrisSheet))).pop();
        await tester.pumpAndSettle();
        expect(brightnessCalls.length, equals(2));
        expect(brightnessCalls[0].$1, equals('setBrightness'));
        expect(brightnessCalls[1].$1, equals('resetBrightness'));

        // B. Mode non-Android: tidak memanggil channel sama sekali
        brightnessCalls.clear();
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              financeRepositoryProvider.overrideWithValue(repo),
              myQrisServiceProvider.overrideWithValue(mockQrisService),
              screenBrightnessServiceProvider.overrideWithValue(
                const ScreenBrightnessService(debugIsAndroidOverride: false),
              ),
              currentTimeProvider.overrideWithValue(fixedNow),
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

        await tester.tap(find.byKey(const Key('btn_my_qris')));
        await tester.pumpAndSettle();
        Navigator.of(tester.element(find.byType(MyQrisSheet))).pop();
        await tester.pumpAndSettle();
        expect(brightnessCalls, isEmpty);

        await db.close();
      },
    );

    testWidgets(
      '5. Regression 360x800 dengan 10 akun & 16 kategori: 0 overflow pada QuickAddTransactionSheet (Expense/Income/Transfer), SplitBillScreen, & ReceivableDetailSheet (ID/EN & Light/Dark)',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final (db, repo) = await createSeededRepo();
        // Pastikan 10 akun & 16 kategori aktif di DB test
        expect((await repo.getAccounts()).length, equals(10));
        expect((await repo.getCategories()).length, equals(16));

        // Siapkan 1 pocket piutang untuk menguji dialog pelunasan ReceivableDetailSheet dengan 9 akun LIQUID
        await repo.saveSplitBillReceivable(
          title: 'Patungan Kopi',
          icon: 'handshake',
          participants: const [
            ReceivableParticipantModel(
              id: 'rp_360_me',
              pocketId: '',
              name: 'Aku',
              shareAmount: 15000,
              paidAmount: 0,
              isMe: true,
              createdAt: fixedNow,
            ),
            ReceivableParticipantModel(
              id: 'rp_360_andi',
              pocketId: '',
              name: 'Andi',
              shareAmount: 15000,
              paidAmount: 0,
              isMe: false,
              createdAt: fixedNow + 1,
            ),
          ],
          recordExpenseNow: false,
          totalBillAmount: 30000,
          timestamp: fixedNow,
        );
        final receivablePocket = (await repo.getPockets()).firstWhere(
          (p) => p.behaviorType == PocketModel.behaviorDebtReceivable,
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

            // A. QuickAddTransactionSheet (10 akun & 16 kategori di tab Expense, Income, dan Transfer)
            await tester.pumpWidget(
              ProviderScope(
                key: UniqueKey(),
                overrides: [
                  appDatabaseProvider.overrideWithValue(db),
                  financeRepositoryProvider.overrideWithValue(repo),
                  appPreferencesProvider.overrideWith((_) => notifier),
                  currentTimeProvider.overrideWithValue(fixedNow),
                ],
                child: MaterialApp(
                  theme: AppTheme.lightTheme,
                  darkTheme: AppTheme.darkTheme,
                  themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
                  locale: locale,
                  localizationsDelegates: AppStrings.localizationsDelegates,
                  supportedLocales: AppStrings.supportedLocales,
                  home: Scaffold(
                    body: Builder(
                      builder: (context) => Center(
                        child: FilledButton(
                          key: const Key('open_quick_add_360'),
                          onPressed: () => showQuickAddTransactionSheet(context),
                          child: const Text('Open QuickAdd'),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            await tester.tap(find.byKey(const Key('open_quick_add_360')));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(
              find.byKey(const Key('chip_account_account_shopeepay')),
              findsOneWidget,
            );
            expect(
              find.byKey(const Key('chip_account_account_flip')),
              findsOneWidget,
            );

            // Pindah ke tab Transfer (menampilkan 2 daftar Wrap 10 akun)
            await tester.tap(find.byKey(const Key('tab_type_transfer')));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(
              find.byKey(const Key('chip_dest_account_account_bsi')),
              findsOneWidget,
            );

            Navigator.of(tester.element(find.byType(QuickAddTransactionSheet)))
                .pop();
            await tester.pumpAndSettle();

            // B. SplitBillScreen dengan 9 akun LIQUID
            final splitNotifier = AppPreferencesNotifier(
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
                  financeRepositoryProvider.overrideWithValue(repo),
                  appPreferencesProvider.overrideWith((_) => splitNotifier),
                  currentTimeProvider.overrideWithValue(fixedNow),
                ],
                child: MaterialApp(
                  theme: AppTheme.lightTheme,
                  darkTheme: AppTheme.darkTheme,
                  themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
                  locale: locale,
                  localizationsDelegates: AppStrings.localizationsDelegates,
                  supportedLocales: AppStrings.supportedLocales,
                  home: const SplitBillScreen(),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            // C. ReceivableDetailSheet + dialog pelunasan 9 akun LIQUID
            final recNotifier = AppPreferencesNotifier(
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
                  financeRepositoryProvider.overrideWithValue(repo),
                  appPreferencesProvider.overrideWith((_) => recNotifier),
                  currentTimeProvider.overrideWithValue(fixedNow),
                ],
                child: MaterialApp(
                  theme: AppTheme.lightTheme,
                  darkTheme: AppTheme.darkTheme,
                  themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
                  locale: locale,
                  localizationsDelegates: AppStrings.localizationsDelegates,
                  supportedLocales: AppStrings.supportedLocales,
                  home: Scaffold(
                    body: Builder(
                      builder: (context) => Center(
                        child: FilledButton(
                          key: const Key('open_rec_360'),
                          onPressed: () => showReceivableDetailSheet(
                            context,
                            pocket: receivablePocket,
                          ),
                          child: const Text('Open Rec'),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            await tester.tap(find.byKey(const Key('open_rec_360')));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            // Buka dialog pelunasan (menampilkan 9 chip akun LIQUID di dalam AlertDialog)
            final fullBtn = find.byKey(const Key('btn_settle_full_rp_360_andi'));
            await tester.ensureVisible(fullBtn);
            await tester.tap(fullBtn);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(
              find.byKey(const Key('settle_account_account_bsi')),
              findsOneWidget,
            );
          }
        }

        await db.close();
      },
    );
  });
}
