import 'package:flutter/material.dart';

import 'app_tokens.dart';

extension AppThemeContext on BuildContext {
  AppTokens get appTokens =>
      Theme.of(this).extension<AppTokens>() ?? const AppTokens();
}
