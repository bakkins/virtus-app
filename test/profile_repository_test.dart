import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/data/database.dart' as db;
import 'package:virtus_app/models/user_profile.dart';
import 'package:virtus_app/models/visibility.dart';
import 'package:virtus_app/repositories/profile_repository.dart';
import 'package:virtus_app/utils/username.dart';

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

  test('profile serializes username and visibility settings', () {
    final profile = UserProfile(
      displayName: 'John Doe',
      username: 'John_D',
      prsVisibility: ContentVisibility.friends,
      workoutsVisibility: ContentVisibility.everyone,
      discoverable: false,
    );

    final restored = UserProfile.deserialize(profile.serialize());

    expect(restored.username, 'John_D');
    expect(restored.prsVisibility, ContentVisibility.friends);
    expect(restored.workoutsVisibility, ContentVisibility.everyone);
    expect(restored.discoverable, isFalse);
  });

  test('old stored profiles fall back to private sharing settings', () {
    final restored = UserProfile.deserialize(
      '{"displayName":"Old User","bio":"","avatarUrl":null}',
    );

    expect(restored.username, isNull);
    expect(restored.prsVisibility, ContentVisibility.private);
    expect(restored.workoutsVisibility, ContentVisibility.private);
    expect(restored.discoverable, isTrue);
  });

  test('username initials are used when display name is empty', () {
    expect(UserProfile(username: 'lauris').initials, 'L');
  });

  test('username validation allows upper and lower case', () {
    expect(validateUsername('Lauris'), isNull);
    expect(validateUsername('lauris_99'), isNull);
    expect(validateUsername(null), isNull);
    expect(validateUsername(''), isNull);
    expect(validateUsername('ab'), usernameFormatHint);
    expect(validateUsername('1lauris'), usernameFormatHint);
    expect(validateUsername('lauris!'), usernameFormatHint);
    expect(validateUsername('a' * 21), usernameFormatHint);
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

  test('duplicate username errors map to a friendly message', () {
    expect(
      profileErrorMessage(
        Exception(
          'duplicate key value violates unique constraint '
          '"profiles_username_unique"',
        ),
      ),
      'That username is already taken.',
    );
  });

  test('invalid username constraint maps to the format hint', () {
    expect(
      profileErrorMessage(
        Exception(
          'new row violates check constraint "profiles_username_format"',
        ),
      ),
      usernameFormatHint,
    );
  });
}
