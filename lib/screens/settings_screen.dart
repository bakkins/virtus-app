import 'package:flutter/material.dart';
import 'package:virtus_app/models/weekly_goals.dart';
import 'package:virtus_app/repositories/settings_repository.dart';
import 'package:virtus_app/theme/theme_extensions.dart';
import 'package:virtus_app/widgets/common/section_title.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.repository,
    required this.onGoalsSaved,
    required this.themeMode,
    required this.onThemeModeChanged,
  });

  final SettingsRepository repository;
  final VoidCallback onGoalsSaved;
  final ThemeMode themeMode;
  final Future<void> Function(ThemeMode) onThemeModeChanged;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final TextEditingController _workoutsController = TextEditingController();
  final TextEditingController _volumeController = TextEditingController();

  @override
  void initState() {
    super.initState();
    widget.repository.loadGoals().then((goals) {
      if (!mounted) return;
      setState(() {
        _workoutsController.text = goals.workouts.toString();
        _volumeController.text = goals.volume?.toString() ?? '';
      });
    });
  }

  @override
  void dispose() {
    _workoutsController.dispose();
    _volumeController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final workouts = int.tryParse(_workoutsController.text.trim());
    final volumeText = _volumeController.text.trim();
    final volume = volumeText.isEmpty ? null : double.tryParse(volumeText);

    if (workouts == null ||
        workouts <= 0 ||
        (volumeText.isNotEmpty && (volume == null || volume <= 0))) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter positive goal values')),
      );
      return;
    }

    await widget.repository.saveGoals(
      WeeklyGoals(workouts: workouts, volume: volume),
    );
    if (!mounted) return;

    widget.onGoalsSaved();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Weekly goals saved')));
  }

  String _themeModeLabel(ThemeMode mode) => switch (mode) {
    ThemeMode.system => 'System',
    ThemeMode.light => 'Light',
    ThemeMode.dark => 'Dark',
  };

  IconData _themeModeIcon(ThemeMode mode) => switch (mode) {
    ThemeMode.system => Icons.brightness_auto,
    ThemeMode.light => Icons.light_mode,
    ThemeMode.dark => Icons.dark_mode,
  };

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTokens;

    return ListView(
      padding: tokens.screenPadding,
      children: [
        const SectionTitle('Weekly goals', style: SectionTitleStyle.compact),
        SizedBox(height: tokens.spacing.sm),
        TextField(
          key: const Key('workouts-goal-field'),
          controller: _workoutsController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Completed workouts per week',
            border: OutlineInputBorder(),
          ),
        ),
        SizedBox(height: tokens.spacing.md),
        TextField(
          key: const Key('volume-goal-field'),
          controller: _volumeController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Volume per week (kg, optional)',
            border: OutlineInputBorder(),
          ),
        ),
        SizedBox(height: tokens.spacing.md),
        FilledButton.icon(
          key: const Key('save-goals-button'),
          icon: const Icon(Icons.save),
          label: const Text('Save goals'),
          onPressed: _save,
        ),
        SizedBox(height: tokens.spacing.lg),
        const SectionTitle('Appearance', style: SectionTitleStyle.compact),
        SizedBox(height: tokens.spacing.sm),
        RadioGroup<ThemeMode>(
          key: const Key('theme-mode-selector'),
          groupValue: widget.themeMode,
          onChanged: (mode) {
            if (mode != null) widget.onThemeModeChanged(mode);
          },
          child: Column(
            children: [
              for (final mode in ThemeMode.values)
                RadioListTile<ThemeMode>(
                  key: Key('theme-mode-${mode.name}'),
                  value: mode,
                  title: Text(_themeModeLabel(mode)),
                  secondary: Icon(_themeModeIcon(mode)),
                ),
            ],
          ),
        ),
        SizedBox(height: tokens.spacing.lg),
        const SectionTitle('App', style: SectionTitleStyle.compact),
        SizedBox(height: tokens.spacing.sm),
        const ListTile(
          leading: Icon(Icons.storage),
          title: Text('Storage'),
          subtitle: Text('Local SQLite database'),
        ),
        const ListTile(
          leading: Icon(Icons.info_outline),
          title: Text('Version'),
          subtitle: Text('0.1.0'),
        ),
        SizedBox(height: tokens.spacing.lg),
        const SectionTitle('Coming soon', style: SectionTitleStyle.compact),
        SizedBox(height: tokens.spacing.sm),
        const ListTile(
          leading: Icon(Icons.person_outline),
          title: Text('Account'),
          subtitle: Text('Not available offline'),
          enabled: false,
        ),
        const ListTile(
          leading: Icon(Icons.cloud_off),
          title: Text('Sync'),
          subtitle: Text('Not available offline'),
          enabled: false,
        ),
        const ListTile(
          leading: Icon(Icons.people_outline),
          title: Text('Friends'),
          subtitle: Text('Not available offline'),
          enabled: false,
        ),
      ],
    );
  }
}
