import 'package:drift/drift.dart';

import 'connection/connection.dart' as conn;
import 'schema.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [
  CycleSettings,
  Accounts,
  Pockets,
  Categories,
  Transactions,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(conn.openConnection());

  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}
