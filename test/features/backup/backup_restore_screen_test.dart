import 'package:cerah/core/database/app_database.dart';
import 'package:cerah/core/engine/recalculation_engine.dart';
import 'package:cerah/core/localization/app_strings.dart';
import 'package:cerah/core/models/pocket_model.dart';
import 'package:cerah/core/models/transaction_model.dart';
import 'package:cerah/core/providers/finance_providers.dart';
import 'package:cerah/core/repositories/finance_repository.dart';
import 'package:cerah/core/theme/app_theme.dart';
import 'package:cerah/features/backup/data/backup_file_handler.dart';
import 'package:cerah/features/backup/domain/backup_service.dart';
import 'package:cerah/features/backup/presentation/backup_restore_screen.dart';
import 'package:cerah/features/cycle_settings/presentation/cycle_settings_screen.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeBackupFileHandler extends BackupFileHandler {
  String? lastExportedFileName;
  String? lastExportedJsonContent;
  BackupExportResult nextExportResult = const BackupExportResult(
    status: BackupExportStatus.success,
    fileName: 'cerah_backup_20261123_100000.json',
    filePath: '/tmp/cerah_backup_20261123_100000.json',
    sharedViaSheet: false,
  );
  BackupPickedFile? nextPickedFile;
  Object? pickError;

  _FakeBackupFileHandler({
    this.nextPickedFile,
  });

  @override
  Future<BackupExportResult> exportBackupFile({
    required String fileName,
    required String jsonContent,
  }) async {
    lastExportedFileName = fileName;
    lastExportedJsonContent = jsonContent;
    return nextExportResult;
  }

  @override
  Future<BackupPickedFile?> pickBackupJsonFile() async {
    if (pickError != null) {
      throw pickError!;
    }
    return nextPickedFile;
  }
}

