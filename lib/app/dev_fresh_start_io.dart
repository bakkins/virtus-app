import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:virtus_app/data/database.dart';

/// Removes on-device state so the next launch looks like a first install.
///
/// Development-only: call from `main` behind a `bool.fromEnvironment` flag and
/// a `kReleaseMode` guard.
Future<void> resetLocalDataForDevelopment({required bool signOut}) async {
  await _deleteDatabaseFiles();
  if (signOut) {
    await const FlutterSecureStorage().deleteAll();
  }
}

Future<void> _deleteDatabaseFiles() async {
  final directory = await getApplicationDocumentsDirectory();

  // drift_flutter stores the database in the documents directory. WAL mode
  // leaves `-wal` and `-shm` sidecar files next to it.
  for (final suffix in const ['', '-wal', '-shm']) {
    final file = File(
      '${directory.path}${Platform.pathSeparator}'
      '${AppDatabase.databaseName}.sqlite$suffix',
    );
    if (await file.exists()) {
      await file.delete();
    }
  }
}
