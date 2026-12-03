import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:virtus_app/models/friendship.dart';

class FriendsFailure implements Exception {
  const FriendsFailure(this.message);

  final String message;

  @override
  String toString() => 'FriendsFailure: $message';
}

abstract class FriendsRepository {
  bool get isAvailable;

  Future<List<FriendUser>> loadFriends();

  Future<List<FriendUser>> loadRequests();

  Future<List<FriendUser>> searchUsers(String query);

  Future<void> sendRequest(String userId);

  Future<void> acceptRequest(String friendshipId);

  Future<void> declineRequest(String friendshipId);

  Future<void> cancelRequest(String friendshipId);

  Future<void> removeFriend(String friendshipId);
}

class NoopFriendsRepository implements FriendsRepository {
  const NoopFriendsRepository();

  @override
  bool get isAvailable => false;

  @override
  Future<List<FriendUser>> loadFriends() async => const [];

  @override
  Future<List<FriendUser>> loadRequests() async => const [];

  @override
  Future<List<FriendUser>> searchUsers(String query) async => const [];

  @override
  Future<void> sendRequest(String userId) {
    throw const FriendsFailure('Sign in to add friends.');
  }

  @override
  Future<void> acceptRequest(String friendshipId) {
    throw const FriendsFailure('Sign in to add friends.');
  }

  @override
  Future<void> declineRequest(String friendshipId) {
    throw const FriendsFailure('Sign in to add friends.');
  }

  @override
  Future<void> cancelRequest(String friendshipId) {
    throw const FriendsFailure('Sign in to add friends.');
  }

  @override
  Future<void> removeFriend(String friendshipId) {
    throw const FriendsFailure('Sign in to add friends.');
  }
}

class SupabaseFriendsRepository implements FriendsRepository {
  SupabaseFriendsRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  @override
  bool get isAvailable => _client.auth.currentUser != null;

  @override
  Future<List<FriendUser>> loadFriends() async {
    final rows = await _loadRelationshipRows(status: 'accepted');
    return _mapRows(rows.where((row) => row['status'] == 'accepted'));
  }

  @override
  Future<List<FriendUser>> loadRequests() async {
    final rows = await _loadRelationshipRows(status: 'pending');
    final users = await _mapRows(rows.where((row) => row['status'] == 'pending'));
    users.sort((a, b) {
      if (a.incoming == b.incoming) return 0;
      return a.incoming ? -1 : 1;
    });
    return users;
  }

  @override
  Future<List<FriendUser>> searchUsers(String query) async {
    final user = _client.auth.currentUser;
    if (user == null) return const [];

    final safe = query.trim().replaceAll(RegExp(r'[%_,()]'), '');
    if (safe.isEmpty) return const [];

    final rows = await _client
        .from('profiles')
        .select('id,display_name,username,avatar_url')
        .neq('id', user.id)
        .eq('discoverable', true)
        .or('username.ilike.%$safe%,display_name.ilike.%$safe%')
        .limit(20);

    final relationships = await _loadRelationshipRows();
    final byOtherId = <String, FriendUser>{};
    for (final friend in await _mapRows(relationships)) {
      byOtherId[friend.id] = friend;
    }

    return rows.map((row) {
      final map = Map<String, dynamic>.from(row as Map);
      final id = map['id'] as String;
      final candidate = _profileToUser(map);
      final relationship = byOtherId[id];
      if (relationship == null || relationship.status == null) {
        return candidate;
      }
      return relationship.copyWith(
        displayName: candidate.displayName,
        username: candidate.username,
        avatarUrl: candidate.avatarUrl,
      );
    }).toList();
  }

  @override
  Future<void> sendRequest(String userId) async {
    final user = _client.auth.currentUser;
    if (user == null) throw const FriendsFailure('Sign in to add friends.');
    if (user.id == userId) {
      throw const FriendsFailure('You cannot add yourself.');
    }

    await _client.from('friendships').insert({
      'requester_id': user.id,
      'addressee_id': userId,
      'status': 'pending',
    });
  }

