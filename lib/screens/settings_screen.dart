import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:virtus_app/app/app_services.dart';
import 'package:virtus_app/models/weekly_goals.dart';
import 'package:virtus_app/repositories/auth_repository.dart';
import 'package:virtus_app/services/data_export_service.dart';
import 'package:virtus_app/screens/activity_feed_screen.dart';
import 'package:virtus_app/screens/friends_screen.dart';
import 'package:virtus_app/screens/privacy_screen.dart';
import 'package:virtus_app/theme/theme_extensions.dart';
import 'package:virtus_app/widgets/account_section.dart';
import 'package:virtus_app/widgets/common/section_title.dart';
import 'package:virtus_app/widgets/settings/settings_app_section.dart';
import 'package:virtus_app/widgets/settings/settings_appearance_section.dart';
import 'package:virtus_app/widgets/settings/settings_data_section.dart';
import 'package:virtus_app/widgets/settings/settings_social_section.dart';
import 'package:virtus_app/widgets/sync_section.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.services,
    this.onSignedUp,
    this.onLocalDataCleared,
    required this.onGoalsSaved,
    required this.themeMode,
    required this.onThemeModeChanged,
  });

  final AppServices services;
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
    widget.services.settingsRepository.loadGoals().then((goals) {
      if (!mounted) return;
      setState(() {
        _workoutsController.text = goals.workouts.toString();
      });
    });
    widget.services.settingsRepository.loadBodyweight().then((value) {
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
    await widget.services.settingsRepository.saveBodyweight(value);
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

    await widget.services.settingsRepository.saveGoals(
      WeeklyGoals(workouts: workouts),
    );
    if (!mounted) return;

    widget.onGoalsSaved();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Weekly goals saved')));
  }

  Future<void> _exportData() async {
    setState(() => _exporting = true);
    try {
      final json = await DataExportService(
        workouts: widget.services.workoutRepository,
        routines: widget.services.routineRepository,
        statistics: widget.services.statisticsRepository,
        profile: widget.services.profileRepository,
        settings: widget.services.settingsRepository,
      ).buildJson();

      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              Uint8List.fromList(utf8.encode(json)),
              mimeType: 'application/json',
              name: 'virtus-export.json',
            ),
          ],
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
    final service = widget.services.localDataService;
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
    final service = widget.services.localDataService;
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
      await widget.services.authRepository.deleteAccount();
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

  void _openPrivacy() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const PrivacyScreen()));
  }

  Future<void> _openFriends() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FriendsScreen(
          repository: widget.services.friendsRepository,
          profileContentRepository: widget.services.profileContentRepository,
          routineRepository: widget.services.routineRepository,
        ),
      ),
    );
  }

  Future<void> _openActivity() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ActivityFeedScreen(
          repository: widget.services.activityRepository,
          profileContentRepository: widget.services.profileContentRepository,
          routineRepository: widget.services.routineRepository,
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
        SettingsAppearanceSection(
          themeMode: widget.themeMode,
          onThemeModeChanged: widget.onThemeModeChanged,
        ),
        SizedBox(height: tokens.spacing.lg),
        SettingsAppSection(onPrivacy: _openPrivacy),
        SizedBox(height: tokens.spacing.lg),
        const SectionTitle('Account', style: SectionTitleStyle.compact),
        SizedBox(height: tokens.spacing.sm),
        AccountSection(
          repository: widget.services.authRepository,
          onSignedUp: widget.onSignedUp,
        ),
        SizedBox(height: tokens.spacing.md),
        SyncSection(
          authRepository: widget.services.authRepository,
          syncRepository: widget.services.syncRepository,
        ),
        SizedBox(height: tokens.spacing.lg),
        SettingsSocialSection(
          onActivity: _openActivity,
          onFriends: _openFriends,
        ),
        SizedBox(height: tokens.spacing.lg),
        SettingsDataSection(
          canExport: true,
          exporting: _exporting,
          onExport: _exportData,
          onDeleteLocal: _deleteLocalData,
          onDeleteAccount: _deleteAccount,
          showDeleteAccount:
              widget.services.authRepository.isConfigured &&
              widget.services.authRepository.currentUser != null,
        ),
      ],
    );
  }
}
