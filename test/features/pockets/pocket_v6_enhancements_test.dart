import 'package:cerah/core/database/app_database.dart';
import 'package:cerah/core/engine/recalculation_engine.dart';
import 'package:cerah/core/localization/app_strings.dart';
import 'package:cerah/core/models/pocket_item_model.dart';
import 'package:cerah/core/models/pocket_model.dart';
import 'package:cerah/core/models/receivable_participant_model.dart';
import 'package:cerah/core/models/transaction_model.dart';
import 'package:cerah/core/preferences/app_preferences_provider.dart';
import 'package:cerah/core/providers/finance_providers.dart';
import 'package:cerah/core/repositories/finance_repository.dart';
import 'package:cerah/core/services/device_location_service.dart';
import 'package:cerah/core/theme/app_theme.dart';
import 'package:cerah/features/accounts/presentation/widgets/reconcile_account_sheet.dart';
import 'package:cerah/features/analytics/domain/csv_export_service.dart';
import 'package:cerah/features/backup/domain/backup_service.dart';
import 'package:cerah/features/home/presentation/home_screen.dart';
import 'package:cerah/features/pockets/domain/split_bill_calculator.dart';
import 'package:cerah/features/pockets/presentation/widgets/pocket_detail_sheet.dart';
import 'package:cerah/features/pockets/presentation/widgets/pocket_form_bottom_sheet.dart';
import 'package:cerah/features/transactions/domain/transaction_history_filter.dart';
import 'package:cerah/features/transactions/presentation/widgets/quick_add_transaction_sheet.dart';
import 'package:cerah/features/transactions/presentation/widgets/transaction_detail_sheet.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final fixedNow = DateTime(2026, 11, 1, 10, 0).millisecondsSinceEpoch;

  Future<Widget> buildApp({
    required AppDatabase db,
    required FinanceRepository repo,
    required Widget home,
    Locale locale = const Locale('id'),
    ThemeMode themeMode = ThemeMode.light,
    int? nowMs,
    DeviceLocationService? locationService,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final notifier = AppPreferencesNotifier(
      initialState: AppPreferencesState(themeMode: themeMode, locale: locale),
      prefs: prefs,
    );
    final effectiveNow = nowMs ?? fixedNow;

    return ProviderScope(
      key: UniqueKey(),
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        recalculationEngineProvider.overrideWithValue(
          const RecalculationEngine(),
        ),
        financeRepositoryProvider.overrideWithValue(repo),
        appPreferencesProvider.overrideWith((_) => notifier),
        currentTimeProvider.overrideWithValue(effectiveNow),
        transactionClockProvider.overrideWithValue(() => effectiveNow),
        if (locationService != null)
          deviceLocationServiceProvider.overrideWithValue(locationService),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: themeMode,
        locale: locale,
        localizationsDelegates: AppStrings.localizationsDelegates,
        supportedLocales: AppStrings.supportedLocales,
        home: home,
      ),
    );
  }

  group('Point 3 — Pocket Items & Lifespan Auto-Billing Engine (100% int)', () {
    late AppDatabase db;
    late FinanceRepository repo;

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      repo = FinanceRepository(db: db, engine: const RecalculationEngine());
      await repo.initialize(currentTimestamp: fixedNow);
    });

    tearDown(() async {
      await db.close();
    });

    test('Sabun 2 minggu & Shampoo 1 bulan otomatis menambah targetAmount saat habis, idempotent, & reset saat restock', () async {
      await repo.reconcileAccountBalance(
        accountId: 'account_bank_jago',
        actualBalance: 500000,
        recordAdjustmentTransaction: false,
      );

      await repo.createPocket(
        const PocketModel(
          id: 'p_monthly_utils',
          name: 'Monthly Utils',
          icon: 'shopping_bag',
          behaviorType: PocketModel.behaviorFixedCommitment,
          targetAmount: 100000,
          allocatedAmount: 80000,
          isActive: true,
        ),
      );

      final sabunDue = PocketItemModel.computeNextDueAt(
        fromTimestampMs: fixedNow,
        lifespanValue: 2,
        lifespanUnit: PocketModel.periodUnitWeek,
      );
      final shampooDue = PocketItemModel.computeNextDueAt(
        fromTimestampMs: fixedNow,
        lifespanValue: 1,
        lifespanUnit: PocketModel.periodUnitMonth,
      );

      await repo.createPocketItem(
        PocketItemModel(
          id: 'item_sabun',
          pocketId: 'p_monthly_utils',
          name: 'Sabun',
          amount: 15000,
          lifespanValue: 2,
          lifespanUnit: PocketModel.periodUnitWeek,
          lastRestockedAt: fixedNow,
          nextDueAt: sabunDue,
          createdAt: fixedNow,
        ),
      );
      await repo.createPocketItem(
        PocketItemModel(
          id: 'item_shampoo',
          pocketId: 'p_monthly_utils',
          name: 'Shampoo',
          amount: 35000,
          lifespanValue: 1,
          lifespanUnit: PocketModel.periodUnitMonth,
          lastRestockedAt: fixedNow,
          nextDueAt: shampooDue,
          createdAt: fixedNow,
        ),
      );

      // Hari ke-10: belum ada yang habis -> 0 tagihan baru
      final day10 = fixedNow + (10 * PocketItemModel.msPerDay);
      expect(await repo.processDuePocketItems(nowTimestamp: day10), equals(0));
      var pocket = (await repo.getPockets())
          .firstWhere((p) => p.id == 'p_monthly_utils');
      expect(pocket.targetAmount, equals(100000));
      expect(pocket.allocatedAmount, equals(80000));

      // Hari ke-15: Sabun (14 hari) habis -> targetAmount +15.000 = 115.000 & allocatedAmount +15.000 = 95.000
      final day15 = fixedNow + (15 * PocketItemModel.msPerDay);
      expect(await repo.processDuePocketItems(nowTimestamp: day15), equals(1));
      pocket = (await repo.getPockets())
          .firstWhere((p) => p.id == 'p_monthly_utils');
      expect(pocket.targetAmount, equals(115000));
      expect(pocket.allocatedAmount, equals(95000));

      // Idempotent: dipanggil lagi di hari ke-16 tidak menggandakan tagihan Sabun
      final day16 = fixedNow + (16 * PocketItemModel.msPerDay);
      expect(await repo.processDuePocketItems(nowTimestamp: day16), equals(0));
      pocket = (await repo.getPockets())
          .firstWhere((p) => p.id == 'p_monthly_utils');
      expect(pocket.targetAmount, equals(115000));
      expect(pocket.allocatedAmount, equals(95000));

      // Hari ke-32: Shampoo (1 bulan) ikut habis -> targetAmount +35.000 = 150.000 & allocatedAmount +35.000 = 130.000
      final day32 = fixedNow + (32 * PocketItemModel.msPerDay);
      expect(await repo.processDuePocketItems(nowTimestamp: day32), equals(1));
      pocket = (await repo.getPockets())
          .firstWhere((p) => p.id == 'p_monthly_utils');
      expect(pocket.targetAmount, equals(150000));
      expect(pocket.allocatedAmount, equals(130000));

      // Restock Sabun + Catat Pengeluaran dari Bank Jago (anti-double-deduction)
      final txId = await repo.restockPocketItem(
        itemId: 'item_sabun',
        nowTimestamp: day32,
        recordExpense: true,
        accountId: 'account_bank_jago',
      );
      expect(txId, isNotNull);

      pocket = (await repo.getPockets())
          .firstWhere((p) => p.id == 'p_monthly_utils');
      expect(pocket.targetAmount, equals(135000)); // 150.000 - 15.000
      expect(pocket.allocatedAmount, equals(115000)); // 130.000 - 15.000 (dikurangi tepat 1x)

      final jago = (await repo.getAccounts())
          .firstWhere((a) => a.id == 'account_bank_jago');
      expect(jago.balance, equals(485000));

      final items = await repo.getPocketItems('p_monthly_utils');
      final sabunAfter = items.firstWhere((i) => i.id == 'item_sabun');
      expect(sabunAfter.isDueBilled, isFalse);
      expect(sabunAfter.lastRestockedAt, equals(day32));
      expect(sabunAfter.nextDueAt, equals(day32 + (14 * PocketItemModel.msPerDay)));

      // BackupService v6 round-trip menyertakan pocket_items
      final backupService = BackupService(db: db, clock: () => day32);
      final jsonStr = await backupService.exportToJson();
      final validation = backupService.validateBackupJson(jsonStr);
      expect(validation.isValid, isTrue);
      expect(validation.preview!.pocketItemCount, equals(2));

      // Hapus pocket cascade menghapus pocket_items tanpa melanggar FK
      await repo.deletePocket('p_monthly_utils');
      expect(await repo.getPocketItems('p_monthly_utils'), isEmpty);

      // Restore v6 memulihkan kembali pocket_items
      await backupService.restoreFromJson(jsonStr);
      expect((await repo.getPocketItems('p_monthly_utils')).length, equals(2));
    });

    test('Tambah barang Butuh Dibeli langsung mengunci kas, & catat record dengan restockPocketItemIds mereset item otomatis', () async {
      const engine = RecalculationEngine();
      await repo.reconcileAccountBalance(
        accountId: 'account_bank_jago',
        actualBalance: 500000,
        recordAdjustmentTransaction: false,
      );
      await repo.createPocket(
        const PocketModel(
          id: 'p_utils_quick',
          name: 'Monthly Utils',
          icon: 'shopping_bag',
          behaviorType: PocketModel.behaviorFixedCommitment,
          targetAmount: 0,
          allocatedAmount: 0,
          isActive: true,
        ),
      );

      // Tambah Sabun Rp 15.000 dengan opsi Butuh Dibeli -> target & allocated langsung jadi 15.000, SafeToSpend = 485.000
      await repo.createPocketItem(
        PocketItemModel(
          id: 'item_sabun_q',
          pocketId: 'p_utils_quick',
          name: 'Sabun',
          amount: 15000,
          lifespanValue: 2,
          lifespanUnit: PocketModel.periodUnitWeek,
          lastRestockedAt: fixedNow,
          nextDueAt: fixedNow,
          createdAt: fixedNow,
        ),
        billImmediatelyIfDue: true,
        nowTimestamp: fixedNow,
      );

      var pockets = await repo.getPockets();
      var utils = pockets.firstWhere((p) => p.id == 'p_utils_quick');
      expect(utils.targetAmount, equals(15000));
      expect(utils.allocatedAmount, equals(15000));
      expect(
        engine.calculateMainSafeToSpend(
          accounts: await repo.getAccounts(),
          pockets: pockets,
        ),
        equals(485000),
      );

      // Catat record dari notif (mis. Indomaret Rp 15.000) sambil pilih item Sabun -> otomatis tandai Sudah Dibeli
      final purchaseTime = fixedNow + PocketItemModel.msPerDay;
      await repo.recordTransaction(
        TransactionModel(
          id: 'tx_notif_sabun',
          type: 'EXPENSE',
          amount: 15000,
          accountId: 'account_bank_jago',
          pocketId: 'p_utils_quick',
          categoryId: 'cat_belanja',
          merchantOrNote: 'Indomaret',
          timestamp: purchaseTime,
        ),
        restockPocketItemIds: const ['item_sabun_q'],
      );

      pockets = await repo.getPockets();
      utils = pockets.firstWhere((p) => p.id == 'p_utils_quick');
      expect(utils.targetAmount, equals(0));
      expect(utils.allocatedAmount, equals(0));
      expect(
        engine.calculateMainSafeToSpend(
          accounts: await repo.getAccounts(),
          pockets: pockets,
        ),
        equals(485000), // Tetap 485.000 tanpa double-deduction!
      );

      final updatedSabun = (await repo.getPocketItems('p_utils_quick')).first;
      expect(updatedSabun.isDueBilled, isFalse);
      expect(updatedSabun.lastRestockedAt, equals(purchaseTime));
      expect(
        updatedSabun.nextDueAt,
        equals(purchaseTime + (14 * PocketItemModel.msPerDay)),
      );
    });
  });

  group('Point 5 — PayLater Reconcile Sync, Auto-Create Pocket & Symmetric Rollback', () {
    late AppDatabase db;
    late FinanceRepository repo;

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      repo = FinanceRepository(db: db, engine: const RecalculationEngine());
      await repo.initialize(currentTimestamp: fixedNow);
    });

    tearDown(() async {
      await db.close();
    });

    test('Reconcile PayLater dengan syncPayLaterPocket otomatis membuat Cadangan PayLater, memotong Main Safe-to-Spend, & rollback simetris', () async {
      const engine = RecalculationEngine();
      await repo.reconcileAccountBalance(
        accountId: 'account_bank_jago',
        actualBalance: 500000,
        recordAdjustmentTransaction: false,
      );

      // Awalnya 0 pocket
      expect(await repo.getPockets(), isEmpty);

      // Reconcile Shopee PayLater: 0 -> 57.000 dengan sync pocket + catat transaksi "Seblak & Olive"
      final recRes = await repo.reconcileAccountBalance(
        accountId: 'account_shopee_paylater',
        actualBalance: 57000,
        recordAdjustmentTransaction: true,
        syncPayLaterPocket: true,
        timestamp: fixedNow,
        merchant: 'Seblak & Olive',
        note: 'Penyesuaian tagihan minggu ini',
      );
      expect(recRes.syncedPayLaterPocketId, equals('pocket_cadangan_paylater'));
      expect(recRes.transactionId, isNotNull);

      var pockets = await repo.getPockets();
      expect(pockets.length, equals(1));
      expect(pockets.first.id, equals('pocket_cadangan_paylater'));
      expect(pockets.first.allocatedAmount, equals(57000));

      var accounts = await repo.getAccounts();
      expect(
        engine.calculateMainSafeToSpend(accounts: accounts, pockets: pockets),
        equals(443000),
      );

      // Tambah transaksi belanja PayLater biasa -> otomatis tertaut ke pocket_cadangan_paylater
      await repo.recordTransaction(
        TransactionModel(
          id: 'tx_pl_olive',
          type: 'EXPENSE',
          amount: 32000,
          accountId: 'account_shopee_paylater',
          categoryId: 'cat_makan',
          merchantOrNote: 'Olive Fried Chicken',
          timestamp: fixedNow + 60000,
        ),
      );

      pockets = await repo.getPockets();
      expect(pockets.first.allocatedAmount, equals(89000));
      accounts = await repo.getAccounts();
      expect(
        engine.calculateMainSafeToSpend(accounts: accounts, pockets: pockets),
        equals(411000),
      );

      final oliveTx = (await repo.getTransactions())
          .firstWhere((t) => t.id == 'tx_pl_olive');
      expect(oliveTx.pocketId, equals('pocket_cadangan_paylater'));

      // Hapus transaksi reconcile PayLater -> rollback simetris pada akun DAN pocket PayLater!
      await repo.deleteTransaction(recRes.transactionId!);
      pockets = await repo.getPockets();
      accounts = await repo.getAccounts();
      final spay = accounts.firstWhere((a) => a.id == 'account_shopee_paylater');
      expect(spay.balance, equals(32000));
      expect(pockets.first.allocatedAmount, equals(32000));
      expect(
        engine.calculateMainSafeToSpend(accounts: accounts, pockets: pockets),
        equals(468000),
      );
    });
  });

  group('Point 2, 4, 5, 6 — Widget & Integration Flows + 360x800 Regression', () {
    testWidgets(
      'Tap Pocket membuka Detail Sheet (bukan Edit), PayLater menampilkan history belanja (Seblak, Olive), & Edit hanya via tombol Edit',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final db = AppDatabase.forTesting(NativeDatabase.memory());
        final repo = FinanceRepository(
          db: db,
          engine: const RecalculationEngine(),
        );
        await repo.initialize(currentTimestamp: fixedNow);
        await repo.reconcileAccountBalance(
          accountId: 'account_bank_jago',
          actualBalance: 500000,
          recordAdjustmentTransaction: false,
        );
        await repo.recordTransaction(
          TransactionModel(
            id: 'tx_seblak',
            type: 'EXPENSE',
            amount: 25000,
            accountId: 'account_shopee_paylater',
            categoryId: 'cat_makan',
            merchantOrNote: 'Seblak Teh Betty',
            timestamp: fixedNow,
          ),
        );
        await repo.recordTransaction(
          TransactionModel(
            id: 'tx_olive',
            type: 'EXPENSE',
            amount: 32000,
            accountId: 'account_shopee_paylater',
            categoryId: 'cat_makan',
            merchantOrNote: 'Olive Fried Chicken',
            timestamp: fixedNow + 60000,
          ),
        );

        await tester.pumpWidget(
          await buildApp(db: db, repo: repo, home: const HomeScreen()),
        );
        await tester.pumpAndSettle();

        // Tap kartu pocket PayLater -> membuka PocketDetailSheet, BUKAN PocketFormBottomSheet
        await tester.tap(
          find.byKey(const Key('pocket_card_pocket_cadangan_paylater')),
        );
        await tester.pumpAndSettle();

        expect(find.byType(PocketDetailSheet), findsOneWidget);
        expect(find.byType(PocketFormBottomSheet), findsNothing);
        // PayLater: tidak menampilkan rincian barang maupun chip Sesuaikan PayLater / Edit duplikat
        expect(find.byKey(const Key('btn_add_pocket_item')), findsNothing);
        expect(
          find.byKey(const Key('btn_reconcile_paylater_from_pocket')),
          findsNothing,
        );
        expect(find.byKey(const Key('btn_edit_pocket_chip')), findsNothing);
        // Tombol Selesai/Tutup berada di sebelah kanan tombol Edit pada header atas
        final editRect = tester.getRect(
          find.byKey(const Key('btn_open_edit_pocket')),
        );
        final closePocketRect = tester.getRect(
          find.byKey(const Key('btn_close_pocket_from_detail')),
        );
        expect(closePocketRect.left, greaterThan(editRect.right));
        expect(
          (closePocketRect.center.dy - editRect.center.dy).abs(),
          lessThan(4),
        );
        expect(
          find.descendant(
            of: find.byType(PocketDetailSheet),
            matching: find.text('Seblak Teh Betty'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(PocketDetailSheet),
            matching: find.text('Olive Fried Chicken'),
          ),
          findsOneWidget,
        );

        // Klik tombol Edit -> barulah membuka PocketFormBottomSheet
        await tester.tap(find.byKey(const Key('btn_open_edit_pocket')));
        await tester.pumpAndSettle();

        expect(find.byType(PocketFormBottomSheet), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await db.close();
      },
    );

    testWidgets(
      'QuickAdd: Split Bill selalu tersedia & otomatis buat pocket, plus Merchant + Note + Location (GPS Auto-Fill) + Search & CSV',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final db = AppDatabase.forTesting(NativeDatabase.memory());
        final repo = FinanceRepository(
          db: db,
          engine: const RecalculationEngine(),
        );
        await repo.initialize(currentTimestamp: fixedNow);
        await repo.reconcileAccountBalance(
          accountId: 'account_bank_jago',
          actualBalance: 1000000,
          recordAdjustmentTransaction: false,
        );

        final mockGps = DeviceLocationService(
          debugIsAndroidOverride: true,
          customHasPermissionChecker: () async => false,
          customFetcher: ({required bool requestPermission}) async {
            return const DeviceLocationResult(
              status: DeviceLocationStatus.success,
              locationName: 'Purworejo',
            );
          },
        );

        await tester.pumpWidget(
          await buildApp(
            db: db,
            repo: repo,
            locationService: mockGps,
            home: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: FilledButton(
                    key: const Key('open_quick_add'),
                    onPressed: () => showQuickAddTransactionSheet(context),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Catat beli bensin di Purworejo dengan Merchant, Note terpisah, & GPS Auto-Fill
        await tester.tap(find.byKey(const Key('open_quick_add')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('quick_add_amount_field')),
          '50000',
        );
        await tester.enterText(
          find.byKey(const Key('quick_add_note_field')),
          'SPBU Pertamina',
        );
        await tester.enterText(
          find.byKey(const Key('quick_add_description_field')),
          'Pertalite 4L full tank KM 12450',
        );
        await tester.tap(find.byKey(const Key('btn_detect_gps_location')));
        await tester.pumpAndSettle();

        final locField = tester.widget<TextField>(
          find.byKey(const Key('quick_add_location_field')),
        );
        expect(locField.controller?.text, equals('Purworejo'));

        await tester.ensureVisible(
          find.byKey(const Key('btn_submit_transaction')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('btn_submit_transaction')));
        await tester.pumpAndSettle();

        final savedTxs = await repo.getTransactions();
        expect(savedTxs.length, equals(1));
        expect(savedTxs.first.merchantOrNote, equals('SPBU Pertamina'));
        expect(savedTxs.first.note, equals('Pertalite 4L full tank KM 12450'));
        expect(savedTxs.first.location, equals('Purworejo'));

        // Verifikasi filter pencarian lokasi & note serta CSV Export
        final matchedByLoc = TransactionHistoryHelper.filterTransactions(
          transactions: savedTxs,
          filter: const TransactionHistoryFilter(searchQuery: 'purworejo'),
          accounts: await repo.getAccounts(),
          categories: await repo.getCategories(),
          pockets: await repo.getPockets(),
          nowTimestampMs: fixedNow,
        );
        expect(matchedByLoc.length, equals(1));

        final csv = const CsvExportService().generateCsv(
          transactions: savedTxs,
          accounts: await repo.getAccounts(),
          pockets: await repo.getPockets(),
          categories: await repo.getCategories(),
          period: CsvExportPeriod.all,
          nowTimestamp: fixedNow,
        );
        expect(csv, contains('SPBU Pertamina,Pertalite 4L full tank KM 12450,Purworejo'));

        // 2. Buka QuickAdd lagi -> chip lokasi terakhir "Purworejo" muncul + pilih Split Bill inline
        await tester.tap(find.byKey(const Key('open_quick_add')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('chip_recent_location_0')), findsOneWidget);
        await tester.enterText(
          find.byKey(const Key('quick_add_amount_field')),
          '150000',
        );
        await tester.enterText(
          find.byKey(const Key('quick_add_note_field')),
          'Makan Bareng Wonosobo',
        );
        await tester.enterText(
          find.byKey(const Key('quick_add_location_field')),
          'Wonosobo',
        );

        await tester.ensureVisible(
          find.byKey(const Key('chip_toggle_split_bill')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('chip_toggle_split_bill')));
        await tester.pumpAndSettle();

        // Setting pocket berubah mengikuti Split Bill & tidak ada dummy "Teman 1"
        expect(find.byKey(const Key('inline_split_bill_panel')), findsOneWidget);
        expect(find.byKey(const Key('chip_pocket_main')), findsNothing);
        expect(find.text('Teman 1'), findsNothing);
        expect(
          find.byKey(const Key('inline_split_no_friends_hint')),
          findsOneWidget,
        );

        // Masukkan diskon 20% dari Rp 150.000 -> -Rp 30.000 -> Total Bayar Rp 120.000
        await tester.ensureVisible(
          find.byKey(const Key('input_inline_split_discount')),
        );
        await tester.enterText(
          find.byKey(const Key('input_inline_split_discount')),
          '20',
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('inline_split_discount_preview')),
          findsOneWidget,
        );
        expect(
          find.text('Diskon 20% (-Rp 30.000) → Total Bayar: Rp 120.000'),
          findsOneWidget,
        );

        await tester.ensureVisible(
          find.byKey(const Key('input_inline_split_add_friend')),
        );
        await tester.enterText(
          find.byKey(const Key('input_inline_split_add_friend')),
          'Budi',
        );
        await tester.tap(find.byKey(const Key('btn_inline_split_add_friend')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('input_inline_split_add_friend')),
          'Raka',
        );
        await tester.tap(find.byKey(const Key('btn_inline_split_add_friend')));
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('btn_submit_transaction')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('btn_submit_transaction')));
        await tester.pumpAndSettle();

        // Pocket Split Bill otomatis terbuat dengan 3 peserta (120.000 / 3 = 40.000 each -> Piutang 80.000)
        final pocketsAfterSplit = await repo.getPockets();
        final splitPocket = pocketsAfterSplit.firstWhere(
          (p) => p.behaviorType == PocketModel.behaviorDebtReceivable,
        );
        expect(splitPocket.name, equals('Makan Bareng Wonosobo'));
        expect(splitPocket.allocatedAmount, equals(80000));

        final participants =
            await repo.getReceivableParticipants(splitPocket.id);
        expect(participants.length, equals(3));
        final budi = participants.firstWhere((p) => p.name == 'Budi');
        final raka = participants.firstWhere((p) => p.name == 'Raka');
        expect(budi.shareAmount, equals(40000));
        expect(raka.shareAmount, equals(40000));

        // 2B. Pemasukan (INCOME) pelunasan Split Bill -> pilih anggota Budi dari QuickAdd
        await tester.pumpWidget(
          await buildApp(
            db: db,
            repo: repo,
            home: const Scaffold(
              body: QuickAddTransactionSheet(
                initialAmount: 40000,
                initialType: 'INCOME',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final incomePocketChip =
            find.byKey(Key('chip_income_pocket_${splitPocket.id}'));
        await tester.ensureVisible(incomePocketChip);
        await tester.tap(incomePocketChip);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('quick_add_receivable_participants_section')),
          findsOneWidget,
        );
        final budiChip = find.byKey(Key('chip_quick_add_participant_${budi.id}'));
        await tester.ensureVisible(budiChip);
        await tester.tap(budiChip);
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('btn_submit_transaction')),
        );
        await tester.tap(find.byKey(const Key('btn_submit_transaction')));
        await tester.pumpAndSettle();

        final participantsAfterSettle =
            await repo.getReceivableParticipants(splitPocket.id);
        final budiAfter =
            participantsAfterSettle.firstWhere((p) => p.id == budi.id);
        final rakaAfter =
            participantsAfterSettle.firstWhere((p) => p.id == raka.id);
        expect(budiAfter.isSettled, isTrue);
        expect(rakaAfter.isSettled, isFalse);

        final splitPocketAfter = (await repo.getPockets())
            .firstWhere((p) => p.id == splitPocket.id);
        expect(splitPocketAfter.allocatedAmount, equals(40000));

        // Unit check kalkulasi diskon custom split (100% int murni)
        const calc = SplitBillCalculator();
        final customDiscRes = calc.calculateCustomSplitWithDiscount(
          participants: const [
            SplitParticipantInput(id: 'a', name: 'Aku', isMe: true),
            SplitParticipantInput(id: 'b', name: 'Budi'),
            SplitParticipantInput(id: 'c', name: 'Raka'),
          ],
          rawSharesByParticipantId: const {
            'a': 60000,
            'b': 50000,
            'c': 40000,
          },
          discountAmount: calc.calculateDiscountAmount(
            baseAmount: 150000,
            rawValue: 20,
            isPercentage: true,
          ),
        );
        expect(customDiscRes.grandTotal, equals(120000));
        expect(customDiscRes.myShareAmount, equals(48000));
        expect(customDiscRes.totalReceivableAmount, equals(72000));

        // 3. Verifikasi TransactionDetailSheet menampilkan Note & Location terpisah
        await tester.pumpWidget(
          await buildApp(
            db: db,
            repo: repo,
            home: Scaffold(
              body: TransactionDetailSheet(transaction: savedTxs.first),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Pertalite 4L full tank KM 12450'), findsOneWidget);
        expect(find.text('Purworejo'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await db.close();
      },
    );

    testWidgets(
      'Regression 360x800 ID/EN Light/Dark: PocketDetailSheet & ReconcileAccountSheet PayLater 0 overflow',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final db = AppDatabase.forTesting(NativeDatabase.memory());
        final repo = FinanceRepository(
          db: db,
          engine: const RecalculationEngine(),
        );
        await repo.initialize(currentTimestamp: fixedNow);
        const utilsPocket = PocketModel(
          id: 'p_utils_reg',
          name: 'Monthly Utils',
          icon: 'shopping_bag',
          behaviorType: PocketModel.behaviorFixedCommitment,
          targetAmount: 150000,
          allocatedAmount: 75000,
          isActive: true,
        );
        await repo.createPocket(utilsPocket);
        await repo.createPocketItem(
          PocketItemModel(
            id: 'pi_1',
            pocketId: utilsPocket.id,
            name: 'Sabun Cair',
            amount: 20000,
            lifespanValue: 2,
            lifespanUnit: PocketModel.periodUnitWeek,
            lastRestockedAt: fixedNow,
            nextDueAt: fixedNow,
            isDueBilled: true,
            createdAt: fixedNow,
          ),
        );
        final payLaterAcc = (await repo.getAccounts())
            .firstWhere((a) => a.id == 'account_shopee_paylater');

        for (final locale in [const Locale('id'), const Locale('en')]) {
          for (final mode in [ThemeMode.light, ThemeMode.dark]) {
            await tester.pumpWidget(
              await buildApp(
                db: db,
                repo: repo,
                locale: locale,
                themeMode: mode,
                home: const Scaffold(
                  body: PocketDetailSheet(pocket: utilsPocket),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            // Verifikasi urutan ikon barang: Edit -> Sudah Dibeli (tengah) -> Hapus,
            // dan label status berada di baris bawah sejajar dengan tombol aksi & di bawah nama barang.
            final nameRect = tester.getRect(find.text('Sabun Cair'));
            final statusRect = tester.getRect(
              find.byKey(const Key('pocket_item_status_pi_1')),
            );
            final editItemRect = tester.getRect(
              find.byKey(const Key('btn_edit_item_pi_1')),
            );
            final restockItemRect = tester.getRect(
              find.byKey(const Key('btn_restock_item_pi_1')),
            );
            final deleteItemRect = tester.getRect(
              find.byKey(const Key('btn_delete_item_pi_1')),
            );
            expect(statusRect.top, greaterThan(nameRect.bottom - 2));
            expect((statusRect.center.dy - restockItemRect.center.dy).abs(), lessThan(18));
            expect(restockItemRect.left, greaterThan(editItemRect.left));
            expect(deleteItemRect.left, greaterThan(restockItemRect.left));

            // Verifikasi QuickAdd menampilkan opsi barang saat pocket Monthly Utils dipilih
            await tester.pumpWidget(
              await buildApp(
                db: db,
                repo: repo,
                locale: locale,
                themeMode: mode,
                home: Scaffold(
                  body: QuickAddTransactionSheet(
                    initialAmount: 20000,
                    initialMerchantOrNote: 'Indomaret',
                    initialType: 'EXPENSE',
                    initialPocketId: utilsPocket.id,
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(
              find.byKey(const Key('quick_add_pocket_items_section')),
              findsOneWidget,
            );
            expect(
              find.byKey(const Key('chip_quick_add_pocket_item_pi_1')),
              findsOneWidget,
            );
            expect(tester.takeException(), isNull);

            await tester.pumpWidget(
              await buildApp(
                db: db,
                repo: repo,
                locale: locale,
                themeMode: mode,
                home: Scaffold(
                  body: ReconcileAccountSheet(account: payLaterAcc),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }
        }

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await db.close();
      },
    );

    testWidgets(
      'QuickAdd menolak opsi barang & PayLater saat nominal record kurang dari harga/tagihan',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final db = AppDatabase.forTesting(NativeDatabase.memory());
        final repo = FinanceRepository(
          db: db,
          engine: const RecalculationEngine(),
        );
        await repo.initialize(currentTimestamp: fixedNow);
        await repo.reconcileAccountBalance(
          accountId: 'account_bank_jago',
          actualBalance: 500000,
          recordAdjustmentTransaction: false,
        );
        await repo.reconcileAccountBalance(
          accountId: 'account_shopee_paylater',
          actualBalance: 120000,
          recordAdjustmentTransaction: false,
          syncPayLaterPocket: true,
        );
        const utilsPocket = PocketModel(
          id: 'p_utils_guard',
          name: 'Monthly Utils',
          icon: 'shopping_bag',
          behaviorType: PocketModel.behaviorFixedCommitment,
          targetAmount: 20000,
          allocatedAmount: 20000,
          isActive: true,
        );
        await repo.createPocket(utilsPocket);
        await repo.createPocketItem(
          PocketItemModel(
            id: 'pi_sabun_guard',
            pocketId: utilsPocket.id,
            name: 'Sabun Cair',
            amount: 20000,
            lifespanValue: 2,
            lifespanUnit: PocketModel.periodUnitWeek,
            lastRestockedAt: fixedNow,
            nextDueAt: fixedNow,
            isDueBilled: true,
            createdAt: fixedNow,
          ),
        );

        // 1. Nominal Rp 10.000 < harga Sabun Cair Rp 20.000 -> chip barang menolak dipilih
        await tester.pumpWidget(
          await buildApp(
            db: db,
            repo: repo,
            home: Scaffold(
              body: QuickAddTransactionSheet(
                initialAmount: 10000,
                initialType: 'EXPENSE',
                initialPocketId: utilsPocket.id,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final itemChipFinder =
            find.byKey(const Key('chip_quick_add_pocket_item_pi_sabun_guard'));
        await tester.ensureVisible(itemChipFinder);
        await tester.tap(itemChipFinder);
        await tester.pumpAndSettle();

        final itemChip = tester.widget<FilterChip>(itemChipFinder);
        expect(itemChip.selected, isFalse);
        expect(
          find.textContaining('kurang dari harga Sabun Cair (Rp 20.000)'),
          findsOneWidget,
        );

        // 2. Nominal Rp 50.000 < tagihan Shopee PayLater Rp 120.000 pada TRANSFER -> menolak
        await tester.pumpWidget(
          await buildApp(
            db: db,
            repo: repo,
            home: const Scaffold(
              body: QuickAddTransactionSheet(
                initialAmount: 50000,
                initialType: 'TRANSFER',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final payLaterDestFinder =
            find.byKey(const Key('chip_dest_account_account_shopee_paylater'));
        await tester.ensureVisible(payLaterDestFinder);
        await tester.tap(payLaterDestFinder);
        await tester.pumpAndSettle();
        expect(
          find.textContaining('kurang dari tagihan Shopee PayLater (Rp 120.000)'),
          findsOneWidget,
        );

        await tester.ensureVisible(find.byKey(const Key('btn_submit_transaction')));
        await tester.tap(find.byKey(const Key('btn_submit_transaction')));
        await tester.pumpAndSettle();

        // Transaksi tidak tersimpan karena nominal < tagihan PayLater
        expect(await repo.getTransactions(), isEmpty);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await db.close();
      },
    );

    test(
      'SplitBillCalculator: Total Akhir & auto-convert harga normal custom (Diskon Rata / Orang vs Proporsional, partial & full, 100% int)',
      () {
        const calc = SplitBillCalculator();

        // 150.000 normal -> Total Akhir 105.000 => diskon 45.000 (30%)
        expect(
          calc.calculateDiscountFromFinalTotal(
            baseAmount: 150000,
            finalTotalAfterDiscount: 105000,
          ),
          equals(45000),
        );
        expect(
          calc.calculateDiscountFromFinalTotal(
            baseAmount: 150000,
            finalTotalAfterDiscount: 160000,
          ),
          equals(0),
        );

        const fiveParticipants = [
          SplitParticipantInput(id: 'me', name: 'Aku', isMe: true),
          SplitParticipantInput(id: 'f1', name: 'Budi'),
          SplitParticipantInput(id: 'f2', name: 'Raka'),
          SplitParticipantInput(id: 'f3', name: 'Sinta'),
          SplitParticipantInput(id: 'f4', name: 'Dina'),
        ];

        // Partial draft: baru isi 1 orang (18.000) dari total 150.000 diskon 30% (45.000)
        // Mode Equal Per Person (5 orang -> diskon Rp 9.000/orang): 18.000 -> Rp 9.000 (BUKAN Rp 0!)
        final partialEqual = calc.calculateCustomSplitWithDiscount(
          participants: fiveParticipants,
          rawSharesByParticipantId: const {'f1': 18000},
          discountAmount: 45000,
          baseSubtotal: 150000,
          discountMode: SplitCustomDiscountMode.equalPerPerson,
        );
        final budiPartialEqual =
            partialEqual.shares.firstWhere((s) => s.participantId == 'f1');
        expect(budiPartialEqual.finalAmount, equals(9000));
        expect(budiPartialEqual.discountShare, equals(9000));

        // Mode Proportional (30%): 18.000 -> 18.000 - 5.400 = Rp 12.600
        final partialProp = calc.calculateCustomSplitWithDiscount(
          participants: fiveParticipants,
          rawSharesByParticipantId: const {'f1': 18000},
          discountAmount: 45000,
          baseSubtotal: 150000,
          discountMode: SplitCustomDiscountMode.proportional,
        );
        final budiPartialProp =
            partialProp.shares.firstWhere((s) => s.participantId == 'f1');
        expect(budiPartialProp.finalAmount, equals(12600));
        expect(budiPartialProp.discountShare, equals(5400));

        // Full entry (sum == 150.000, termasuk peserta kecil 5.000 < 9.000 -> non-negative spillover)
        final fullEqual = calc.calculateCustomSplitWithDiscount(
          participants: fiveParticipants,
          rawSharesByParticipantId: const {
            'me': 57000,
            'f1': 18000,
            'f2': 40000,
            'f3': 30000,
            'f4': 5000,
          },
          discountAmount: 45000,
          baseSubtotal: 150000,
          discountMode: SplitCustomDiscountMode.equalPerPerson,
        );
        expect(fullEqual.grandTotal, equals(105000));
        expect(
          fullEqual.shares.every((s) => s.finalAmount >= 0),
          isTrue,
        );
        expect(
          fullEqual.shares.firstWhere((s) => s.participantId == 'f4').finalAmount,
          equals(0),
        );

        final fullProp = calc.calculateCustomSplitWithDiscount(
          participants: fiveParticipants,
          rawSharesByParticipantId: const {
            'me': 57000,
            'f1': 18000,
            'f2': 40000,
            'f3': 30000,
            'f4': 5000,
          },
          discountAmount: 45000,
          baseSubtotal: 150000,
          discountMode: SplitCustomDiscountMode.proportional,
        );
        expect(fullProp.grandTotal, equals(105000));
        expect(
          fullProp.shares.firstWhere((s) => s.participantId == 'f1').finalAmount,
          equals(12600),
        );
      },
    );

    testWidgets(
      'QuickAdd Inline Split Bill: Diskon Total Akhir & auto-convert harga normal custom (Rata/Orang & Proporsional + Isi Sisa) 0 overflow 360x800',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final db = AppDatabase.forTesting(NativeDatabase.memory());
        final repo = FinanceRepository(
          db: db,
          engine: const RecalculationEngine(),
        );
        await repo.initialize(currentTimestamp: fixedNow);
        await repo.reconcileAccountBalance(
          accountId: 'account_bank_jago',
          actualBalance: 1000000,
          recordAdjustmentTransaction: false,
        );

        await tester.pumpWidget(
          await buildApp(
            db: db,
            repo: repo,
            home: const Scaffold(
              body: QuickAddTransactionSheet(
                initialAmount: 150000,
                initialMerchantOrNote: 'ShopeeFood Bareng',
                initialType: 'EXPENSE',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Aktifkan Split Bill
        final splitChip = find.byKey(const Key('chip_toggle_split_bill'));
        await tester.ensureVisible(splitChip);
        await tester.tap(splitChip);
        await tester.pumpAndSettle();

        // Pilih mode Total Akhir & masukkan 105.000 (diskon otomatis Rp 45.000)
        final finalTotalChip =
            find.byKey(const Key('chip_inline_discount_rupiah'));
        await tester.ensureVisible(finalTotalChip);
        await tester.tap(finalTotalChip);
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('input_inline_split_discount')),
          '105000',
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Diskon -Rp 45.000 → Total Bayar: Rp 105.000'),
          findsOneWidget,
        );

        // Tambah 4 teman (total 5 orang termasuk Aku)
        for (final friend in ['Budi', 'Raka', 'Sinta', 'Dina']) {
          final addField =
              find.byKey(const Key('input_inline_split_add_friend'));
          await tester.ensureVisible(addField);
          await tester.enterText(addField, friend);
          await tester.tap(find.byKey(const Key('btn_inline_split_add_friend')));
          await tester.pumpAndSettle();
        }

        // Beralih ke Nominal Custom
        final customChip = find.byKey(const Key('chip_inline_split_custom'));
        await tester.ensureVisible(customChip);
        await tester.tap(customChip);
        await tester.pumpAndSettle();

        // Masukkan harga normal Budi = 18.000 -> default Diskon Rata / Orang (5 org -> -9.000) => → Rp 9.000
        final shareFields = find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key as ValueKey<String>)
                  .value
                  .startsWith('input_inline_split_share_'),
        );
        expect(shareFields, findsNWidgets(5));
        await tester.ensureVisible(shareFields.at(1));
        await tester.enterText(shareFields.at(1), '18000');
        await tester.pumpAndSettle();

        expect(find.text('→ Rp 9.000'), findsOneWidget);

        // Pindah ke Diskon Proporsional (-30%) => 18.000 -> → Rp 12.600
        final propChip = find.byKey(const Key('chip_inline_discount_dist_prop'));
        await tester.ensureVisible(propChip);
        await tester.tap(propChip);
        await tester.pumpAndSettle();
        expect(find.text('→ Rp 12.600'), findsOneWidget);

        // Kembali ke Diskon Rata / Orang & isi sisa peserta + 1-tap Isi Sisa ke Aku
        final equalDistChip =
            find.byKey(const Key('chip_inline_discount_dist_equal'));
        await tester.ensureVisible(equalDistChip);
        await tester.tap(equalDistChip);
        await tester.pumpAndSettle();

        await tester.ensureVisible(shareFields.at(2));
        await tester.enterText(shareFields.at(2), '42000');
        await tester.ensureVisible(shareFields.at(3));
        await tester.enterText(shareFields.at(3), '30000');
        await tester.ensureVisible(shareFields.at(4));
        await tester.enterText(shareFields.at(4), '30000');
        await tester.pumpAndSettle();

        // Sisa normal = 150.000 - (18+42+30+30) = 30.000 -> tap Isi Sisa mengisi Aku = 30.000
        final fillRemBtn =
            find.byKey(const Key('btn_fill_remaining_my_share'));
        await tester.ensureVisible(fillRemBtn);
        await tester.tap(fillRemBtn);
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('btn_submit_transaction')),
        );
        await tester.tap(find.byKey(const Key('btn_submit_transaction')));
        await tester.pumpAndSettle();

        // Tersimpan dengan total bersih 105.000:
        // Aku (30k-9k=21k), Budi (18k-9k=9k), Raka (42k-9k=33k), Sinta (30k-9k=21k), Dina (30k-9k=21k)
        // Piutang = 9+33+21+21 = 84.000
        final splitPocket = (await repo.getPockets()).firstWhere(
          (p) => p.behaviorType == PocketModel.behaviorDebtReceivable,
        );
        expect(splitPocket.allocatedAmount, equals(84000));
        final participants =
            await repo.getReceivableParticipants(splitPocket.id);
        expect(
          participants.firstWhere((p) => p.name == 'Budi').shareAmount,
          equals(9000),
        );
        expect(
          participants.firstWhere((p) => p.isMe).shareAmount,
          equals(21000),
        );
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await db.close();
      },
    );

    testWidgets(
      'QuickAdd INCOME Split Bill: Grid 2 kolom seragam & otomatis nonaktif (onTap == null) saat nominal record < tagihan anggota',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final db = AppDatabase.forTesting(NativeDatabase.memory());
        final repo = FinanceRepository(
          db: db,
          engine: const RecalculationEngine(),
        );
        await repo.initialize(currentTimestamp: fixedNow);
        await repo.reconcileAccountBalance(
          accountId: 'account_bank_jago',
          actualBalance: 500000,
          recordAdjustmentTransaction: false,
        );

        final savedPocketId = await repo.saveSplitBillReceivable(
          title: 'Patungan Makan',
          icon: 'handshake',
          participants: [
            ReceivableParticipantModel(
              id: 'p_hakiki',
              pocketId: '',
              name: 'Hakiki',
              shareAmount: 25000,
              createdAt: fixedNow,
            ),
            ReceivableParticipantModel(
              id: 'p_rofisa',
              pocketId: '',
              name: 'Rofisa',
              shareAmount: 25000,
              createdAt: fixedNow + 1,
            ),
            ReceivableParticipantModel(
              id: 'p_caco',
              pocketId: '',
              name: 'Caco',
              shareAmount: 25000,
              createdAt: fixedNow + 2,
            ),
            ReceivableParticipantModel(
              id: 'p_eca',
              pocketId: '',
              name: 'Eca',
              shareAmount: 25000,
              createdAt: fixedNow + 3,
            ),
            ReceivableParticipantModel(
              id: 'p_vivi',
              pocketId: '',
              name: 'Vivi',
              shareAmount: 25000,
              createdAt: fixedNow + 4,
            ),
          ],
          recordExpenseNow: false,
          paymentAccountId: 'account_bank_jago',
          expenseCategoryId: 'cat_makan',
          totalBillAmount: 125000,
          timestamp: fixedNow,
        );

        // 1. Nominal record Rp 15.000 (< Rp 25.000) -> seluruh anggota otomatis nonaktif (onTap == null)
        await tester.pumpWidget(
          await buildApp(
            db: db,
            repo: repo,
            home: Scaffold(
              body: QuickAddTransactionSheet(
                initialAmount: 15000,
                initialType: 'INCOME',
                initialPocketId: savedPocketId,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('quick_add_receivable_participants_section')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('quick_add_participants_insufficient_notice')),
          findsOneWidget,
        );

        // Verifikasi grid 2 kolom rapi: (Hakiki | Rofisa), (Caco | Eca), (Vivi | kosong)
        final hakikiRect = tester.getRect(
          find.byKey(const Key('chip_quick_add_participant_p_hakiki')),
        );
        final rofisaRect = tester.getRect(
          find.byKey(const Key('chip_quick_add_participant_p_rofisa')),
        );
        final cacoRect = tester.getRect(
          find.byKey(const Key('chip_quick_add_participant_p_caco')),
        );
        final ecaRect = tester.getRect(
          find.byKey(const Key('chip_quick_add_participant_p_eca')),
        );
        final viviRect = tester.getRect(
          find.byKey(const Key('chip_quick_add_participant_p_vivi')),
        );
        expect((hakikiRect.top - rofisaRect.top).abs(), lessThan(1));
        expect((hakikiRect.width - rofisaRect.width).abs(), lessThan(1));
        expect((cacoRect.top - ecaRect.top).abs(), lessThan(1));
        expect((cacoRect.left - hakikiRect.left).abs(), lessThan(1));
        expect((ecaRect.left - rofisaRect.left).abs(), lessThan(1));
        expect((viviRect.left - hakikiRect.left).abs(), lessThan(1));
        expect(viviRect.top, greaterThan(cacoRect.bottom));

        // Semua tile benar-benar nonaktif (onTap == null) saat nominal 15.000 < 25.000
        for (final id in ['p_hakiki', 'p_rofisa', 'p_caco', 'p_eca', 'p_vivi']) {
          final tile = tester.widget<InkWell>(
            find.byKey(Key('chip_quick_add_participant_$id')),
          );
          expect(tile.onTap, isNull);
        }

        // 2. Ubah nominal ke Rp 30.000 -> semua aktif; setelah pilih Hakiki (25k), sisa 5k < 25k sehingga teman lain otomatis nonaktif!
        await tester.enterText(
          find.byKey(const Key('quick_add_amount_field')),
          '30000',
        );
        await tester.pumpAndSettle();

        final hakikiTile = tester.widget<InkWell>(
          find.byKey(const Key('chip_quick_add_participant_p_hakiki')),
        );
        expect(hakikiTile.onTap, isNotNull);

        final hakikiFinder =
            find.byKey(const Key('chip_quick_add_participant_p_hakiki'));
        await tester.ensureVisible(hakikiFinder);
        await tester.tap(hakikiFinder);
        await tester.pumpAndSettle();

        // Rofisa dkk otomatis nonaktif karena sisa nominal tinggal Rp 5.000 < Rp 25.000
        final rofisaAfterPick = tester.widget<InkWell>(
          find.byKey(const Key('chip_quick_add_participant_p_rofisa')),
        );
        expect(rofisaAfterPick.onTap, isNull);

        // 3. Jika nominal diturunkan ke Rp 10.000 setelah Hakiki terlanjur dipilih -> submit ditolak & Hakiki tetap belum lunas
        await tester.enterText(
          find.byKey(const Key('quick_add_amount_field')),
          '10000',
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('btn_submit_transaction')),
        );
        await tester.tap(find.byKey(const Key('btn_submit_transaction')));
        await tester.pumpAndSettle();

        final afterBlocked =
            await repo.getReceivableParticipants(savedPocketId);
        expect(
          afterBlocked.firstWhere((p) => p.id == 'p_hakiki').isSettled,
          isFalse,
        );
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await db.close();
      },
    );

    test(
      'DeviceLocationService.formatLocationLabel menghasilkan format spesifik Kabupaten/Kota, Kelurahan/Kecamatan tanpa duplikasi',
      () {
        expect(
          DeviceLocationService.formatLocationLabel(
            subAdminArea: 'Kabupaten Sleman',
            locality: 'Kecamatan Depok',
            subLocality: 'Condongcatur',
            adminArea: 'Daerah Istimewa Yogyakarta',
          ),
          equals('Sleman, Condongcatur'),
        );

        expect(
          DeviceLocationService.formatLocationLabel(
            subAdminArea: 'Kota Yogyakarta',
            locality: 'Kec. Gedong Tengen',
            subLocality: 'Kelurahan Sosromenduran',
            adminArea: 'Daerah Istimewa Yogyakarta',
          ),
          equals('Yogyakarta, Sosromenduran'),
        );

        expect(
          DeviceLocationService.formatLocationLabel(
            subAdminArea: 'Kabupaten Purworejo',
            locality: 'Kecamatan Kutoarjo',
            subLocality: null,
            adminArea: 'Jawa Tengah',
          ),
          equals('Purworejo, Kutoarjo'),
        );

        // Duplikat kota/kecamatan tidak diulang
        expect(
          DeviceLocationService.formatLocationLabel(
            subAdminArea: 'Kota Bandung',
            locality: 'Bandung',
            subLocality: null,
          ),
          equals('Bandung'),
        );

        // RT/RW atau angka murni pada subLocality dilewati, fallback ke locality
        expect(
          DeviceLocationService.formatLocationLabel(
            subAdminArea: 'Kab. Sleman',
            locality: 'Kecamatan Depok',
            subLocality: 'RW 05',
          ),
          equals('Sleman, Depok'),
        );

        expect(
          DeviceLocationService.formatLocationLabel(
            subAdminArea: null,
            locality: null,
            subLocality: null,
            adminArea: null,
          ),
          isNull,
        );
      },
    );
  });
}
