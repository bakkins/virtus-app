import 'dart:async';

import 'package:flutter/material.dart';
import 'package:virtus_app/data/local_data_service.dart';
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
import 'package:virtus_app/screens/onboarding_screen.dart';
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
    this.enableOnboarding = false,
    this.localDataService,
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
  final bool enableOnboarding;
  final LocalDataService? localDataService;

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
  Timer? _syncDebounce;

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
    if (widget.enableOnboarding) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _maybeShowOnboarding(),
      );
    }
  }

  Future<void> _maybeShowOnboarding() async {
    if (!widget.enableOnboarding) return;
    final complete = await widget.settingsRepository.isOnboardingComplete();
    if (!mounted || complete) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => OnboardingScreen(
          settingsRepository: widget.settingsRepository,
          authRepository: widget.authRepository,
          onSignedUp: widget.onSignedUp,
        ),
      ),
    );
    if (!mounted) return;
    _loadProfile();
    _loadUnreadNotifications();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _notificationSubscription?.cancel();
    _syncDebounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadUnreadNotifications();
      _syncInBackground();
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

  void _syncInBackground() {
    _syncDebounce?.cancel();
    _syncDebounce = Timer(const Duration(milliseconds: 700), _performSync);
  }

  Future<void> _performSync() async {
    final repository = widget.syncRepository;
    if (!repository.isAvailable) return;
    try {
      await repository.syncNow();
      if (!mounted) return;
      _loadUnreadNotifications();
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Saved locally. Sync failed, try again from Settings.'),
        ),
      );
    }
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
    _syncInBackground();
  }

  void _goalsChanged() {
    if (!mounted) return;
    setState(() => _goalsRevision++);
  }

  void _onLocalDataCleared() {
    if (!mounted) return;
    _controller.replaceWorkout(null);
    _loadProfile();
    setState(() {
      _goalsRevision++;
      _exerciseRevision++;
    });
  }

  Future<void> _finishWorkout() async {
    if (!_controller.hasValidSet) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Add at least one set with reps before finishing.'),
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => _FinishWorkoutDialog(
        exerciseCount: _controller.exercises
            .where((exercise) => exercise.sets.any((set) => set.reps > 0))
            .length,
        setCount: _controller.workout.performedSets,
      ),
    );
    if (confirmed != true || !mounted) return;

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
    if (saved) _syncInBackground();
  }

  Future<void> _renameWorkout() async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _WorkoutNameDialog(initialName: _controller.workout.name),
    );
    if (name == null || !mounted) return;
    _controller.renameWorkout(name);
  }

  Future<void> _discardWorkout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard workout?'),
        content: const Text(
          'This removes the current draft. Finished workouts in history are '
          'not affected.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _controller.discardWorkout();
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Workout discarded')));
  }

  Future<bool> _ensureBodyweight() async {
    if (_controller.workout.bodyweight != null) return true;
    if (!_controller.needsBodyweight) return true;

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
          onRoutinesChanged: _syncInBackground,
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
                exerciseType: e.exerciseType,
              ),
            )
            .toList(),
      ),
    );
    if (!mounted) return;

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Saved as routine "$name"')));
    _syncInBackground();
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
                  if (widget.authRepository.isConfigured &&
                      widget.authRepository.currentUser != null &&
                      _profile.username == null &&
                      _profile.displayName.trim().isNotEmpty)
                    _ProfileSetupBanner(onTap: _openProfile),
                  TodayPlanCard(
                    exercises: _controller.exercises,
                    date: _controller.workout.date,
                    name: _controller.workout.name,
                    onRename: _renameWorkout,
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: tokens.spacing.lg,
                      vertical: tokens.spacing.xs,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: tokens.spacing.sm,
                          runSpacing: tokens.spacing.xs,
                          children: [
                            OutlinedButton.icon(
                              key: const Key('start-routine-button'),
                              icon: const Icon(Icons.play_arrow),
                              label: const Text('Start routine'),
                              onPressed: _startRoutine,
                            ),
                            OutlinedButton.icon(
                              key: const Key('repeat-last-workout-button'),
                              icon: const Icon(Icons.replay),
                              label: const Text('Repeat last'),
                              onPressed: _repeatLastWorkout,
                            ),
                            if (_controller.startedFromRoutine)
                              Text(
                                'From routine: ${_controller.sourceRoutineName}',
                                key: const Key('routine-source-label'),
                                style: Theme.of(context).textTheme.bodySmall,
                                overflow: TextOverflow.ellipsis,
                              )
                            else
                              OutlinedButton.icon(
                                key: const Key('save-as-routine-button'),
                                icon: const Icon(Icons.bookmark_add),
                                label: const Text('Save as routine'),
                                onPressed: _saveAsRoutine,
                              ),
                            if (_controller.hasContent)
                              OutlinedButton.icon(
                                key: const Key('discard-workout-button'),
                                icon: const Icon(Icons.delete_sweep_outlined),
                                label: const Text('Discard'),
                                onPressed: _discardWorkout,
                              ),
                          ],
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
                onDataChanged: _syncInBackground,
              ),
              SettingsScreen(
                repository: widget.settingsRepository,
                authRepository: widget.authRepository,
                syncRepository: widget.syncRepository,
                friendsRepository: widget.friendsRepository,
                profileContentRepository: widget.profileContentRepository,
                activityRepository: widget.activityRepository,
                routineRepository: widget.routineRepository,
                workoutRepository: widget.repository,
                statisticsRepository: widget.statisticsRepository,
                profileRepository: widget.profileRepository,
                localDataService: widget.localDataService,
                onSignedUp: widget.onSignedUp,
                onLocalDataCleared: _onLocalDataCleared,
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

class _ProfileSetupBanner extends StatelessWidget {
  const _ProfileSetupBanner({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Material(
        color: Theme.of(context).colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          key: const Key('profile-setup-banner'),
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                const Icon(Icons.person_outline),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Choose a username so friends can find and add you.',
                  ),
                ),
                TextButton(onPressed: onTap, child: const Text('Set up')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WorkoutNameDialog extends StatefulWidget {
  const _WorkoutNameDialog({required this.initialName});

  final String initialName;

  @override
  State<_WorkoutNameDialog> createState() => _WorkoutNameDialogState();
}

class _WorkoutNameDialogState extends State<_WorkoutNameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialName,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Workout name'),
      content: TextField(
        key: const Key('workout-name-field'),
        controller: _controller,
        autofocus: true,
        decoration: const InputDecoration(
          labelText: 'Name',
          border: OutlineInputBorder(),
        ),
        onSubmitted: (value) => Navigator.of(context).pop(value),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('workout-name-save'),
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _FinishWorkoutDialog extends StatelessWidget {
  const _FinishWorkoutDialog({
    required this.exerciseCount,
    required this.setCount,
  });

  final int exerciseCount;
  final int setCount;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Finish workout?'),
      content: Text(
        '$exerciseCount ${exerciseCount == 1 ? 'exercise' : 'exercises'} · '
        '$setCount ${setCount == 1 ? 'set' : 'sets'}\n\n'
        'This saves the workout to history and starts a new draft.',
      ),
      actions: [
        TextButton(
          key: const Key('finish-workout-cancel'),
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Keep editing'),
        ),
        FilledButton(
          key: const Key('finish-workout-confirm'),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Finish'),
        ),
      ],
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
