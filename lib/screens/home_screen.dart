import 'dart:async';

import 'package:flutter/material.dart';
import 'package:virtus_app/models/routine.dart';
import 'package:virtus_app/models/user_profile.dart';
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/repositories/activity_repository.dart';
import 'package:virtus_app/repositories/auth_repository.dart';
import 'package:virtus_app/repositories/friends_repository.dart';
import 'package:virtus_app/repositories/notification_repository.dart';
import 'package:virtus_app/repositories/profile_content_repository.dart';
import 'package:virtus_app/repositories/profile_repository.dart';
import 'package:virtus_app/repositories/routine_repository.dart';
import 'package:virtus_app/repositories/settings_repository.dart';
import 'package:virtus_app/repositories/statistics_repository.dart';
import 'package:virtus_app/repositories/sync_repository.dart';
import 'package:virtus_app/repositories/workout_repository.dart';
import 'package:virtus_app/screens/history_screen.dart';
import 'package:virtus_app/screens/notifications_screen.dart';
import 'package:virtus_app/screens/profile_screen.dart';
import 'package:virtus_app/screens/routines_screen.dart';
import 'package:virtus_app/screens/settings_screen.dart';
import 'package:virtus_app/screens/sign_in_screen.dart';
import 'package:virtus_app/screens/statistics_view.dart';
import 'package:virtus_app/screens/workout_view.dart';
import 'package:virtus_app/services/image_picker_service.dart';
import 'package:virtus_app/state/workout_controller.dart';
import 'package:virtus_app/theme/theme_extensions.dart';
import 'package:virtus_app/widgets/app_app_bar.dart';
import 'package:virtus_app/widgets/goals_dashboard.dart';
import 'package:virtus_app/widgets/today_plan_card.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.repository,
    required this.statisticsRepository,
    required this.settingsRepository,
    required this.routineRepository,
    required this.authRepository,
    this.syncRepository = const NoopSyncRepository(),
    this.profileRepository = const NoopProfileRepository(),
    this.friendsRepository = const NoopFriendsRepository(),
    this.profileContentRepository = const NoopProfileContentRepository(),
    this.activityRepository = const NoopActivityRepository(),
    this.notificationRepository = const NoopNotificationRepository(),
    this.imagePicker = const NoopImagePickerService(),
    required this.themeMode,
    required this.onThemeModeChanged,
    this.onSignedUp,
    this.profileRevision = 0,
    this.initialWorkout,
  });

  final WorkoutRepository repository;
  final StatisticsRepository statisticsRepository;
  final SettingsRepository settingsRepository;
  final RoutineRepository routineRepository;
  final AuthRepository authRepository;
  final SyncRepository syncRepository;
  final ProfileRepository profileRepository;
  final FriendsRepository friendsRepository;
  final ProfileContentRepository profileContentRepository;
  final ActivityRepository activityRepository;
  final NotificationRepository notificationRepository;
  final ImagePickerService imagePicker;
  final ThemeMode themeMode;
  final Future<void> Function(ThemeMode) onThemeModeChanged;
  final VoidCallback? onSignedUp;
  final int profileRevision;
  final Workout? initialWorkout;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  HomeSection _section = HomeSection.home;
  int _goalsRevision = 0;
  int _exerciseRevision = 0;
  int _unreadNotifications = 0;
  UserProfile _profile = UserProfile.empty;
  StreamSubscription<void>? _notificationSubscription;

  late final WorkoutController _controller = WorkoutController(
    workout: widget.initialWorkout,
    repository: widget.repository,
    statisticsRepository: widget.statisticsRepository,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadProfile();
    _loadUnreadNotifications();
    _watchNotifications();
    if (widget.initialWorkout == null) {
      _loadCurrentWorkout();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _notificationSubscription?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadUnreadNotifications();
    }
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.profileRevision != oldWidget.profileRevision) {
      _loadProfile();
    }
  }

  Future<void> _loadCurrentWorkout() async {
    final workout = await widget.repository.loadCurrent();
    if (!mounted) return;
    _controller.replaceWorkout(workout);
  }

  Future<void> _loadProfile() async {
    final profile = await widget.profileRepository.load();
    if (!mounted) return;
    setState(() => _profile = profile);
  }

  Future<void> _loadUnreadNotifications() async {
    final repository = widget.notificationRepository;
    if (!repository.isAvailable) {
      if (mounted && _unreadNotifications != 0) {
        setState(() => _unreadNotifications = 0);
      }
      return;
    }

    try {
      final count = await repository.loadUnreadCount();
      if (!mounted || count == _unreadNotifications) return;
      setState(() => _unreadNotifications = count);
    } on Object {
      // The badge is non-critical; keep the last known count on failure.
    }
  }

  void _watchNotifications() {
    _notificationSubscription?.cancel();
    final repository = widget.notificationRepository;
    if (!repository.isAvailable) return;

    _notificationSubscription = repository.watchChanges().listen(
      (_) {
        _loadUnreadNotifications();
      },
      onError: (_) {
        // Realtime is best-effort; the badge still refreshes on navigation.
      },
    );
  }

  Future<void> _openNotifications() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => NotificationsScreen(
          repository: widget.notificationRepository,
          profileContentRepository: widget.profileContentRepository,
          friendsRepository: widget.friendsRepository,
          routineRepository: widget.routineRepository,
        ),
      ),
    );
    if (!mounted) return;
    await _loadUnreadNotifications();
  }

  void _selectSection(HomeSection section) {
    setState(() => _section = section);
  }

  void _templatesChanged() {
    if (!mounted) return;
    _controller.invalidateHints();
    setState(() => _exerciseRevision++);
  }

  void _goalsChanged() {
    if (!mounted) return;
    setState(() => _goalsRevision++);
  }

  Future<void> _finishWorkout() async {
    if (!await _ensureBodyweight()) return;
    final saved = await _controller.finishWorkout();
    if (!mounted) return;
    setState(() => _goalsRevision++);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          saved ? 'Workout saved to history' : 'Could not save workout',
        ),
      ),
    );
  }

  Future<bool> _ensureBodyweight() async {
    if (_controller.workout.bodyweight != null) return true;

    final needsBodyweight = _controller.exercises.any(
      (exercise) => exercise.exerciseType.usesBodyweight,
    );
    if (!needsBodyweight) return true;

    final last = await widget.settingsRepository.loadBodyweight();
    if (!mounted) return false;
    final value = await showDialog<double>(
      context: context,
      builder: (_) => _BodyweightDialog(initialValue: last),
    );
    if (value == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Enter your bodyweight to finish this workout.'),
          ),
        );
      }
      return false;
    }

    await widget.settingsRepository.saveBodyweight(value);
    _controller.workout.bodyweight = value;
    return true;
  }

  Future<void> _repeatLastWorkout() async {
    final repeated = await _controller.repeatLastWorkout();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          repeated ? 'Repeated last workout' : 'No completed workouts yet',
        ),
      ),
    );
  }

  void _openHistory() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => HistoryScreen(repository: widget.repository),
      ),
    );
  }

  Future<bool> _confirmSignInForProfile() async {
    final goToSignIn = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const Key('signed-out-profile-dialog'),
        title: const Text('Sign in required'),
        content: const Text(
          'You need to sign in to view and edit your profile.',
        ),
        actions: [
          TextButton(
            key: const Key('signed-out-profile-back'),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Go back'),
          ),
          FilledButton(
            key: const Key('signed-out-profile-sign-in'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Go to sign in'),
          ),
        ],
      ),
    );
    return goToSignIn ?? false;
  }

  Future<void> _openProfile() async {
    if (widget.authRepository.isConfigured &&
        widget.authRepository.currentUser == null) {
      final goToSignIn = await _confirmSignInForProfile();
      if (!goToSignIn || !mounted) return;

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => SignInScreen(
            repository: widget.authRepository,
            onSignedUp: widget.onSignedUp,
          ),
        ),
      );
      return;
    }

    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ProfileScreen(
          profileRepository: widget.profileRepository,
          authRepository: widget.authRepository,
          friendsRepository: widget.friendsRepository,
          profileContentRepository: widget.profileContentRepository,
          routineRepository: widget.routineRepository,
          imagePicker: widget.imagePicker,
        ),
      ),
    );
    if (saved == true) _loadProfile();
  }

  Future<void> _openRoutines() {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RoutinesScreen(
          repository: widget.routineRepository,
          statisticsRepository: widget.statisticsRepository,
          onTemplatesChanged: _templatesChanged,
        ),
      ),
    );
  }

  Future<void> _saveAsRoutine() async {
    final name = await showDialog<String>(
      context: context,
      builder: (context) => const _RoutineNameDialog(),
    );

    if (name == null || name.isEmpty) return;

    await widget.routineRepository.saveRoutine(
      Routine(
        name: name,
        exercises: _controller.exercises
            .map(
              (e) => RoutineExercise(
                name: e.name,
                setCount: e.sets.isEmpty ? 1 : e.sets.length,
              ),
            )
            .toList(),
      ),
    );
    if (!mounted) return;

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Saved as routine "$name"')));
  }

  Future<void> _startRoutine() async {
    final routines = await widget.routineRepository.loadRoutines();
    if (!mounted) return;

    if (routines.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('No routines yet')));
      return;
    }

    final routine = await showModalBottomSheet<Routine>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          children: [
            for (final saved in routines)
              ListTile(
                key: ValueKey('start-routine-${saved.name}'),
                title: Text(saved.name),
                subtitle: Text('${saved.exercises.length} exercises'),
                onTap: () => Navigator.of(context).pop(saved),
              ),
          ],
        ),
      ),
    );
    if (routine == null) return;

    _controller.startRoutine(routine);
    if (!mounted) return;

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Started ${routine.name}')));
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTokens;

    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        return Scaffold(
          appBar: AppAppBar(
            section: _section,
            profile: _profile,
            onFinish: _controller.exercises.isEmpty ? null : _finishWorkout,
            onHistory: _openHistory,
            onRoutines: _openRoutines,
            onProfile: _openProfile,
            onNotifications: _openNotifications,
            unreadNotifications: _unreadNotifications,
            showNotifications: widget.notificationRepository.isAvailable,
          ),
          bottomNavigationBar: NavigationBar(
            key: const Key('bottom-navigation-bar'),
            selectedIndex: _section.index,
            onDestinationSelected: (index) =>
                _selectSection(HomeSection.values[index]),
            destinations: const [
              NavigationDestination(
                key: Key('section-home'),
                icon: Icon(Icons.fitness_center_outlined),
                selectedIcon: Icon(Icons.fitness_center),
                label: 'Home',
              ),
              NavigationDestination(
                key: Key('section-statistics'),
                icon: Icon(Icons.bar_chart_outlined),
                selectedIcon: Icon(Icons.bar_chart),
                label: 'Statistics',
              ),
              NavigationDestination(
                key: Key('section-settings'),
                icon: Icon(Icons.settings_outlined),
                selectedIcon: Icon(Icons.settings),
                label: 'Settings',
              ),
            ],
          ),
          body: IndexedStack(
            index: _section.index,
            children: [
              Column(
                children: [
                  TodayPlanCard(
                    exercises: _controller.exercises,
                    date: _controller.workout.date,
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: tokens.spacing.lg,
                      vertical: tokens.spacing.xs,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            key: const Key('start-routine-button'),
                            icon: const Icon(Icons.play_arrow),
                            label: const Text('Start routine'),
                            onPressed: _startRoutine,
                          ),
                        ),
                        SizedBox(width: tokens.spacing.sm),
                        Expanded(
                          child: OutlinedButton.icon(
                            key: const Key('repeat-last-workout-button'),
                            icon: const Icon(Icons.replay),
                            label: const Text('Repeat last'),
                            onPressed: _repeatLastWorkout,
                          ),
                        ),
                        SizedBox(width: tokens.spacing.sm),
                        Expanded(
                          child: _controller.startedFromRoutine
                              ? Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    'From routine: '
                                    '${_controller.sourceRoutineName}',
                                    key: const Key('routine-source-label'),
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                )
                              : OutlinedButton.icon(
                                  key: const Key('save-as-routine-button'),
                                  icon: const Icon(Icons.bookmark_add),
                                  label: const Text('Save as routine'),
                                  onPressed: _saveAsRoutine,
                                ),
                        ),
                      ],
                    ),
                  ),
                  GoalsDashboard(
                    repository: widget.statisticsRepository,
                    settingsRepository: widget.settingsRepository,
                    revision: _goalsRevision,
                  ),
                  Expanded(
                    child: WorkoutView(
                      controller: _controller,
                      statisticsRepository: widget.statisticsRepository,
                      onTemplatesChanged: _templatesChanged,
                    ),
                  ),
                ],
              ),
              StatisticsView(
                repository: widget.statisticsRepository,
                settingsRepository: widget.settingsRepository,
                revision: _exerciseRevision,
                goalsRevision: _goalsRevision,
              ),
              SettingsScreen(
                repository: widget.settingsRepository,
                authRepository: widget.authRepository,
                syncRepository: widget.syncRepository,
                friendsRepository: widget.friendsRepository,
                profileContentRepository: widget.profileContentRepository,
                activityRepository: widget.activityRepository,
                routineRepository: widget.routineRepository,
                onSignedUp: widget.onSignedUp,
                onGoalsSaved: _goalsChanged,
                themeMode: widget.themeMode,
                onThemeModeChanged: widget.onThemeModeChanged,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _RoutineNameDialog extends StatefulWidget {
  const _RoutineNameDialog();

  @override
  State<_RoutineNameDialog> createState() => _RoutineNameDialogState();
}

class _RoutineNameDialogState extends State<_RoutineNameDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Save as routine'),
      content: TextField(
        key: const Key('routine-name-field'),
        controller: _controller,
        autofocus: true,
        decoration: const InputDecoration(labelText: 'Routine name'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('save-as-routine-confirm'),
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _BodyweightDialog extends StatefulWidget {
  const _BodyweightDialog({this.initialValue});

  final double? initialValue;

  @override
  State<_BodyweightDialog> createState() => _BodyweightDialogState();
}

class _BodyweightDialogState extends State<_BodyweightDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialValue == null
        ? ''
        : widget.initialValue!.toStringAsFixed(1),
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final value = double.tryParse(_controller.text.trim());
    if (value == null || value <= 0) {
      setState(() => _error = 'Enter a bodyweight greater than zero');
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Bodyweight'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'This workout includes bodyweight or assisted exercises. '
            'Your bodyweight is saved with the workout so historical stats '
            'stay accurate.',
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('bodyweight-field'),
            controller: _controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Bodyweight (kg)',
              errorText: _error,
              border: const OutlineInputBorder(),
            ),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            onSubmitted: (_) => _save(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('bodyweight-save'),
          onPressed: _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
