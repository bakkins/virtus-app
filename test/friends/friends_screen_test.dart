import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/models/auth_user.dart';
import 'package:virtus_app/models/friendship.dart';
import '../support/fakes/fake_auth_repository.dart';
import '../support/fakes/fake_friends_repository.dart';
import '../support/fakes/fake_profile_repository.dart';
import '../support/test_app.dart';

void main() {
  testWidgets('profile friends button opens the friends screen', (
    tester,
  ) async {
    final auth = FakeAuthRepository(
      user: const AuthUser(id: 'user-1', email: 'profile@example.com'),
    );
    addTearDown(auth.dispose);
    await pumpApp(
      tester,
      authRepository: auth,
      profileRepository: FakeProfileRepository(),
      friendsRepository: FakeFriendsRepository(),
    );

    await tester.tap(find.byKey(const Key('profile-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-friends-button')));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Friends'), findsOneWidget);
    expect(find.byKey(const Key('friend-search-field')), findsOneWidget);
    expect(find.text('No friends yet'), findsOneWidget);
  });

  testWidgets('friends screen accepts an incoming request', (tester) async {
    final auth = FakeAuthRepository(
      user: const AuthUser(id: 'user-1', email: 'friends@example.com'),
    );
    addTearDown(auth.dispose);
    final friends = FakeFriendsRepository(
      requests: const [
        FriendUser(
          id: 'user-2',
          displayName: 'Jane Roe',
          username: 'jane',
          status: FriendshipStatus.pending,
          incoming: true,
          friendshipId: 'friendship-1',
        ),
      ],
    );
    await pumpApp(tester, authRepository: auth, friendsRepository: friends);

    await tester.tap(find.byKey(const Key('profile-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-friends-button')));
    await tester.pumpAndSettle();

    expect(find.text('@jane'), findsOneWidget);
    await tester.tap(find.byKey(const Key('friend-accept-friendship-1')));
    await tester.pumpAndSettle();

    expect(friends.acceptCount, 1);
    expect(friends.lastActionId, 'friendship-1');
  });

  testWidgets('friends screen searches and sends a request', (tester) async {
    final auth = FakeAuthRepository(
      user: const AuthUser(id: 'user-1', email: 'friends@example.com'),
    );
    addTearDown(auth.dispose);
    final friends = FakeFriendsRepository(
      searchResults: const [
        FriendUser(id: 'user-2', displayName: 'Jane Roe', username: 'jane'),
      ],
    );
    await pumpApp(tester, authRepository: auth, friendsRepository: friends);

    await tester.tap(find.byKey(const Key('profile-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-friends-button')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('friend-search-field')),
      'jane',
    );
    await tester.tap(find.byKey(const Key('friend-search-button')));
    await tester.pumpAndSettle();

    expect(friends.lastQuery, 'jane');
    expect(find.text('@jane'), findsOneWidget);

    await tester.tap(find.byKey(const Key('friend-add-user-2')));
    await tester.pumpAndSettle();

    expect(friends.sendCount, 1);
    expect(friends.lastSentUserId, 'user-2');
  });

  testWidgets('friends screen removes a friend', (tester) async {
    final auth = FakeAuthRepository(
      user: const AuthUser(id: 'user-1', email: 'friends@example.com'),
    );
    addTearDown(auth.dispose);
    final friends = FakeFriendsRepository(
      friends: const [
        FriendUser(
          id: 'user-2',
          displayName: 'Jane Roe',
          username: 'jane',
          status: FriendshipStatus.accepted,
          friendshipId: 'friendship-2',
        ),
      ],
    );
    await pumpApp(tester, authRepository: auth, friendsRepository: friends);

    await tester.tap(find.byKey(const Key('profile-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-friends-button')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('friend-remove-friendship-2')));
    await tester.pumpAndSettle();

    expect(friends.removeCount, 1);
    expect(find.text('No friends yet'), findsOneWidget);
  });

  testWidgets('friends tab opens the friends list', (tester) async {
    final auth = FakeAuthRepository(
      user: const AuthUser(id: 'user-1', email: 'friends@example.com'),
    );
    addTearDown(auth.dispose);
    await pumpApp(tester, authRepository: auth);

    await openSection(tester, 'friends');
    await tester.tap(find.byKey(const Key('friends-tab-list')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('friend-search-field')), findsOneWidget);
  });
}
