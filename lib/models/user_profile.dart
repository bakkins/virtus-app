import 'dart:convert';

import 'package:virtus_app/models/visibility.dart';

class UserProfile {
  const UserProfile({
    this.displayName = '',
    this.bio = '',
    this.avatarUrl,
    this.username,
    this.prsVisibility = ContentVisibility.private,
    this.workoutsVisibility = ContentVisibility.private,
    this.discoverable = true,
    this.updatedAt,
  });

  static const empty = UserProfile();

  final String displayName;
  final String bio;
  final String? avatarUrl;
  final String? username;
  final ContentVisibility prsVisibility;
  final ContentVisibility workoutsVisibility;
  final bool discoverable;
  final DateTime? updatedAt;

  bool get isEmpty =>
      displayName.trim().isEmpty &&
      bio.trim().isEmpty &&
      avatarUrl == null &&
      username == null;

  String get initials {
    final name = displayName.trim();
    if (name.isEmpty) {
      final handle = username?.trim() ?? '';
      return handle.isEmpty ? '?' : handle.substring(0, 1).toUpperCase();
    }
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
    Object? username = _sentinel,
    ContentVisibility? prsVisibility,
    ContentVisibility? workoutsVisibility,
    bool? discoverable,
    DateTime? updatedAt,
  }) => UserProfile(
    displayName: displayName ?? this.displayName,
    bio: bio ?? this.bio,
    avatarUrl: identical(avatarUrl, _sentinel)
        ? this.avatarUrl
        : avatarUrl as String?,
    username: identical(username, _sentinel)
        ? this.username
        : username as String?,
    prsVisibility: prsVisibility ?? this.prsVisibility,
    workoutsVisibility: workoutsVisibility ?? this.workoutsVisibility,
    discoverable: discoverable ?? this.discoverable,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, dynamic> toJson() => {
    'displayName': displayName,
    'bio': bio,
    'avatarUrl': avatarUrl,
    'username': username,
    'prsVisibility': prsVisibility.value,
    'workoutsVisibility': workoutsVisibility.value,
    'discoverable': discoverable,
    'updatedAt': updatedAt?.toUtc().toIso8601String(),
  };

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
    displayName: json['displayName'] as String? ?? '',
    bio: json['bio'] as String? ?? '',
    avatarUrl: json['avatarUrl'] as String?,
    username: json['username'] as String?,
    prsVisibility: ContentVisibility.fromValue(json['prsVisibility']),
    workoutsVisibility: ContentVisibility.fromValue(
      json['workoutsVisibility'],
    ),
    discoverable: json['discoverable'] as bool? ?? true,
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
