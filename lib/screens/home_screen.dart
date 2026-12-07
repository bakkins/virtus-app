import 'dart:async';

import 'package:flutter/material.dart';
import 'package:virtus_app/app/app_services.dart';
import 'package:virtus_app/models/routine.dart';
import 'package:virtus_app/models/user_profile.dart';
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/screens/history_screen.dart';
import 'package:virtus_app/screens/friends_hub_screen.dart';
import 'package:virtus_app/screens/notifications_screen.dart';
import 'package:virtus_app/screens/onboarding_screen.dart';
import 'package:virtus_app/screens/profile_screen.dart';
import 'package:virtus_app/screens/routines_screen.dart';
import 'package:virtus_app/screens/settings_screen.dart';
import 'package:virtus_app/screens/sign_in_screen.dart';
import 'package:virtus_app/screens/statistics_view.dart';
import 'package:virtus_app/screens/workout_view.dart';
import 'package:virtus_app/state/workout_controller.dart';
import 'package:virtus_app/theme/theme_extensions.dart';
import 'package:virtus_app/widgets/app_app_bar.dart';
import 'package:virtus_app/widgets/goals_dashboard.dart';
import 'package:virtus_app/widgets/home/bodyweight_dialog.dart';
import 'package:virtus_app/widgets/home/finish_workout_dialog.dart';
import 'package:virtus_app/widgets/home/profile_setup_banner.dart';
import 'package:virtus_app/widgets/home/routine_name_dialog.dart';
import 'package:virtus_app/widgets/home/workout_name_dialog.dart';
import 'package:virtus_app/widgets/today_plan_card.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.services,
    required this.themeMode,
    required this.onThemeModeChanged,
    this.onSignedUp,
    this.profileRevision = 0,
    this.initialWorkout,
    this.enableOnboarding = false,
  });

  final AppServices services;
  final ThemeMode themeMode;
  final Future<void> Function(ThemeMode) onThemeModeChanged;
  final VoidCallback? onSignedUp;
  final int profileRevision;
  final Workout? initialWorkout;
  final bool enableOnboarding;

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
    repository: widget.services.workoutRepository,
    statisticsRepository: widget.services.statisticsRepository,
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
    final complete = await widget.services.settingsRepository
        .isOnboardingComplete();
    if (!mounted || complete) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => OnboardingScreen(
          settingsRepository: widget.services.settingsRepository,
          authRepository: widget.services.authRepository,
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
    final workout = await widget.services.workoutRepository.loadCurrent();
    if (!mounted) return;
    _controller.replaceWorkout(workout);
  }

  Future<void> _loadProfile() async {
    final profile = await widget.services.profileRepository.load();
    if (!mounted) return;
    setState(() => _profile = profile);
  }

  void _syncInBackground() {
    _syncDebounce?.cancel();
    _syncDebounce = Timer(const Duration(milliseconds: 700), _performSync);
  }

  Future<void> _performSync() async {
    final repository = widget.services.syncRepository;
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
    final repository = widget.services.notificationRepository;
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
    final repository = widget.services.notificationRepository;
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
          repository: widget.services.notificationRepository,
          profileContentRepository: widget.services.profileContentRepository,
          friendsRepository: widget.services.friendsRepository,
          routineRepository: widget.services.routineRepository,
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
      builder: (context) => FinishWorkoutDialog(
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
      builder: (_) => WorkoutNameDialog(initialName: _controller.workout.name),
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

    final last = await widget.services.settingsRepository.loadBodyweight();
    if (!mounted) return false;
    final value = await showDialog<double>(
      context: context,
      builder: (_) => BodyweightDialog(initialValue: last),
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

    await widget.services.settingsRepository.saveBodyweight(value);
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
        builder: (_) =>
            HistoryScreen(repository: widget.services.workoutRepository),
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
    if (widget.services.authRepository.isConfigured &&
        widget.services.authRepository.currentUser == null) {
      final goToSignIn = await _confirmSignInForProfile();
      if (!goToSignIn || !mounted) return;

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => SignInScreen(
            repository: widget.services.authRepository,
            onSignedUp: widget.onSignedUp,
          ),
        ),
      );
      return;
    }

    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ProfileScreen(
          profileRepository: widget.services.profileRepository,
          authRepository: widget.services.authRepository,
          friendsRepository: widget.services.friendsRepository,
          profileContentRepository: widget.services.profileContentRepository,
          routineRepository: widget.services.routineRepository,
          imagePicker: widget.services.imagePicker,
        ),
      ),
    );
    if (saved == true) _loadProfile();
  }

  Future<void> _openRoutines() {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RoutinesScreen(
          repository: widget.services.routineRepository,
          statisticsRepository: widget.services.statisticsRepository,
          onTemplatesChanged: _templatesChanged,
          onRoutinesChanged: _syncInBackground,
        ),
      ),
    );
  }

  Future<void> _saveAsRoutine() async {
    final name = await showDialog<String>(
      context: context,
      builder: (context) => const RoutineNameDialog(),
    );

    if (name == null || name.isEmpty) return;

    await widget.services.routineRepository.saveRoutine(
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
    final routines = await widget.services.routineRepository.loadRoutines();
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
            showNotifications:
                widget.services.notificationRepository.isAvailable,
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
                key: Key('section-friends'),
                icon: Icon(Icons.people_outline),
                selectedIcon: Icon(Icons.people),
                label: 'Friends',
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
              WorkoutView(
                controller: _controller,
                statisticsRepository: widget.services.statisticsRepository,
                onTemplatesChanged: _templatesChanged,
                header: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.services.authRepository.isConfigured &&
                        widget.services.authRepository.currentUser != null &&
                        _profile.username == null &&
                        _profile.displayName.trim().isNotEmpty)
                      ProfileSetupBanner(onTap: _openProfile),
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
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FilledButton.icon(
                            key: const Key('start-routine-button'),
                            icon: const Icon(Icons.play_arrow),
                            label: const Text('Start routine'),
                            onPressed: _startRoutine,
                          ),
                          SizedBox(height: tokens.spacing.xs),
                          OutlinedButton.icon(
                            key: const Key('repeat-last-workout-button'),
                            icon: const Icon(Icons.replay),
                            label: const Text('Repeat last'),
                            onPressed: _repeatLastWorkout,
                          ),
                          SizedBox(height: tokens.spacing.xs),
                          if (_controller.startedFromRoutine)
                            Container(
                              key: const Key('routine-source-label'),
                              constraints: const BoxConstraints(minHeight: 40),
                              alignment: Alignment.center,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              decoration: BoxDecoration(
                                color: Theme.of(
                                  context,
                                ).colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                'From routine: ${_controller.sourceRoutineName}',
                                style: Theme.of(context).textTheme.bodySmall,
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                            )
                          else
                            OutlinedButton.icon(
                              key: const Key('save-as-routine-button'),
                              icon: const Icon(Icons.bookmark_add),
                              label: const Text('Save as routine'),
                              onPressed: _saveAsRoutine,
                            ),
                          if (_controller.hasContent) ...[
                            SizedBox(height: tokens.spacing.xs),
                            OutlinedButton.icon(
                              key: const Key('discard-workout-button'),
                              icon: const Icon(Icons.delete_sweep_outlined),
                              label: const Text('Discard'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Theme.of(
                                  context,
                                ).colorScheme.error,
                                side: BorderSide(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.error.withValues(alpha: 0.5),
                                ),
                              ),
                              onPressed: _discardWorkout,
                            ),
                          ],
                        ],
                      ),
                    ),
                    GoalsDashboard(
                      repository: widget.services.statisticsRepository,
                      settingsRepository: widget.services.settingsRepository,
                      revision: _goalsRevision,
                    ),
                  ],
                ),
              ),
              StatisticsView(
                repository: widget.services.statisticsRepository,
                settingsRepository: widget.services.settingsRepository,
                revision: _exerciseRevision,
                goalsRevision: _goalsRevision,
                onDataChanged: _syncInBackground,
              ),
              FriendsHubScreen(services: widget.services),
              SettingsScreen(
                services: widget.services,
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
