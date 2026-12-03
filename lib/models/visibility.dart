/// Who is allowed to see a piece of shared content.
enum ContentVisibility {
  private,
  friends,
  everyone;

  String get value => switch (this) {
    ContentVisibility.private => 'private',
    ContentVisibility.friends => 'friends',
    ContentVisibility.everyone => 'everyone',
  };

  String get label => switch (this) {
    ContentVisibility.private => 'Only me',
    ContentVisibility.friends => 'Friends',
    ContentVisibility.everyone => 'Everyone',
  };

  static ContentVisibility fromValue(Object? value) => switch (value) {
    'friends' => ContentVisibility.friends,
    'everyone' => ContentVisibility.everyone,
    _ => ContentVisibility.private,
  };

  static ContentVisibility fromJson(Object? value) => fromValue(value);

  String toJson() => value;
}

bool visibilityAllows({
  required ContentVisibility visibility,
  required bool isOwner,
  required bool isFriend,
}) {
  if (isOwner) return true;
  return switch (visibility) {
    ContentVisibility.private => false,
    ContentVisibility.friends => isFriend,
    ContentVisibility.everyone => true,
  };
}
