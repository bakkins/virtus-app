final RegExp _usernamePattern = RegExp(r'^[A-Za-z][A-Za-z0-9_]{2,19}$');

const String usernameFormatHint =
    'Use 3-20 letters, numbers or underscores, starting with a letter.';

String? normalizeUsername(String? value) {
  final trimmed = value?.trim() ?? '';
  return trimmed.isEmpty ? null : trimmed;
}

String? validateUsername(String? value) {
  final username = normalizeUsername(value);
  if (username == null) return null;
  return _usernamePattern.hasMatch(username) ? null : usernameFormatHint;
}
