import 'package:drift/drift.dart';

class CycleSettings extends Table {
  IntColumn get id => integer()();
  IntColumn get cycleDurationDays => integer().withDefault(const Constant(14))();
  TextColumn get triggerMode => text().withDefault(const Constant('EVENT_DRIVEN'))();
  IntColumn get fixedDayOfMonth => integer().nullable()();
  IntColumn get activeCycleStart => integer()();
  IntColumn get activeCycleEnd => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

class Accounts extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get type => text()(); // 'LIQUID' | 'LIABILITY'
  IntColumn get balance => integer().withDefault(const Constant(0))();
  BoolColumn get isDefaultPayment => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

class Pockets extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get icon => text()();
  TextColumn get behaviorType => text()(); // 'FIXED_COMMITMENT' | 'INSTALLMENT_RESERVE' | 'SINKING_FUND' | 'SPENDING_CAP' | 'DEBT_PAYABLE' | 'DEBT_RECEIVABLE'
  IntColumn get targetAmount => integer().withDefault(const Constant(0))();
  IntColumn get allocatedAmount => integer().withDefault(const Constant(0))();
  TextColumn get allocationRule => text().withDefault(const Constant('AUTO_BY_CYCLE'))();
  IntColumn get customSplitValue => integer().withDefault(const Constant(0))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  IntColumn get billingPeriodValue => integer().withDefault(const Constant(1))();
  TextColumn get billingPeriodUnit => text().withDefault(const Constant('MONTH'))(); // 'DAY' | 'WEEK' | 'MONTH' | 'YEAR'
  BoolColumn get isRecurring => boolean().withDefault(const Constant(true))();
  BoolColumn get isHidden => boolean().withDefault(const Constant(false))();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

class Categories extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get type => text()(); // 'INCOME' | 'EXPENSE'
  TextColumn get icon => text()();

  @override
  Set<Column> get primaryKey => {id};
}

class Transactions extends Table {
  TextColumn get id => text()();
  TextColumn get type => text()(); // 'INCOME' | 'EXPENSE' | 'TRANSFER'
  IntColumn get amount => integer()();
  TextColumn get accountId => text().references(Accounts, #id)();
  TextColumn get destinationAccountId =>
      text().nullable().references(Accounts, #id)();
  TextColumn get pocketId => text().nullable().references(Pockets, #id)();
  TextColumn get categoryId => text().references(Categories, #id)();
  TextColumn get merchantOrNote => text().nullable()();
  TextColumn get note => text().nullable()();
  TextColumn get location => text().nullable()();
  BoolColumn get isPrimaryIncome => boolean().withDefault(const Constant(false))();
  IntColumn get timestamp => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

class ReceivableParticipants extends Table {
  TextColumn get id => text()();
  TextColumn get pocketId => text().references(Pockets, #id)();
  TextColumn get name => text()();
  IntColumn get shareAmount => integer()();
  IntColumn get paidAmount => integer().withDefault(const Constant(0))();
  BoolColumn get isMe => boolean().withDefault(const Constant(false))();
  TextColumn get itemSummary => text().nullable()();
  IntColumn get createdAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

class PocketItems extends Table {
  TextColumn get id => text()();
  TextColumn get pocketId => text().references(Pockets, #id)();
  TextColumn get name => text()();
  IntColumn get amount => integer().withDefault(const Constant(0))();
  IntColumn get lifespanValue => integer().withDefault(const Constant(1))();
  TextColumn get lifespanUnit => text().withDefault(const Constant('MONTH'))();
  IntColumn get lastRestockedAt => integer()();
  IntColumn get nextDueAt => integer()();
  BoolColumn get isDueBilled => boolean().withDefault(const Constant(false))();
  IntColumn get createdAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}
