import 'dart:typed_data';

import 'package:virtus_app/models/user_profile.dart';
import 'package:virtus_app/repositories/profile_repository.dart';

class FakeProfileRepository implements ProfileRepository {
  FakeProfileRepository({
    this.available = true,
    UserProfile? profile,
    this.uploadedUrl = 'https://example.com/avatar.jpg',
  }) : _profile = profile ?? UserProfile.empty;

  bool available;
  UserProfile _profile;
  String uploadedUrl;
  int saveCount = 0;
  int syncCount = 0;
  UserProfile? lastSaved;

  @override
  bool get isAvailable => available;

  @override
  Future<UserProfile> load() async => _profile;

  @override
  Future<void> save(UserProfile profile) async {
    saveCount++;
    lastSaved = profile;
    _profile = profile;
  }

  @override
  Future<UserProfile> syncFromRemote() async {
    syncCount++;
    return _profile;
  }

  @override
  Future<String?> uploadAvatar(
    Uint8List bytes, {
    required String extension,
  }) async {
    return uploadedUrl;
  }
}
