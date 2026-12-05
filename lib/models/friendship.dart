enum FriendshipStatus { pending, accepted }

extension FriendshipStatusX on FriendshipStatus {
  String get value => switch (this) {
    FriendshipStatus.pending => 'pending',
    FriendshipStatus.accepted => 'accepted',
  };

  static FriendshipStatus fromValue(Object? value) => switch (value) {
    'accepted' => FriendshipStatus.accepted,
    _ => FriendshipStatus.pending,
  };
}

/// Another user as shown in the friends list or in search results.
class FriendUser {
  const FriendUser({
    required this.id,
    this.displayName = '',
    this.username,
    this.avatarUrl,
    this.email,
    this.status,
    this.incoming = false,
    this.friendshipId,
  });

  final String id;
  final String displayName;
  final String? username;
  final String? avatarUrl;
  final String? email;
  final FriendshipStatus? status;
  final bool incoming;
  final String? friendshipId;

  factory FriendUser.fromProfileRow(Map<String, dynamic> row) => FriendUser(
    id: row['id'] as String,
    displayName: row['display_name'] as String? ?? '',
    username: row['username'] as String?,
    avatarUrl: row['avatar_url'] as String?,
  );

  String get handle =>
      username == null || username!.isEmpty ? displayName : '@$username';

  String get initials {
    final name = displayName.trim();
    if (name.isEmpty) {
      final handle = username ?? '';
      return handle.isEmpty ? '?' : handle.substring(0, 1).toUpperCase();
    }
    final parts = name.split(RegExp(r'\s+'));
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  FriendUser copyWith({
    String? displayName,
    Object? username = _sentinel,
    Object? avatarUrl = _sentinel,
    FriendshipStatus? status,
    bool? incoming,
    Object? friendshipId = _sentinel,
  }) => FriendUser(
    id: id,
    displayName: displayName ?? this.displayName,
    username: identical(username, _sentinel)
        ? this.username
        : username as String?,
    avatarUrl: identical(avatarUrl, _sentinel)
        ? this.avatarUrl
        : avatarUrl as String?,
    email: email,
    status: status ?? this.status,
    incoming: incoming ?? this.incoming,
    friendshipId: identical(friendshipId, _sentinel)
        ? this.friendshipId
        : friendshipId as String?,
  );

  static const Object _sentinel = Object();
}
