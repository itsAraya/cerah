import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:cerah/core/database/app_database.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  group('Drift AppDatabase Schema Tests', () {
    test('Can insert and retrieve CycleSettings', () async {
      final now = DateTime.now().millisecondsSinceEpoch;
      await db.into(db.cycleSettings).insert(
            CycleSettingsCompanion.insert(
              id: const Value(1),
              cycleDurationDays: const Value(14),
              triggerMode: const Value('EVENT_DRIVEN'),
              activeCycleStart: now,
              activeCycleEnd: now + (14 * 86400000),
            ),
          );

      final settings = await db.select(db.cycleSettings).getSingle();
      expect(settings.id, equals(1));
      expect(settings.cycleDurationDays, equals(14));
      expect(settings.triggerMode, equals('EVENT_DRIVEN'));
      expect(settings.activeCycleStart, equals(now));
      expect(settings.activeCycleEnd, equals(now + (14 * 86400000)));
    });

    test('Can insert and retrieve Accounts, Pockets, Categories, and Transactions', () async {
      // 1. Insert Account
      await db.into(db.accounts).insert(
            AccountsCompanion.insert(
              id: 'acc-jago',
              name: 'Bank Jago',
              type: 'LIQUID',
              balance: const Value(500000),
              isDefaultPayment: const Value(true),
            ),
          );

      // 2. Insert Pocket
      await db.into(db.pockets).insert(
            PocketsCompanion.insert(
              id: 'pocket-kakak',
              name: 'Kirim Kakak',
              icon: 'family',
              behaviorType: 'FIXED_COMMITMENT',
              targetAmount: const Value(200000),
              allocatedAmount: const Value(100000),
              allocationRule: const Value('AUTO_BY_CYCLE'),
              customSplitValue: const Value(0),
              isActive: const Value(true),
            ),
          );

      // 3. Insert Category
      await db.into(db.categories).insert(
            CategoriesCompanion.insert(
              id: 'cat-salary',
              name: 'Gaji',
              type: 'INCOME',
              icon: 'wallet',
            ),
          );

      // 4. Insert Transaction
      final txTime = DateTime.now().millisecondsSinceEpoch;
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              id: 'tx-1',
              type: 'INCOME',
              amount: 500000,
              accountId: 'acc-jago',
              pocketId: const Value('pocket-kakak'),
              categoryId: 'cat-salary',
              merchantOrNote: const Value('Gaji Bulanan'),
              isPrimaryIncome: const Value(true),
              timestamp: txTime,
            ),
          );

      final retrievedTx = await db.select(db.transactions).getSingle();
      expect(retrievedTx.id, equals('tx-1'));
      expect(retrievedTx.amount, equals(500000));
      expect(retrievedTx.isPrimaryIncome, isTrue);
      expect(retrievedTx.pocketId, equals('pocket-kakak'));

      final retrievedAccount = await db.select(db.accounts).getSingle();
      expect(retrievedAccount.name, equals('Bank Jago'));
      expect(retrievedAccount.balance, equals(500000));

      final retrievedPocket = await db.select(db.pockets).getSingle();
      expect(retrievedPocket.targetAmount, equals(200000));
      expect(retrievedPocket.allocatedAmount, equals(100000));
    });

    test('Can insert and retrieve ReceivableParticipants with foreign key to Pockets', () async {
      await db.into(db.pockets).insert(
            PocketsCompanion.insert(
              id: 'pocket-futsal',
              name: 'Lapangan Futsal',
              icon: 'handshake',
              behaviorType: 'DEBT_RECEIVABLE',
              allocatedAmount: const Value(94500),
            ),
          );

      await db.into(db.receivableParticipants).insert(
            ReceivableParticipantsCompanion.insert(
              id: 'rp-1',
              pocketId: 'pocket-futsal',
              name: 'Andi',
              shareAmount: 10500,
              paidAmount: const Value(0),
              isMe: const Value(false),
              itemSummary: const Value('Lapangan 1 jam'),
              createdAt: 1700000000000,
            ),
          );

      final rows = await db.select(db.receivableParticipants).get();
      expect(rows.length, equals(1));
      expect(rows.first.name, equals('Andi'));
      expect(rows.first.shareAmount, equals(10500));
      expect(rows.first.paidAmount, equals(0));
      expect(rows.first.isMe, isFalse);
      expect(rows.first.itemSummary, equals('Lapangan 1 jam'));
    });

    test('Safe migration v1 -> v2 preserves existing user data and creates receivable_participants', () async {
      await db.close();
      final migratedDb = AppDatabase.forTesting(
        NativeDatabase.memory(
          setup: (rawDb) {
            // Simulasi database SQLite versi 1 sebelum Tiket 3.7
            rawDb.execute('''
              CREATE TABLE cycle_settings (
                id INTEGER NOT NULL PRIMARY KEY,
                cycle_duration_days INTEGER NOT NULL DEFAULT 14,
                trigger_mode TEXT NOT NULL DEFAULT 'EVENT_DRIVEN',
                fixed_day_of_month INTEGER NULL,
                active_cycle_start INTEGER NOT NULL,
                active_cycle_end INTEGER NOT NULL
              );
            ''');
            rawDb.execute('''
              CREATE TABLE accounts (
                id TEXT NOT NULL PRIMARY KEY,
                name TEXT NOT NULL,
                type TEXT NOT NULL,
                balance INTEGER NOT NULL DEFAULT 0,
                is_default_payment INTEGER NOT NULL DEFAULT 0
              );
            ''');
            rawDb.execute('''
              CREATE TABLE pockets (
                id TEXT NOT NULL PRIMARY KEY,
                name TEXT NOT NULL,
                icon TEXT NOT NULL,
                behavior_type TEXT NOT NULL,
                target_amount INTEGER NOT NULL DEFAULT 0,
                allocated_amount INTEGER NOT NULL DEFAULT 0,
                allocation_rule TEXT NOT NULL DEFAULT 'AUTO_BY_CYCLE',
                custom_split_value INTEGER NOT NULL DEFAULT 0,
                is_active INTEGER NOT NULL DEFAULT 1
              );
            ''');
            rawDb.execute('''
              CREATE TABLE categories (
                id TEXT NOT NULL PRIMARY KEY,
                name TEXT NOT NULL,
                type TEXT NOT NULL,
                icon TEXT NOT NULL
              );
            ''');
            rawDb.execute('''
              CREATE TABLE transactions (
                id TEXT NOT NULL PRIMARY KEY,
                type TEXT NOT NULL,
                amount INTEGER NOT NULL,
                account_id TEXT NOT NULL REFERENCES accounts (id),
                pocket_id TEXT NULL REFERENCES pockets (id),
                category_id TEXT NOT NULL REFERENCES categories (id),
                merchant_or_note TEXT NULL,
                is_primary_income INTEGER NOT NULL DEFAULT 0,
                timestamp INTEGER NOT NULL
              );
            ''');

            // Masukkan data eksisting user di v1
            rawDb.execute('''
              INSERT INTO cycle_settings (id, cycle_duration_days, trigger_mode, active_cycle_start, active_cycle_end)
              VALUES (1, 14, 'EVENT_DRIVEN', 1700000000000, 1701209600000);
            ''');
            rawDb.execute('''
              INSERT INTO accounts (id, name, type, balance, is_default_payment)
              VALUES ('acc_jago', 'Bank Jago', 'LIQUID', 750000, 1);
            ''');
            rawDb.execute('''
              INSERT INTO pockets (id, name, icon, behavior_type, target_amount, allocated_amount)
              VALUES ('pocket_existing', 'Talangan Lama', 'handshake', 'DEBT_RECEIVABLE', 0, 50000);
            ''');
            rawDb.execute('PRAGMA user_version = 1;');
          },
        ),
      );

      addTearDown(() async => migratedDb.close());

      // Buka database v2 -> onUpgrade(1 -> 2) dieksekusi otomatis
      final accounts = await migratedDb.select(migratedDb.accounts).get();
      final pockets = await migratedDb.select(migratedDb.pockets).get();
      final settings = await migratedDb.select(migratedDb.cycleSettings).getSingle();

      expect(accounts.length, equals(1));
      expect(accounts.first.balance, equals(750000));
      expect(pockets.length, equals(1));
      expect(pockets.first.name, equals('Talangan Lama'));
      expect(pockets.first.allocatedAmount, equals(50000));
      expect(settings.cycleDurationDays, equals(14));

      // Tabel baru receivable_participants harus sudah ada dan FK aktif
      await migratedDb.into(migratedDb.receivableParticipants).insert(
            ReceivableParticipantsCompanion.insert(
              id: 'rp_after_migration',
              pocketId: 'pocket_existing',
              name: 'Budi',
              shareAmount: 50000,
              createdAt: 1700000100000,
            ),
          );
      final participants =
          await migratedDb.select(migratedDb.receivableParticipants).get();
      expect(participants.length, equals(1));
      expect(participants.first.name, equals('Budi'));

      // Verifikasi PRAGMA foreign_keys = ON (pocket_id tidak valid harus gagal)
      await expectLater(
        () => migratedDb.into(migratedDb.receivableParticipants).insert(
              ReceivableParticipantsCompanion.insert(
                id: 'rp_invalid_fk',
                pocketId: 'pocket_tidak_ada',
                name: 'Invalid',
                shareAmount: 10000,
                createdAt: 1700000100000,
              ),
            ),
        throwsA(anything),
      );
    });

    test(
      'Safe migration v2 -> v3 preserves existing pockets and populates default billingPeriodValue=1, billingPeriodUnit=MONTH, isRecurring=true',
      () async {
        await db.close();
        final migratedV2ToV3Db = AppDatabase.forTesting(
          NativeDatabase.memory(
            setup: (rawDb) {
              // Simulasi database SQLite versi 2 (sebelum penambahan 3 kolom periode tagihan di v3)
              rawDb.execute('''
                CREATE TABLE cycle_settings (
                  id INTEGER NOT NULL PRIMARY KEY,
                  cycle_duration_days INTEGER NOT NULL DEFAULT 14,
                  trigger_mode TEXT NOT NULL DEFAULT 'EVENT_DRIVEN',
                  fixed_day_of_month INTEGER NULL,
                  active_cycle_start INTEGER NOT NULL,
                  active_cycle_end INTEGER NOT NULL
                );
              ''');
              rawDb.execute('''
                CREATE TABLE accounts (
                  id TEXT NOT NULL PRIMARY KEY,
                  name TEXT NOT NULL,
                  type TEXT NOT NULL,
                  balance INTEGER NOT NULL DEFAULT 0,
                  is_default_payment INTEGER NOT NULL DEFAULT 0
                );
              ''');
              rawDb.execute('''
                CREATE TABLE pockets (
                  id TEXT NOT NULL PRIMARY KEY,
                  name TEXT NOT NULL,
                  icon TEXT NOT NULL,
                  behavior_type TEXT NOT NULL,
                  target_amount INTEGER NOT NULL DEFAULT 0,
                  allocated_amount INTEGER NOT NULL DEFAULT 0,
                  allocation_rule TEXT NOT NULL DEFAULT 'AUTO_BY_CYCLE',
                  custom_split_value INTEGER NOT NULL DEFAULT 0,
                  is_active INTEGER NOT NULL DEFAULT 1
                );
              ''');
              rawDb.execute('''
                CREATE TABLE categories (
                  id TEXT NOT NULL PRIMARY KEY,
                  name TEXT NOT NULL,
                  type TEXT NOT NULL,
                  icon TEXT NOT NULL
                );
              ''');
              rawDb.execute('''
                CREATE TABLE transactions (
                  id TEXT NOT NULL PRIMARY KEY,
                  type TEXT NOT NULL,
                  amount INTEGER NOT NULL,
                  account_id TEXT NOT NULL REFERENCES accounts (id),
                  pocket_id TEXT NULL REFERENCES pockets (id),
                  category_id TEXT NOT NULL REFERENCES categories (id),
                  merchant_or_note TEXT NULL,
                  is_primary_income INTEGER NOT NULL DEFAULT 0,
                  timestamp INTEGER NOT NULL
                );
              ''');
              rawDb.execute('''
                CREATE TABLE receivable_participants (
                  id TEXT NOT NULL PRIMARY KEY,
                  pocket_id TEXT NOT NULL REFERENCES pockets (id),
                  name TEXT NOT NULL,
                  share_amount INTEGER NOT NULL,
                  paid_amount INTEGER NOT NULL DEFAULT 0,
                  is_me INTEGER NOT NULL DEFAULT 0,
                  item_summary TEXT NULL,
                  created_at INTEGER NOT NULL
                );
              ''');

              // Masukkan pocket eksisting user di v2
              rawDb.execute('''
                INSERT INTO pockets (id, name, icon, behavior_type, target_amount, allocated_amount, allocation_rule, custom_split_value, is_active)
                VALUES ('pocket_kakak_v2', 'Kirim Kakak', 'family_restroom', 'FIXED_COMMITMENT', 200000, 100000, 'AUTO_BY_CYCLE', 0, 1);
              ''');
              rawDb.execute('PRAGMA user_version = 2;');
            },
          ),
        );

        addTearDown(() async => migratedV2ToV3Db.close());

        // Buka database v3 -> onUpgrade(2 -> 3) menambahkan 3 kolom pada pockets secara non-destruktif
        final pockets = await migratedV2ToV3Db.select(migratedV2ToV3Db.pockets).get();
        expect(pockets.length, equals(1));
        final kakak = pockets.first;
        expect(kakak.id, equals('pocket_kakak_v2'));
        expect(kakak.name, equals('Kirim Kakak'));
        expect(kakak.targetAmount, equals(200000));
        expect(kakak.allocatedAmount, equals(100000));
        expect(kakak.billingPeriodValue, equals(1));
        expect(kakak.billingPeriodUnit, equals('MONTH'));
        expect(kakak.isRecurring, isTrue);
      },
    );

    test(
      'Safe migration v3 -> v4 preserves existing transactions with destinationAccountId == null and enforces FK on new transfers',
      () async {
        await db.close();
        final migratedV3ToV4Db = AppDatabase.forTesting(
          NativeDatabase.memory(
            setup: (rawDb) {
              rawDb.execute('''
                CREATE TABLE cycle_settings (
                  id INTEGER NOT NULL PRIMARY KEY,
                  cycle_duration_days INTEGER NOT NULL DEFAULT 14,
                  trigger_mode TEXT NOT NULL DEFAULT 'EVENT_DRIVEN',
                  fixed_day_of_month INTEGER NULL,
                  active_cycle_start INTEGER NOT NULL,
                  active_cycle_end INTEGER NOT NULL
                );
              ''');
              rawDb.execute('''
                CREATE TABLE accounts (
                  id TEXT NOT NULL PRIMARY KEY,
                  name TEXT NOT NULL,
                  type TEXT NOT NULL,
                  balance INTEGER NOT NULL DEFAULT 0,
                  is_default_payment INTEGER NOT NULL DEFAULT 0
                );
              ''');
              rawDb.execute('''
                CREATE TABLE pockets (
                  id TEXT NOT NULL PRIMARY KEY,
                  name TEXT NOT NULL,
                  icon TEXT NOT NULL,
                  behavior_type TEXT NOT NULL,
                  target_amount INTEGER NOT NULL DEFAULT 0,
                  allocated_amount INTEGER NOT NULL DEFAULT 0,
                  allocation_rule TEXT NOT NULL DEFAULT 'AUTO_BY_CYCLE',
                  custom_split_value INTEGER NOT NULL DEFAULT 0,
                  is_active INTEGER NOT NULL DEFAULT 1,
                  billing_period_value INTEGER NOT NULL DEFAULT 1,
                  billing_period_unit TEXT NOT NULL DEFAULT 'MONTH',
                  is_recurring INTEGER NOT NULL DEFAULT 1
                );
              ''');
              rawDb.execute('''
                CREATE TABLE categories (
                  id TEXT NOT NULL PRIMARY KEY,
                  name TEXT NOT NULL,
                  type TEXT NOT NULL,
                  icon TEXT NOT NULL
                );
              ''');
              rawDb.execute('''
                CREATE TABLE transactions (
                  id TEXT NOT NULL PRIMARY KEY,
                  type TEXT NOT NULL,
                  amount INTEGER NOT NULL,
                  account_id TEXT NOT NULL REFERENCES accounts (id),
                  pocket_id TEXT NULL REFERENCES pockets (id),
                  category_id TEXT NOT NULL REFERENCES categories (id),
                  merchant_or_note TEXT NULL,
                  is_primary_income INTEGER NOT NULL DEFAULT 0,
                  timestamp INTEGER NOT NULL
                );
              ''');
              rawDb.execute('''
                CREATE TABLE receivable_participants (
                  id TEXT NOT NULL PRIMARY KEY,
                  pocket_id TEXT NOT NULL REFERENCES pockets (id),
                  name TEXT NOT NULL,
                  share_amount INTEGER NOT NULL,
                  paid_amount INTEGER NOT NULL DEFAULT 0,
                  is_me INTEGER NOT NULL DEFAULT 0,
                  item_summary TEXT NULL,
                  created_at INTEGER NOT NULL
                );
              ''');

              rawDb.execute('''
                INSERT INTO accounts (id, name, type, balance, is_default_payment)
                VALUES ('acc_jago', 'Bank Jago', 'LIQUID', 500000, 1),
                       ('acc_gopay', 'GoPay', 'LIQUID', 100000, 0);
              ''');
              rawDb.execute('''
                INSERT INTO categories (id, name, type, icon)
                VALUES ('cat_makan', 'Makan', 'EXPENSE', 'restaurant'),
                       ('cat_cicilan', 'Cicilan', 'EXPENSE', 'receipt_long');
              ''');
              rawDb.execute('''
                INSERT INTO transactions (id, type, amount, account_id, pocket_id, category_id, merchant_or_note, is_primary_income, timestamp)
                VALUES ('tx_v3_expense', 'EXPENSE', 25000, 'acc_jago', NULL, 'cat_makan', 'Nasi Padang', 0, 1700000100000),
                       ('tx_v3_transfer', 'TRANSFER', 100000, 'acc_jago', NULL, 'cat_cicilan', 'Topup GoPay Lama', 0, 1700000200000);
              ''');
              rawDb.execute('PRAGMA user_version = 3;');
            },
          ),
        );

        addTearDown(() async => migratedV3ToV4Db.close());

        final txs = await migratedV3ToV4Db.select(migratedV3ToV4Db.transactions).get();
        expect(txs.length, equals(2));

        final oldExpense = txs.firstWhere((t) => t.id == 'tx_v3_expense');
        expect(oldExpense.amount, equals(25000));
        expect(oldExpense.merchantOrNote, equals('Nasi Padang'));
        expect(oldExpense.destinationAccountId, isNull);

        final oldTransfer = txs.firstWhere((t) => t.id == 'tx_v3_transfer');
        expect(oldTransfer.amount, equals(100000));
        expect(oldTransfer.destinationAccountId, isNull);

        // Insert transaksi TRANSFER baru v4 dengan destinationAccountId valid
        await migratedV3ToV4Db.into(migratedV3ToV4Db.transactions).insert(
              TransactionsCompanion.insert(
                id: 'tx_v4_transfer',
                type: 'TRANSFER',
                amount: 50000,
                accountId: 'acc_jago',
                destinationAccountId: const Value('acc_gopay'),
                categoryId: 'cat_cicilan',
                merchantOrNote: const Value('Topup Baru'),
                timestamp: 1700000300000,
              ),
            );
        final inserted = await (migratedV3ToV4Db.select(migratedV3ToV4Db.transactions)
              ..where((t) => t.id.equals('tx_v4_transfer')))
            .getSingle();
        expect(inserted.destinationAccountId, equals('acc_gopay'));

        // Verifikasi PRAGMA foreign_keys = ON pada destination_account_id
        await expectLater(
          () => migratedV3ToV4Db.into(migratedV3ToV4Db.transactions).insert(
                TransactionsCompanion.insert(
                  id: 'tx_v4_invalid_dest',
                  type: 'TRANSFER',
                  amount: 10000,
                  accountId: 'acc_jago',
                  destinationAccountId: const Value('acc_tidak_ada'),
                  categoryId: 'cat_cicilan',
                  timestamp: 1700000400000,
                ),
              ),
          throwsA(anything),
        );
      },
    );

    test(
      'Safe migration v4 -> v5 preserves existing pockets with default isHidden=false and isCompleted=false',
      () async {
        await db.close();
        final migratedV4ToV5Db = AppDatabase.forTesting(
          NativeDatabase.memory(
            setup: (rawDb) {
              rawDb.execute('''
                CREATE TABLE cycle_settings (
                  id INTEGER NOT NULL PRIMARY KEY,
                  cycle_duration_days INTEGER NOT NULL DEFAULT 14,
                  trigger_mode TEXT NOT NULL DEFAULT 'EVENT_DRIVEN',
                  fixed_day_of_month INTEGER NULL,
                  active_cycle_start INTEGER NOT NULL,
                  active_cycle_end INTEGER NOT NULL
                );
              ''');
              rawDb.execute('''
                CREATE TABLE accounts (
                  id TEXT NOT NULL PRIMARY KEY,
                  name TEXT NOT NULL,
                  type TEXT NOT NULL,
                  balance INTEGER NOT NULL DEFAULT 0,
                  is_default_payment INTEGER NOT NULL DEFAULT 0
                );
              ''');
              rawDb.execute('''
                CREATE TABLE pockets (
                  id TEXT NOT NULL PRIMARY KEY,
                  name TEXT NOT NULL,
                  icon TEXT NOT NULL,
                  behavior_type TEXT NOT NULL,
                  target_amount INTEGER NOT NULL DEFAULT 0,
                  allocated_amount INTEGER NOT NULL DEFAULT 0,
                  allocation_rule TEXT NOT NULL DEFAULT 'AUTO_BY_CYCLE',
                  custom_split_value INTEGER NOT NULL DEFAULT 0,
                  is_active INTEGER NOT NULL DEFAULT 1,
                  billing_period_value INTEGER NOT NULL DEFAULT 1,
                  billing_period_unit TEXT NOT NULL DEFAULT 'MONTH',
                  is_recurring INTEGER NOT NULL DEFAULT 1
                );
              ''');
              rawDb.execute('''
                CREATE TABLE categories (
                  id TEXT NOT NULL PRIMARY KEY,
                  name TEXT NOT NULL,
                  type TEXT NOT NULL,
                  icon TEXT NOT NULL
                );
              ''');
              rawDb.execute('''
                CREATE TABLE transactions (
                  id TEXT NOT NULL PRIMARY KEY,
                  type TEXT NOT NULL,
                  amount INTEGER NOT NULL,
                  account_id TEXT NOT NULL REFERENCES accounts (id),
                  destination_account_id TEXT NULL REFERENCES accounts (id),
                  pocket_id TEXT NULL REFERENCES pockets (id),
                  category_id TEXT NOT NULL REFERENCES categories (id),
                  merchant_or_note TEXT NULL,
                  is_primary_income INTEGER NOT NULL DEFAULT 0,
                  timestamp INTEGER NOT NULL
                );
              ''');
              rawDb.execute('''
                CREATE TABLE receivable_participants (
                  id TEXT NOT NULL PRIMARY KEY,
                  pocket_id TEXT NOT NULL REFERENCES pockets (id),
                  name TEXT NOT NULL,
                  share_amount INTEGER NOT NULL,
                  paid_amount INTEGER NOT NULL DEFAULT 0,
                  is_me INTEGER NOT NULL DEFAULT 0,
                  item_summary TEXT NULL,
                  created_at INTEGER NOT NULL
                );
              ''');

              rawDb.execute('''
                INSERT INTO pockets (id, name, icon, behavior_type, target_amount, allocated_amount, allocation_rule, custom_split_value, is_active, billing_period_value, billing_period_unit, is_recurring)
                VALUES ('pocket_v4_aktif', 'Dana Darurat', 'savings', 'SINKING_FUND', 5000000, 1250000, 'AUTO_BY_CYCLE', 0, 1, 1, 'MONTH', 1),
                       ('pocket_v4_arsip', 'Servis Lama', 'build', 'SINKING_FUND', 300000, 0, 'AUTO_BY_CYCLE', 0, 0, 1, 'MONTH', 0);
              ''');
              rawDb.execute('PRAGMA user_version = 4;');
            },
          ),
        );

        addTearDown(() async => migratedV4ToV5Db.close());

        final pockets =
            await migratedV4ToV5Db.select(migratedV4ToV5Db.pockets).get();
        expect(pockets.length, equals(2));

        final active = pockets.firstWhere((p) => p.id == 'pocket_v4_aktif');
        expect(active.name, equals('Dana Darurat'));
        expect(active.allocatedAmount, equals(1250000));
        expect(active.isActive, isTrue);
        expect(active.isHidden, isFalse);
        expect(active.isCompleted, isFalse);

        final archived = pockets.firstWhere((p) => p.id == 'pocket_v4_arsip');
        expect(archived.isActive, isFalse);
        expect(archived.isHidden, isFalse);
        expect(archived.isCompleted, isFalse);

        // Verifikasi kolom baru v5 dapat ditulis & dibaca dengan akurat
        await migratedV4ToV5Db.into(migratedV4ToV5Db.pockets).insert(
              PocketsCompanion.insert(
                id: 'pocket_v5_hidden',
                name: 'Tabungan Rahasia',
                icon: 'savings',
                behaviorType: 'SINKING_FUND',
                targetAmount: const Value(2000000),
                allocatedAmount: const Value(500000),
                isActive: const Value(true),
                isHidden: const Value(true),
                isCompleted: const Value(false),
              ),
            );

        final inserted = await (migratedV4ToV5Db.select(migratedV4ToV5Db.pockets)
              ..where((p) => p.id.equals('pocket_v5_hidden')))
            .getSingle();
        expect(inserted.isHidden, isTrue);
        expect(inserted.isCompleted, isFalse);
      },
    );

    test(
      'Migrasi aman v5 -> v6 menambahkan tabel pocket_items serta kolom transactions.note & transactions.location tanpa merusak data lama',
      () async {
        final migratedV5ToV6Db = AppDatabase.forTesting(
          NativeDatabase.memory(
            setup: (rawDb) {
              rawDb.execute('''
                CREATE TABLE cycle_settings (
                  id INTEGER NOT NULL PRIMARY KEY,
                  cycle_duration_days INTEGER NOT NULL DEFAULT 14,
                  trigger_mode TEXT NOT NULL DEFAULT 'EVENT_DRIVEN',
                  fixed_day_of_month INTEGER NULL,
                  active_cycle_start INTEGER NOT NULL,
                  active_cycle_end INTEGER NOT NULL
                );
              ''');
              rawDb.execute('''
                CREATE TABLE accounts (
                  id TEXT NOT NULL PRIMARY KEY,
                  name TEXT NOT NULL,
                  type TEXT NOT NULL,
                  balance INTEGER NOT NULL DEFAULT 0,
                  is_default_payment INTEGER NOT NULL DEFAULT 0
                );
              ''');
              rawDb.execute('''
                CREATE TABLE pockets (
                  id TEXT NOT NULL PRIMARY KEY,
                  name TEXT NOT NULL,
                  icon TEXT NOT NULL,
                  behavior_type TEXT NOT NULL,
                  target_amount INTEGER NOT NULL DEFAULT 0,
                  allocated_amount INTEGER NOT NULL DEFAULT 0,
                  allocation_rule TEXT NOT NULL DEFAULT 'AUTO_BY_CYCLE',
                  custom_split_value INTEGER NOT NULL DEFAULT 0,
                  is_active INTEGER NOT NULL DEFAULT 1,
                  billing_period_value INTEGER NOT NULL DEFAULT 1,
                  billing_period_unit TEXT NOT NULL DEFAULT 'MONTH',
                  is_recurring INTEGER NOT NULL DEFAULT 1,
                  is_hidden INTEGER NOT NULL DEFAULT 0,
                  is_completed INTEGER NOT NULL DEFAULT 0
                );
              ''');
              rawDb.execute('''
                CREATE TABLE categories (
                  id TEXT NOT NULL PRIMARY KEY,
                  name TEXT NOT NULL,
                  type TEXT NOT NULL,
                  icon TEXT NOT NULL
                );
              ''');
              rawDb.execute('''
                CREATE TABLE transactions (
                  id TEXT NOT NULL PRIMARY KEY,
                  type TEXT NOT NULL,
                  amount INTEGER NOT NULL,
                  account_id TEXT NOT NULL REFERENCES accounts (id),
                  destination_account_id TEXT NULL REFERENCES accounts (id),
                  pocket_id TEXT NULL REFERENCES pockets (id),
                  category_id TEXT NOT NULL REFERENCES categories (id),
                  merchant_or_note TEXT NULL,
                  is_primary_income INTEGER NOT NULL DEFAULT 0,
                  timestamp INTEGER NOT NULL
                );
              ''');
              rawDb.execute('''
                CREATE TABLE receivable_participants (
                  id TEXT NOT NULL PRIMARY KEY,
                  pocket_id TEXT NOT NULL REFERENCES pockets (id),
                  name TEXT NOT NULL,
                  share_amount INTEGER NOT NULL,
                  paid_amount INTEGER NOT NULL DEFAULT 0,
                  is_me INTEGER NOT NULL DEFAULT 0,
                  item_summary TEXT NULL,
                  created_at INTEGER NOT NULL
                );
              ''');
              rawDb.execute('''
                INSERT INTO accounts (id, name, type, balance, is_default_payment)
                VALUES ('acc_1', 'Bank Jago', 'LIQUID', 500000, 1);
              ''');
              rawDb.execute('''
                INSERT INTO categories (id, name, type, icon)
                VALUES ('cat_1', 'Transport', 'EXPENSE', 'commute');
              ''');
              rawDb.execute('''
                INSERT INTO pockets (id, name, icon, behavior_type, target_amount, allocated_amount)
                VALUES ('p_utils', 'Monthly Utils', 'shopping_bag', 'FIXED_COMMITMENT', 100000, 50000);
              ''');
              rawDb.execute('''
                INSERT INTO transactions (id, type, amount, account_id, pocket_id, category_id, merchant_or_note, is_primary_income, timestamp)
                VALUES ('tx_v5', 'EXPENSE', 25000, 'acc_1', NULL, 'cat_1', 'SPBU Lama', 0, 1700000000000);
              ''');
              rawDb.execute('PRAGMA user_version = 5;');
            },
          ),
        );

        addTearDown(() async => migratedV5ToV6Db.close());

        final oldTx = await (migratedV5ToV6Db.select(migratedV5ToV6Db.transactions)
              ..where((t) => t.id.equals('tx_v5')))
            .getSingle();
        expect(oldTx.merchantOrNote, equals('SPBU Lama'));
        expect(oldTx.note, isNull);
        expect(oldTx.location, isNull);

        await migratedV5ToV6Db.into(migratedV5ToV6Db.transactions).insert(
              TransactionsCompanion.insert(
                id: 'tx_v6',
                type: 'EXPENSE',
                amount: 50000,
                accountId: 'acc_1',
                categoryId: 'cat_1',
                merchantOrNote: const Value('SPBU Pertamina'),
                note: const Value('Pertalite 4L'),
                location: const Value('Purworejo'),
                timestamp: 1700000100000,
              ),
            );
        await migratedV5ToV6Db.into(migratedV5ToV6Db.pocketItems).insert(
              PocketItemsCompanion.insert(
                id: 'pi_sabun',
                pocketId: 'p_utils',
                name: 'Sabun',
                amount: const Value(15000),
                lifespanValue: const Value(2),
                lifespanUnit: const Value('WEEK'),
                lastRestockedAt: 1700000000000,
                nextDueAt: 1701209600000,
                createdAt: 1700000000000,
              ),
            );

        final v6Tx = await (migratedV5ToV6Db.select(migratedV5ToV6Db.transactions)
              ..where((t) => t.id.equals('tx_v6')))
            .getSingle();
        expect(v6Tx.note, equals('Pertalite 4L'));
        expect(v6Tx.location, equals('Purworejo'));

        final items =
            await migratedV5ToV6Db.select(migratedV5ToV6Db.pocketItems).get();
        expect(items.length, equals(1));
        expect(items.first.name, equals('Sabun'));
      },
    );
  });
}
