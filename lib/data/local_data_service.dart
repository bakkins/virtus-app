import 'package:virtus_app/data/database.dart';
import 'package:virtus_app/data/local_account.dart';

class LocalDataService {
  const LocalDataService({required this.database, required this.account});

  final AppDatabase database;
  final LocalAccountScope account;

  String get ownerId => account.ownerId;

  Future<void> deleteCurrentOwnerData() => database.deleteOwnerData(ownerId);

  Future<void> deleteOwnerData(String ownerId) =>
      database.deleteOwnerData(ownerId);
}
