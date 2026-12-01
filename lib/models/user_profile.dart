import 'dart:convert';

class UserProfile {
  const UserProfile({
    this.displayName = '',
    this.bio = '',
    this.avatarUrl,
    this.updatedAt,
  });

  static const empty = UserProfile();

  final String displayName;
  final String bio;
  final String? avatarUrl;
  final DateTime? updatedAt;

  bool get isEmpty =>
      displayName.trim().isEmpty && bio.trim().isEmpty && avatarUrl == null;

  String get initials {
    final name = displayName.trim();
    if (name.isEmpty) return '?';
    final parts = name.split(RegExp(r'\s+'));
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  static const Object _sentinel = Object();

  UserProfile copyWith({
    String? displayName,
    String? bio,
    Object? avatarUrl = _sentinel,
    DateTime? updatedAt,
  }) => UserProfile(
    displayName: displayName ?? this.displayName,
    bio: bio ?? this.bio,
    avatarUrl: identical(avatarUrl, _sentinel)
        ? this.avatarUrl
        : avatarUrl as String?,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, dynamic> toJson() => {
    'displayName': displayName,
    'bio': bio,
    'avatarUrl': avatarUrl,
    'updatedAt': updatedAt?.toUtc().toIso8601String(),
  };

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
    displayName: json['displayName'] as String? ?? '',
    bio: json['bio'] as String? ?? '',
    avatarUrl: json['avatarUrl'] as String?,
    updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? ''),
  );

  String serialize() => jsonEncode(toJson());

  factory UserProfile.deserialize(String value) {
    if (value.isEmpty) return UserProfile.empty;
    try {
      return UserProfile.fromJson(jsonDecode(value) as Map<String, dynamic>);
    } on Object {
      return UserProfile.empty;
    }
  }
}
