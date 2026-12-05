import 'package:flutter/material.dart';
import 'package:virtus_app/theme/theme_extensions.dart';
import 'package:virtus_app/widgets/common/section_title.dart';

class SettingsAppearanceSection extends StatelessWidget {
  const SettingsAppearanceSection({
    super.key,
    required this.themeMode,
    required this.onThemeModeChanged,
  });

  final ThemeMode themeMode;
  final Future<void> Function(ThemeMode) onThemeModeChanged;

  String _label(ThemeMode mode) => switch (mode) {
    ThemeMode.system => 'System',
    ThemeMode.light => 'Light',
    ThemeMode.dark => 'Dark',
  };

  IconData _icon(ThemeMode mode) => switch (mode) {
    ThemeMode.system => Icons.brightness_auto,
    ThemeMode.light => Icons.light_mode,
    ThemeMode.dark => Icons.dark_mode,
  };

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTokens;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Appearance', style: SectionTitleStyle.compact),
        SizedBox(height: tokens.spacing.sm),
        RadioGroup<ThemeMode>(
          key: const Key('theme-mode-selector'),
          groupValue: themeMode,
          onChanged: (mode) {
            if (mode != null) onThemeModeChanged(mode);
          },
          child: Column(
            children: [
              for (final mode in ThemeMode.values)
                RadioListTile<ThemeMode>(
                  key: Key('theme-mode-${mode.name}'),
                  value: mode,
                  title: Text(_label(mode)),
                  secondary: Icon(_icon(mode)),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
