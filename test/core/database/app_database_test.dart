import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart';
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
  });
}
