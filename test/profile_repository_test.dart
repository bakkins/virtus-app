import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/data/database.dart' as db;
import 'package:virtus_app/models/user_profile.dart';
import 'package:virtus_app/repositories/profile_repository.dart';

void main() {
  test('empty profile has no content and question mark initials', () {
    expect(UserProfile.empty.isEmpty, isTrue);
    expect(UserProfile.empty.initials, '?');
  });

  test('profile initials come from first and last name', () {
    final profile = UserProfile(displayName: 'John Doe');
    expect(profile.initials, 'JD');
    expect(
      UserProfile(displayName: 'Cher').initials,
      'C',
    );
  });

  test('profile serializes and deserializes with all fields', () {
    final updated = DateTime(2026, 12, 1, 10, 30);
    final profile = UserProfile(
      displayName: 'John Doe',
      bio: 'Lifts things',
      avatarUrl: 'https://example.com/avatar.jpg',
      updatedAt: updated,
    );

    final restored = UserProfile.deserialize(profile.serialize());

    expect(restored.displayName, 'John Doe');
    expect(restored.bio, 'Lifts things');
    expect(restored.avatarUrl, 'https://example.com/avatar.jpg');
    expect(restored.updatedAt, updated.toUtc());
  });

  test('invalid stored profile falls back to empty', () {
    expect(UserProfile.deserialize('not json').isEmpty, isTrue);
    expect(UserProfile.deserialize('').isEmpty, isTrue);
  });

  test('copyWith can clear the avatar url', () {
    final profile = UserProfile(
      displayName: 'Jane',
      avatarUrl: 'https://example.com/avatar.jpg',
    );

    final cleared = profile.copyWith(avatarUrl: null);

    expect(cleared.avatarUrl, isNull);
    expect(cleared.displayName, 'Jane');
  });

  test('local profile repository persists profile', () async {
    final database = db.AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = LocalProfileRepository(database);

    expect(await repository.load(), UserProfile.empty);
    expect(repository.isAvailable, isFalse);

    final profile = UserProfile(
      displayName: 'Local User',
      bio: 'No account needed',
      updatedAt: DateTime(2026, 12, 1, 9),
    );
    await repository.save(profile);

    final loaded = await repository.load();
    expect(loaded.displayName, 'Local User');
    expect(loaded.bio, 'No account needed');
    expect(loaded.updatedAt, profile.updatedAt?.toUtc());
  });

  test('local profile repository cannot upload photos', () {
    final repository = LocalProfileRepository(
      db.AppDatabase(NativeDatabase.memory()),
    );

    expect(
      () => repository.uploadAvatar(
        Uint8List.fromList([1, 2, 3]),
        extension: 'jpg',
      ),
      throwsA(
        isA<ProfileFailure>().having(
          (error) => error.message,
          'message',
          'Sign in to upload a profile photo.',
        ),
      ),
    );
  });

  test('profile errors map to friendly messages', () {
    expect(
      profileErrorMessage(const ProfileFailure('Custom profile problem')),
      'Custom profile problem',
    );
    expect(
      profileErrorMessage(Exception('Failed host lookup: supabase')),
      'Cannot reach the server. Check your connection and Supabase config.',
    );
    expect(
      profileErrorMessage(Exception('something else')),
      'Could not save your profile. Please try again.',
    );
  });
}
