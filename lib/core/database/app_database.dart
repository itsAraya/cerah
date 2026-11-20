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
  ReceivableParticipants,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(conn.openConnection());

  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.createTable(receivableParticipants);
          }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}