  @override
  Future<void> acceptRequest(String friendshipId) async {
    await _updateStatus(friendshipId, FriendshipStatus.accepted);
  }

  @override
  Future<void> declineRequest(String friendshipId) async {
    await _deleteRelationship(friendshipId);
  }

  @override
  Future<void> cancelRequest(String friendshipId) async {
    await _deleteRelationship(friendshipId);
  }

  @override
  Future<void> removeFriend(String friendshipId) async {
    await _deleteRelationship(friendshipId);
  }

  Future<void> _updateStatus(
    String friendshipId,
    FriendshipStatus status,
  ) async {
    final user = _client.auth.currentUser;
    if (user == null) throw const FriendsFailure('Sign in to add friends.');

    await _client
        .from('friendships')
        .update({
          'status': status.value,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', friendshipId)
        .eq('addressee_id', user.id);
  }

  Future<void> _deleteRelationship(String friendshipId) async {
    final user = _client.auth.currentUser;
    if (user == null) throw const FriendsFailure('Sign in to add friends.');

    await _client
        .from('friendships')
        .delete()
        .eq('id', friendshipId)
        .or('requester_id.eq.${user.id},addressee_id.eq.${user.id}');
  }

  Future<List<Map<String, dynamic>>> _loadRelationshipRows({
    String? status,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) return const [];

    var query = _client
        .from('friendships')
        .select()
        .or('requester_id.eq.${user.id},addressee_id.eq.${user.id}');
    if (status != null) {
      query = query.eq('status', status);
    }

    final rows = await query.order('created_at', ascending: false);
    return rows.map((row) => Map<String, dynamic>.from(row as Map)).toList();
  }

  Future<List<FriendUser>> _mapRows(Iterable<Map<String, dynamic>> rows) async {
    final user = _client.auth.currentUser;
    if (user == null) return const [];

    final list = rows.toList();
    final otherIds = <String>{};
    for (final row in list) {
      final requester = row['requester_id'] as String;
      final addressee = row['addressee_id'] as String;
      otherIds.add(requester == user.id ? addressee : requester);
    }

    final profiles = await _loadProfiles(otherIds);

    return list.map((row) {
      final requester = row['requester_id'] as String;
      final addressee = row['addressee_id'] as String;
      final otherId = requester == user.id ? addressee : requester;
      final profile =
          profiles[otherId] ?? FriendUser(id: otherId);
      return profile.copyWith(
        status: FriendshipStatusX.fromValue(row['status']),
        incoming: addressee == user.id,
        friendshipId: row['id'] as String,
      );
    }).toList();
  }

  Future<Map<String, FriendUser>> _loadProfiles(Set<String> ids) async {
    if (ids.isEmpty) return const {};

    final rows = await _client
        .from('profiles')
        .select('id,display_name,username,avatar_url')
        .inFilter('id', ids.toList());

    return {
      for (final row in rows)
        (Map<String, dynamic>.from(row as Map)['id'] as String):
            _profileToUser(Map<String, dynamic>.from(row as Map)),
    };
  }

  FriendUser _profileToUser(Map<String, dynamic> row) => FriendUser(
    id: row['id'] as String,
    displayName: row['display_name'] as String? ?? '',
    username: row['username'] as String?,
    avatarUrl: row['avatar_url'] as String?,
  );
}

String friendErrorMessage(Object error) {
  if (error is FriendsFailure) return error.message;

  final message = error.toString().toLowerCase();
  if (message.contains('duplicate key') ||
      message.contains('unique constraint') ||
      message.contains('friendships_pair')) {
    return 'There is already a friend request or friendship with this user.';
  }
  if (message.contains('permission denied') ||
      message.contains('row-level security')) {
    return 'You cannot do that.';
  }
  if (message.contains('failed host lookup') ||
      message.contains('connection failed') ||
      message.contains('network') ||
      message.contains('socket')) {
    return 'Cannot reach the server. Check your connection and Supabase config.';
  }
  return 'Could not update friends. Please try again.';
}
