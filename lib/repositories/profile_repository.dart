import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:virtus_app/data/database.dart';
import 'package:virtus_app/data/local_account.dart';
import 'package:virtus_app/data/local_owner.dart';
import 'package:virtus_app/models/user_profile.dart';
import 'package:virtus_app/models/visibility.dart';
import 'package:virtus_app/utils/username.dart';

class ProfileFailure implements Exception {
  const ProfileFailure(this.message);

  final String message;

  @override
  String toString() => 'ProfileFailure: $message';
}

abstract class ProfileRepository {
  bool get isAvailable;

  Future<UserProfile> load();

  Future<void> save(UserProfile profile);

  Future<UserProfile> syncFromRemote();

  Future<String?> uploadAvatar(Uint8List bytes, {required String extension});
}

class LocalProfileRepository implements ProfileRepository {
  LocalProfileRepository(this._db, {this.account});

  final AppDatabase _db;
  final LocalAccountScope? account;

  String get _owner => account?.ownerId ?? localOwnerId;

  String get _key => 'user_profile:$_owner';

  @override
  bool get isAvailable => false;

  @override
  Future<UserProfile> load() async {
    final row = await (_db.select(
      _db.appSettings,
    )..where((t) => t.key.equals(_key))).getSingleOrNull();
    return UserProfile.deserialize(row?.value ?? '');
  }

  @override
  Future<void> save(UserProfile profile) async {
    await _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: _key, value: profile.serialize()),
        );
  }

  @override
  Future<UserProfile> syncFromRemote() => load();

  @override
  Future<String?> uploadAvatar(Uint8List bytes, {required String extension}) {
    throw const ProfileFailure('Sign in to upload a profile photo.');
  }
}

class NoopProfileRepository implements ProfileRepository {
  const NoopProfileRepository();

  @override
  bool get isAvailable => false;

  @override
  Future<UserProfile> load() async => UserProfile.empty;

  @override
  Future<void> save(UserProfile profile) async {}

  @override
  Future<UserProfile> syncFromRemote() async => UserProfile.empty;

  @override
  Future<String?> uploadAvatar(Uint8List bytes, {required String extension}) {
    throw const ProfileFailure('Profile photos are not available.');
  }
}

class SupabaseProfileRepository implements ProfileRepository {
  SupabaseProfileRepository({required this.local, SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final ProfileRepository local;
  final SupabaseClient _client;

  static const _bucket = 'avatars';

  @override
  bool get isAvailable => _client.auth.currentUser != null;

  @override
  Future<UserProfile> load() => local.load();

  @override
  Future<void> save(UserProfile profile) async {
    final updated = profile.copyWith(updatedAt: DateTime.now().toUtc());
    await local.save(updated);
    if (!isAvailable) return;

    final user = _client.auth.currentUser!;
    await _client.from('profiles').upsert({
      'id': user.id,
      'display_name': updated.displayName,
      'bio': updated.bio,
      'avatar_url': updated.avatarUrl,
      'username': updated.username,
      'prs_visibility': updated.prsVisibility.value,
      'workouts_visibility': updated.workoutsVisibility.value,
      'discoverable': updated.discoverable,
      'updated_at': updated.updatedAt!.toUtc().toIso8601String(),
    }, onConflict: 'id');
  }

  @override
  Future<UserProfile> syncFromRemote() async {
    final user = _client.auth.currentUser;
    if (user == null) return local.load();

    final localProfile = await local.load();
    final rows = await _client.from('profiles').select().eq('id', user.id);
    if (rows.isEmpty) {
      if (!localProfile.isEmpty) await save(localProfile);
      return local.load();
    }

    final remote = _parseProfile(Map<String, dynamic>.from(rows.first as Map));
    final remoteUpdated = remote.updatedAt;
    final localUpdated = localProfile.updatedAt;

    if (localUpdated == null ||
        (remoteUpdated != null &&
            remoteUpdated.toUtc().isAfter(localUpdated.toUtc()))) {
      await local.save(remote);
      return remote;
    }

    await save(localProfile);
    return local.load();
  }

  @override
  Future<String?> uploadAvatar(
    Uint8List bytes, {
    required String extension,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const ProfileFailure('Sign in to upload a profile photo.');
    }

    final path = '${user.id}/avatar.$extension';
    await _client.storage
        .from(_bucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(
            upsert: true,
            contentType: switch (extension) {
              'png' => 'image/png',
              'webp' => 'image/webp',
              _ => 'image/jpeg',
            },
          ),
        );
    return _client.storage.from(_bucket).getPublicUrl(path);
  }

  Future<void> deleteAvatar(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    final segments = uri.pathSegments;
    final index = segments.indexOf(_bucket);
    if (index == -1 || index + 1 >= segments.length) return;
    final path = segments.skip(index + 1).join('/');
    await _client.storage.from(_bucket).remove([path]);
  }

  UserProfile _parseProfile(Map<String, dynamic> row) => UserProfile(
    displayName: row['display_name'] as String? ?? '',
    bio: row['bio'] as String? ?? '',
    avatarUrl: row['avatar_url'] as String?,
    username: row['username'] as String?,
    prsVisibility: ContentVisibility.fromValue(row['prs_visibility']),
    workoutsVisibility: ContentVisibility.fromValue(row['workouts_visibility']),
    discoverable: row['discoverable'] as bool? ?? true,
    updatedAt: _parseDate(row['updated_at']),
  );

  DateTime? _parseDate(Object? value) {
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}

String profileErrorMessage(Object error) {
  if (error is ProfileFailure) return error.message;

  final message = error.toString().toLowerCase();
  if (message.contains('profiles_username_unique') ||
      (message.contains('duplicate key') && message.contains('username')) ||
      (message.contains('unique constraint') && message.contains('username'))) {
    return 'That username is already taken.';
  }
  if (message.contains('profiles_username_format') ||
      (message.contains('check constraint') && message.contains('username'))) {
    return usernameFormatHint;
  }
  if (message.contains('failed host lookup') ||
      message.contains('connection failed') ||
      message.contains('network') ||
      message.contains('socket')) {
    return 'Cannot reach the server. Check your connection and Supabase config.';
  }
  return 'Could not save your profile. Please try again.';
}