void main() {
  final fixedNow = DateTime(2026, 11, 23, 10, 0, 0).millisecondsSinceEpoch;

  Widget buildTestApp({
    required AppDatabase db,
    required FinanceRepository repo,
    required BackupFileHandler fileHandler,
    required Widget home,
    Locale locale = const Locale('id'),
    ThemeMode themeMode = ThemeMode.light,
  }) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        financeRepositoryProvider.overrideWithValue(repo),
        currentTimeProvider.overrideWithValue(fixedNow),
        transactionClockProvider.overrideWithValue(() => fixedNow),
        backupFileHandlerProvider.overrideWithValue(fileHandler),
      ],
      child: MaterialApp(
        locale: locale,
        themeMode: themeMode,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        supportedLocales: AppStrings.supportedLocales,
        localizationsDelegates: AppStrings.localizationsDelegates,
        home: home,
      ),
    );
  }

  void assertAppBarTitleNoEllipsis(WidgetTester tester, String titleText) {
    final titleFinder = find.descendant(
      of: find.byType(AppBar),
      matching: find.text(titleText),
    );
    expect(titleFinder, findsOneWidget);
    final textWidget = tester.widget<Text>(titleFinder);
    final renderBox = tester.renderObject<RenderBox>(titleFinder);
    final painter = TextPainter(
      text: TextSpan(
        text: titleText,
        style: textWidget.style ??
            Theme.of(tester.element(titleFinder)).appBarTheme.titleTextStyle,
      ),
      maxLines: 1,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: renderBox.size.width + 1);
    expect(painter.didExceedMaxLines, isFalse);
  }

  testWidgets(
    'CycleSettingsScreen opens BackupRestoreScreen and exports valid JSON backup',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      const engine = RecalculationEngine();
      final repo = FinanceRepository(db: db, engine: engine);
      await repo.initialize(currentTimestamp: fixedNow);
      final fakeHandler = _FakeBackupFileHandler();

      await tester.pumpWidget(
        buildTestApp(
          db: db,
          repo: repo,
          fileHandler: fakeHandler,
          home: const CycleSettingsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      final entryFinder = find.byKey(const Key('btn_backup_restore_settings'));
      await tester.ensureVisible(entryFinder);
      await tester.tap(entryFinder);
      await tester.pumpAndSettle();

      expect(find.byType(BackupRestoreScreen), findsOneWidget);
      expect(find.byKey(const Key('backup_privacy_banner')), findsOneWidget);

      await tester.tap(find.byKey(const Key('btn_export_backup')));
      await tester.pumpAndSettle();

      expect(
        fakeHandler.lastExportedFileName,
        'cerah_backup_20261123_100000.json',
      );
      expect(fakeHandler.lastExportedJsonContent, isNotNull);

      final validator = BackupService(db: db, clock: () => fixedNow);
      final validation =
          validator.validateBackupJson(fakeHandler.lastExportedJsonContent!);
      expect(validation.isValid, isTrue);
      expect(validation.preview!.accountCount, 10);

      expect(find.textContaining('Backup tersimpan di:'), findsOneWidget);

      await db.close();
    },
  );

  testWidgets(
    'Import flow shows preview confirmation dialog, supports cancel & confirm restore with reactive Riverpod refresh',
    (tester) async {
      // 1. Prepare a rich backup JSON from a source DB
      final sourceDb = AppDatabase.forTesting(NativeDatabase.memory());
      const engine = RecalculationEngine();
      final sourceRepo = FinanceRepository(db: sourceDb, engine: engine);
      await sourceRepo.initialize(currentTimestamp: fixedNow);
      await sourceRepo.createPocket(
        const PocketModel(
          id: 'pocket_kakak',
          name: 'Kirim Kakak',
          icon: 'family_restroom',
          behaviorType: PocketModel.behaviorFixedCommitment,
          targetAmount: 400000,
          allocatedAmount: 200000,
        ),
      );
      await sourceRepo.recordTransaction(
        TransactionModel(
          id: 'tx_gaji_restore',
          type: 'INCOME',
          amount: 1000000,
          accountId: 'account_bank_jago',
          categoryId: 'cat_gaji',
          merchantOrNote: 'Gaji Restored',
          isPrimaryIncome: true,
          timestamp: fixedNow,
        ),
      );
      final sourceBackupService =
          BackupService(db: sourceDb, clock: () => fixedNow);
      final validJson =
          await sourceBackupService.exportToJson(exportedAtMs: fixedNow);
      await sourceDb.close();

      // 2. Target DB starts fresh (0 pockets, 0 transactions)
      final targetDb = AppDatabase.forTesting(NativeDatabase.memory());
      final targetRepo = FinanceRepository(db: targetDb, engine: engine);
      await targetRepo.initialize(currentTimestamp: fixedNow);

      final fakeHandler = _FakeBackupFileHandler(
        nextPickedFile: BackupPickedFile(
          fileName: 'cerah_backup_20261123_100000.json',
          content: validJson,
        ),
      );

      await tester.pumpWidget(
        buildTestApp(
          db: targetDb,
          repo: targetRepo,
          fileHandler: fakeHandler,
          home: const BackupRestoreScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Initially 0 pockets and 0 transactions in target DB
      expect((await targetDb.select(targetDb.pockets).get()), isEmpty);
      expect((await targetDb.select(targetDb.transactions).get()), isEmpty);

      // Tap Import -> dialog opens with preview & warning
      final importBtn = find.byKey(const Key('btn_import_backup'));
      await tester.ensureVisible(importBtn);
      await tester.tap(importBtn);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('backup_restore_confirm_dialog')),
        findsOneWidget,
      );
      expect(find.text('Konfirmasi Pulihkan Data'), findsOneWidget);
      expect(find.text('Data Lokal Akan Diganti'), findsOneWidget);
      expect(find.text('cerah_backup_20261123_100000.json'), findsOneWidget);

      // Cancel first -> DB remains untouched
      await tester.tap(find.byKey(const Key('btn_cancel_restore_backup')));
      await tester.pumpAndSettle();
      expect((await targetDb.select(targetDb.pockets).get()), isEmpty);
      expect((await targetDb.select(targetDb.transactions).get()), isEmpty);

      // Tap Import again -> Confirm Restore
      await tester.ensureVisible(importBtn);
      await tester.tap(importBtn);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('btn_confirm_restore_backup')));
      await tester.pumpAndSettle();

      // Verify target DB updated atomically & snackbar shown
      expect((await targetDb.select(targetDb.pockets).get()).length, 1);
      expect((await targetDb.select(targetDb.transactions).get()).length, 1);
      expect(
        find.text('Data berhasil dipulihkan! 1 transaksi & 1 pocket dimuat.'),
        findsOneWidget,
      );

      // Verify Riverpod providers refreshed reactively on screen
      final element = tester.element(find.byType(BackupRestoreScreen));
      final container = ProviderScope.containerOf(element);
      final safeToSpend = container.read(mainSafeToSpendProvider);
      expect(safeToSpend.hasValue, isTrue);
      // 1,000,000 income - 400,000 pocket (200k initial + 200k auto-split 50%) = 600,000
      expect(safeToSpend.value, 600000);

      await targetDb.close();
    },
  );

  testWidgets(
    'Import rejects corrupt JSON and oversized files without modifying local DB',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      const engine = RecalculationEngine();
      final repo = FinanceRepository(db: db, engine: engine);
      await repo.initialize(currentTimestamp: fixedNow);

      final fakeHandler = _FakeBackupFileHandler(
        nextPickedFile: const BackupPickedFile(
          fileName: 'corrupt.json',
          content: '{invalid-json',
        ),
      );

      await tester.pumpWidget(
        buildTestApp(
          db: db,
          repo: repo,
          fileHandler: fakeHandler,
          home: const BackupRestoreScreen(),
        ),
      );
      await tester.pumpAndSettle();

      final importBtn = find.byKey(const Key('btn_import_backup'));
      await tester.ensureVisible(importBtn);
      await tester.tap(importBtn);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('backup_restore_confirm_dialog')),
        findsNothing,
      );
      expect(
        find.textContaining('Format JSON tidak valid'),
        findsOneWidget,
      );
      expect((await db.select(db.accounts).get()).length, 10);

      // Simulate oversized binary file read error
      fakeHandler.pickError = const BackupFileReadException(
        BackupFileReadErrorCode.fileTooLarge,
        'too large',
      );
      await tester.tap(importBtn);
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Ukuran file backup terlalu besar'),
        findsOneWidget,
      );
      expect((await db.select(db.accounts).get()).length, 10);

      await db.close();
    },
  );

  group('360x800 Zero Overflow & Zero AppBar Ellipsis Audit (ID/EN, Light/Dark)',
      () {
    final matrix = [
      (const Locale('id'), ThemeMode.light, 'Cadangkan Data'),
      (const Locale('id'), ThemeMode.dark, 'Cadangkan Data'),
      (const Locale('en'), ThemeMode.light, 'Backup & Restore'),
      (const Locale('en'), ThemeMode.dark, 'Backup & Restore'),
    ];

    for (final (locale, themeMode, expectedTitle) in matrix) {
      testWidgets(
        'BackupRestoreScreen + confirmation dialog & CycleSettingsScreen fit 360x800 (${locale.languageCode}, ${themeMode.name})',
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
          final validJson = await BackupService(db: db, clock: () => fixedNow)
              .exportToJson(exportedAtMs: fixedNow);
          final fakeHandler = _FakeBackupFileHandler(
            nextPickedFile: BackupPickedFile(
              fileName: 'cerah_backup_20261123_100000.json',
              content: validJson,
            ),
          );

          await tester.pumpWidget(
            buildTestApp(
              db: db,
              repo: repo,
              fileHandler: fakeHandler,
              locale: locale,
              themeMode: themeMode,
              home: const CycleSettingsScreen(),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Navigate to BackupRestoreScreen
          final entryFinder =
              find.byKey(const Key('btn_backup_restore_settings'));
          await tester.ensureVisible(entryFinder);
          await tester.tap(entryFinder);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          assertAppBarTitleNoEllipsis(tester, expectedTitle);

          // Open confirmation dialog and ensure zero overflow
          final importBtn = find.byKey(const Key('btn_import_backup'));
          await tester.ensureVisible(importBtn);
          await tester.tap(importBtn);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const Key('backup_restore_confirm_dialog')),
            findsOneWidget,
          );

          await tester.tap(find.byKey(const Key('btn_cancel_restore_backup')));
          await tester.pumpAndSettle();
          await db.close();
        },
      );
    }
  });
}
