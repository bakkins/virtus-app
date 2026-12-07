import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/data/database.dart' as db;

void main() {
  test('upgrading a v7 database gives routines private visibility', () async {
    final upgraded = db.AppDatabase(
      NativeDatabase.memory(
        setup: (raw) {
          raw.execute('''
            CREATE TABLE workouts (
              id TEXT NOT NULL PRIMARY KEY
            )
          ''');
          raw.execute('''
            CREATE TABLE exercise_templates (
              id TEXT NOT NULL PRIMARY KEY
            )
          ''');
          raw.execute('''
            CREATE TABLE routines (
              id TEXT NOT NULL PRIMARY KEY,
              owner_id TEXT NOT NULL DEFAULT 'local',
              name TEXT NOT NULL,
              created_at INTEGER NOT NULL,
              updated_at INTEGER NOT NULL,
              deleted_at INTEGER NULL
            )
          ''');
          raw.execute('''
            INSERT INTO routines
              (id, owner_id, name, created_at, updated_at, deleted_at)
            VALUES ('old-routine', 'local', 'Old routine', 1, 1, NULL)
          ''');
          raw.execute('PRAGMA user_version = 7');
        },
      ),
    );
    addTearDown(upgraded.close);

    final rows = await upgraded.select(upgraded.routines).get();
    expect(rows, hasLength(1));
    expect(rows.single.name, 'Old routine');
    expect(rows.single.visibility, 'private');
  });
}
