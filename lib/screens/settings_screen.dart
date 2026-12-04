import 'package:flutter/material.dart';
import 'package:virtus_app/models/weekly_goals.dart';
import 'package:virtus_app/repositories/activity_repository.dart';
import 'package:virtus_app/repositories/auth_repository.dart';
import 'package:virtus_app/repositories/friends_repository.dart';
import 'package:virtus_app/repositories/profile_content_repository.dart';
import 'package:virtus_app/repositories/routine_repository.dart';
import 'package:virtus_app/repositories/settings_repository.dart';
import 'package:virtus_app/repositories/sync_repository.dart';
import 'package:virtus_app/screens/activity_feed_screen.dart';
import 'package:virtus_app/screens/friends_screen.dart';
import 'package:virtus_app/theme/theme_extensions.dart';
import 'package:virtus_app/widgets/account_section.dart';
import 'package:virtus_app/widgets/common/section_title.dart';
import 'package:virtus_app/widgets/sync_section.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.repository,
    required this.authRepository,
    this.syncRepository = const NoopSyncRepository(),
    this.friendsRepository = const NoopFriendsRepository(),
    this.profileContentRepository = const NoopProfileContentRepository(),
    this.activityRepository = const NoopActivityRepository(),
    this.routineRepository,
    this.onSignedUp,
    required this.onGoalsSaved,
    required this.themeMode,
    required this.onThemeModeChanged,
  });

  final SettingsRepository repository;
  final AuthRepository authRepository;
  final SyncRepository syncRepository;
  final FriendsRepository friendsRepository;
  final ProfileContentRepository profileContentRepository;
  final ActivityRepository activityRepository;
  final RoutineRepository? routineRepository;
  final VoidCallback? onSignedUp;
  final VoidCallback onGoalsSaved;
  final ThemeMode themeMode;
  final Future<void> Function(ThemeMode) onThemeModeChanged;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final TextEditingController _workoutsController = TextEditingController();

  @override
  void initState() {
    super.initState();
    widget.repository.loadGoals().then((goals) {
      if (!mounted) return;
      setState(() {
        _workoutsController.text = goals.workouts.toString();
      });
    });
  }

  @override
  void dispose() {
    _workoutsController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final workouts = int.tryParse(_workoutsController.text.trim());

    if (workouts == null || workouts <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a positive workouts goal')),
      );
      return;
    }

    await widget.repository.saveGoals(WeeklyGoals(workouts: workouts));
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

  Future<void> _openFriends() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FriendsScreen(
          repository: widget.friendsRepository,
          profileContentRepository: widget.profileContentRepository,
          routineRepository: widget.routineRepository,
        ),
      ),
    );
  }

  Future<void> _openActivity() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ActivityFeedScreen(
          repository: widget.activityRepository,
          profileContentRepository: widget.profileContentRepository,
          routineRepository: widget.routineRepository,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTokens;

    return ListView(
      key: const Key('settings-list'),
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
        const SectionTitle('Account', style: SectionTitleStyle.compact),
        SizedBox(height: tokens.spacing.sm),
        AccountSection(
          repository: widget.authRepository,
          onSignedUp: widget.onSignedUp,
        ),
        SizedBox(height: tokens.spacing.md),
        SyncSection(
          authRepository: widget.authRepository,
          syncRepository: widget.syncRepository,
        ),
        SizedBox(height: tokens.spacing.lg),
        const SectionTitle('Social', style: SectionTitleStyle.compact),
        SizedBox(height: tokens.spacing.sm),
        ListTile(
          key: const Key('settings-activity-button'),
          leading: const Icon(Icons.dynamic_feed_outlined),
          title: const Text('Activity'),
          subtitle: const Text('Recent workouts and PRs from friends'),
          trailing: const Icon(Icons.chevron_right),
          onTap: _openActivity,
        ),
        ListTile(
          key: const Key('settings-friends-button'),
          leading: const Icon(Icons.people_outline),
          title: const Text('Friends'),
          subtitle: const Text('Search, request and manage friends'),
          trailing: const Icon(Icons.chevron_right),
          onTap: _openFriends,
        ),
      ],
    );
  }
}
