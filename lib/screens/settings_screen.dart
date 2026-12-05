import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:virtus_app/data/local_data_service.dart';
import 'package:virtus_app/models/weekly_goals.dart';
import 'package:virtus_app/repositories/activity_repository.dart';
import 'package:virtus_app/repositories/auth_repository.dart';
import 'package:virtus_app/repositories/friends_repository.dart';
import 'package:virtus_app/repositories/profile_content_repository.dart';
import 'package:virtus_app/repositories/profile_repository.dart';
import 'package:virtus_app/repositories/routine_repository.dart';
import 'package:virtus_app/repositories/settings_repository.dart';
import 'package:virtus_app/repositories/statistics_repository.dart';
import 'package:virtus_app/repositories/sync_repository.dart';
import 'package:virtus_app/repositories/workout_repository.dart';
import 'package:virtus_app/services/data_export_service.dart';
import 'package:virtus_app/screens/activity_feed_screen.dart';
import 'package:virtus_app/screens/friends_screen.dart';
import 'package:virtus_app/screens/privacy_screen.dart';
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
    this.workoutRepository,
    this.statisticsRepository,
    this.profileRepository,
    this.localDataService,
    this.onSignedUp,
    this.onLocalDataCleared,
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
  final WorkoutRepository? workoutRepository;
  final StatisticsRepository? statisticsRepository;
  final ProfileRepository? profileRepository;
  final LocalDataService? localDataService;
  final VoidCallback? onSignedUp;
  final VoidCallback? onLocalDataCleared;
  final VoidCallback onGoalsSaved;
  final ThemeMode themeMode;
  final Future<void> Function(ThemeMode) onThemeModeChanged;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final TextEditingController _workoutsController = TextEditingController();
  final TextEditingController _bodyweightController = TextEditingController();
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    widget.repository.loadGoals().then((goals) {
      if (!mounted) return;
      setState(() {
        _workoutsController.text = goals.workouts.toString();
      });
    });
    widget.repository.loadBodyweight().then((value) {
      if (!mounted || value == null) return;
      setState(() {
        _bodyweightController.text = value.toStringAsFixed(1);
      });
    });
  }

  @override
  void dispose() {
    _workoutsController.dispose();
    _bodyweightController.dispose();
    super.dispose();
  }

  Future<void> _saveBodyweight() async {
    final value = double.tryParse(_bodyweightController.text.trim());
    if (value == null || value <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a bodyweight greater than zero')),
      );
      return;
    }
    await widget.repository.saveBodyweight(value);
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Bodyweight saved')));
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

  bool get _canExport =>
      widget.workoutRepository != null &&
      widget.routineRepository != null &&
      widget.statisticsRepository != null &&
      widget.profileRepository != null;

  Future<void> _exportData() async {
    if (!_canExport) return;
    setState(() => _exporting = true);
    try {
      final json = await DataExportService(
        workouts: widget.workoutRepository!,
        routines: widget.routineRepository!,
        statistics: widget.statisticsRepository!,
        profile: widget.profileRepository!,
        settings: widget.repository,
      ).buildJson();

      final directory = await getTemporaryDirectory();
      final file = File('${directory.path}/virtus-export.json');
      await file.writeAsString(json);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/json')],
          subject: 'Virtus data export',
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Export ready to share')));
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Could not export data')));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _deleteLocalData() async {
    final service = widget.localDataService;
    if (service == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete local data?'),
        content: const Text(
          'This removes this account\'s workouts, routines, exercises and '
          'records from this device. Cloud data is not affected.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('delete-local-confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete local data'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await service.deleteCurrentOwnerData();
    if (!mounted) return;
    _workoutsController.text = WeeklyGoals.defaultGoals.workouts.toString();
    _bodyweightController.clear();
    widget.onLocalDataCleared?.call();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Local data deleted')));
  }

  Future<void> _deleteAccount() async {
    final service = widget.localDataService;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete account?'),
        content: const Text(
          'This permanently deletes your account, cloud data and local data. '
          'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('delete-account-confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete account'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final owner = service?.ownerId;
    try {
      await widget.authRepository.deleteAccount();
      if (service != null && owner != null) {
        await service.deleteOwnerData(owner);
      }
      if (!mounted) return;
      widget.onLocalDataCleared?.call();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Account deleted')));
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(authErrorMessage(error))));
    }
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
        const SectionTitle('Training', style: SectionTitleStyle.compact),
        SizedBox(height: tokens.spacing.sm),
        TextField(
          key: const Key('bodyweight-setting-field'),
          controller: _bodyweightController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Bodyweight (kg)',
            helperText: 'Used for bodyweight and assisted exercise statistics',
            border: OutlineInputBorder(),
          ),
        ),
        SizedBox(height: tokens.spacing.sm),
        FilledButton.icon(
          key: const Key('save-bodyweight-button'),
          icon: const Icon(Icons.save),
          label: const Text('Save bodyweight'),
          onPressed: _saveBodyweight,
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
        ListTile(
          key: const Key('settings-privacy-button'),
          leading: const Icon(Icons.privacy_tip_outlined),
          title: const Text('Privacy'),
          subtitle: const Text('What is stored and what you share'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const PrivacyScreen())),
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
        SizedBox(height: tokens.spacing.lg),
        const SectionTitle('Data & privacy', style: SectionTitleStyle.compact),
        SizedBox(height: tokens.spacing.sm),
        if (_canExport)
          ListTile(
            key: const Key('settings-export-button'),
            leading: _exporting
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download_outlined),
            title: const Text('Export my data'),
            subtitle: const Text('Download workouts, routines and records'),
            onTap: _exporting ? null : _exportData,
          ),
        if (widget.localDataService != null)
          ListTile(
            key: const Key('settings-delete-local-button'),
            leading: const Icon(Icons.delete_outline),
            title: const Text('Delete local data'),
            subtitle: const Text('Remove this account from this device'),
            onTap: _deleteLocalData,
          ),
        if (widget.authRepository.isConfigured &&
            widget.authRepository.currentUser != null)
          ListTile(
            key: const Key('settings-delete-account-button'),
            leading: Icon(
              Icons.person_remove_outlined,
              color: Theme.of(context).colorScheme.error,
            ),
            title: Text(
              'Delete account',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            subtitle: const Text('Permanently delete cloud and local data'),
            onTap: _deleteAccount,
          ),
      ],
    );
  }
}
