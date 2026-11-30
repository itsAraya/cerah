import 'package:cerah/core/database/app_database.dart';
import 'package:cerah/core/engine/recalculation_engine.dart';
import 'package:cerah/core/localization/app_strings.dart';
import 'package:cerah/core/models/pocket_model.dart';
import 'package:cerah/core/models/transaction_model.dart';
import 'package:cerah/core/preferences/app_preferences_provider.dart';
import 'package:cerah/core/providers/finance_providers.dart';
import 'package:cerah/core/repositories/finance_repository.dart';
import 'package:cerah/core/theme/app_theme.dart';
import 'package:cerah/features/home/presentation/home_screen.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final fixedNow = DateTime(2026, 11, 23, 11, 0).millisecondsSinceEpoch;

  Future<Widget> buildHomeApp({
    required AppDatabase db,
    required FinanceRepository repo,
    Locale locale = const Locale('id'),
    ThemeMode themeMode = ThemeMode.light,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final notifier = AppPreferencesNotifier(
      initialState: AppPreferencesState(themeMode: themeMode, locale: locale),
      prefs: prefs,
    );

    return ProviderScope(
      key: UniqueKey(),
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        recalculationEngineProvider.overrideWithValue(
          const RecalculationEngine(),
        ),
        financeRepositoryProvider.overrideWithValue(repo),
        appPreferencesProvider.overrideWith((_) => notifier),
        currentTimeProvider.overrideWithValue(fixedNow),
        transactionClockProvider.overrideWithValue(() => fixedNow),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: themeMode,
        locale: locale,
        localizationsDelegates: AppStrings.localizationsDelegates,
        supportedLocales: AppStrings.supportedLocales,
        home: const HomeScreen(),
      ),
    );
  }

  group('Archived Pockets & Restore (Tiket 5.4)', () {
    testWidgets(
      'Arsip pocket -> tampil di Arsip (N) -> aktifkan kembali (dialog peringatan defisit) -> tampil lagi di Home + hapus permanen FK-safe + empty state bersih',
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

        // Saldo Bank Jago = 100.000
        await repo.reconcileAccountBalance(
          accountId: 'account_bank_jago',
          actualBalance: 100000,
          recordAdjustmentTransaction: false,
          timestamp: fixedNow,
        );

        // Pocket 1: dinonaktifkan dengan allocatedAmount = 150.000 (akan memicu defisit -50.000 saat dipulihkan)
        await repo.createPocket(
          const PocketModel(
            id: 'p_servis_laptop',
            name: 'Servis Laptop',
            icon: 'build',
            behaviorType: PocketModel.behaviorSinkingFund,
            targetAmount: 300000,
            allocatedAmount: 150000,
            isActive: false,
            billingPeriodValue: 1,
            billingPeriodUnit: PocketModel.periodUnitMonth,
            isRecurring: false,
          ),
        );

        // Pocket 2: ditandai selesai (allocatedAmount = 0, isActive = false) dan punya riwayat transaksi
        await repo.createPocket(
          const PocketModel(
            id: 'p_beli_helm',
            name: 'Beli Helm',
            icon: 'savings',
            behaviorType: PocketModel.behaviorSinkingFund,
            targetAmount: 250000,
            allocatedAmount: 250000,
            isActive: true,
            isRecurring: false,
          ),
        );
        await repo.recordTransaction(
          TransactionModel(
            id: 'tx_helm',
            type: 'EXPENSE',
            amount: 50000,
            accountId: 'account_bank_jago',
            pocketId: 'p_beli_helm',
            categoryId: 'cat_belanja',
            merchantOrNote: 'DP Helm',
            timestamp: fixedNow,
          ),
        );
        await repo.markPocketDone('p_beli_helm');

        await tester.pumpWidget(await buildHomeApp(db: db, repo: repo));
        await tester.pumpAndSettle();

        // Chip Arsip (2) muncul di header PocketsGridSection meskipun 0 pocket aktif
        expect(find.byKey(const Key('btn_open_archived_pockets')), findsOneWidget);
        expect(find.text('Arsip (2)'), findsOneWidget);

        // Buka ArchivedPocketsSheet
        await tester.tap(find.byKey(const Key('btn_open_archived_pockets')));
        await tester.pumpAndSettle();

        expect(find.text('Arsip Pocket'), findsOneWidget);
        expect(find.byKey(const Key('archived_pocket_card_p_servis_laptop')), findsOneWidget);
        expect(find.byKey(const Key('archived_pocket_card_p_beli_helm')), findsOneWidget);
        expect(find.text('Servis Laptop'), findsOneWidget);
        expect(find.text('Beli Helm'), findsOneWidget);
        expect(find.byKey(const Key('archived_status_paused_p_servis_laptop')), findsOneWidget);
        expect(find.byKey(const Key('archived_status_completed_p_beli_helm')), findsOneWidget);
        expect(find.text('Dijeda'), findsOneWidget);
        expect(find.text('Selesai / Lunas'), findsOneWidget);

        // 1. Aktifkan kembali Servis Laptop (allocated 150.000 > saldo 50.000 -> dialog konfirmasi & peringatan defisit)
        await tester.tap(find.byKey(const Key('btn_restore_pocket_p_servis_laptop')));
        await tester.pumpAndSettle();
        expect(find.text('Aktifkan Kembali Pocket?'), findsOneWidget);
        expect(find.textContaining('defisit'), findsOneWidget);

        await tester.tap(find.byKey(const Key('btn_confirm_restore_pocket')));
        await tester.pumpAndSettle();

        // Servis Laptop keluar dari arsip
        expect(find.byKey(const Key('archived_pocket_card_p_servis_laptop')), findsNothing);
        expect(find.byKey(const Key('archived_pocket_card_p_beli_helm')), findsOneWidget);

        // 2. Hapus permanen Beli Helm (pocket arsip terakhir -> FK-safe & empty state bersih)
        await tester.tap(find.byKey(const Key('btn_delete_archived_pocket_p_beli_helm')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('btn_confirm_delete_archived_pocket')));
        await tester.pumpAndSettle();

        // Guardrail 4: Empty state rapi tanpa error saat pocket arsip terakhir dihapus
        expect(find.byKey(const Key('archived_pockets_empty_state')), findsOneWidget);
        expect(find.text('Tidak Ada Pocket di Arsip'), findsOneWidget);

        // Tutup sheet -> Servis Laptop tampil lagi di HomeScreen, chip Arsip hilang
        await tester.tap(find.byTooltip('Tutup'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('pocket_card_p_servis_laptop')), findsOneWidget);
        expect(find.byKey(const Key('btn_open_archived_pockets')), findsNothing);

        // Verifikasi riwayat transaksi lama Beli Helm tetap aman dengan pocketId == null (FK-safe)
        final txs = await repo.getTransactions();
        final helmTx = txs.firstWhere((t) => t.id == 'tx_helm');
        expect(helmTx.pocketId, isNull);
        expect(helmTx.merchantOrNote, equals('DP Helm'));

        expect(tester.takeException(), isNull);
        await db.close();
      },
    );

    testWidgets(
      'Regression 360x800 (Guardrail 4): Header PocketsGridSection dengan total terkunci jutaan + Arsip (N) & ArchivedPocketsSheet 0 overflow (ID/EN, Light/Dark)',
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
          actualBalance: 25000000,
          recordAdjustmentTransaction: false,
          timestamp: fixedNow,
        );

        await repo.createPocket(
          const PocketModel(
            id: 'p_aktif_besar',
            name: 'Dana Darurat',
            icon: 'savings',
            behaviorType: PocketModel.behaviorSinkingFund,
            targetAmount: 20000000,
            allocatedAmount: 12500000,
            isActive: true,
          ),
        );

        for (var i = 1; i <= 3; i++) {
          await repo.createPocket(
            PocketModel(
              id: 'p_arsip_$i',
              name: 'Pocket Arsip Ke-$i Panjang Sekali',
              icon: 'family_restroom',
              behaviorType: PocketModel.behaviorFixedCommitment,
              targetAmount: 500000 * i,
              allocatedAmount: i == 1 ? 100000 : 0,
              isActive: false,
              billingPeriodValue: i,
              billingPeriodUnit: PocketModel.periodUnitMonth,
              isRecurring: i.isOdd,
            ),
          );
        }

        for (final locale in [const Locale('id'), const Locale('en')]) {
          for (final mode in [ThemeMode.light, ThemeMode.dark]) {
            await tester.pumpWidget(
              await buildHomeApp(
                db: db,
                repo: repo,
                locale: locale,
                themeMode: mode,
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            final expectedChip =
                locale.languageCode == 'en' ? 'Archive (3)' : 'Arsip (3)';
            expect(find.text(expectedChip), findsOneWidget);

            // Buka ArchivedPocketsSheet -> verifikasi 0 overflow
            await tester.tap(find.byKey(const Key('btn_open_archived_pockets')));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            await tester.tap(
              find.byTooltip(locale.languageCode == 'en' ? 'Close' : 'Tutup'),
            );
            await tester.pumpAndSettle();
          }
        }

        await db.close();
      },
    );
  });
}
