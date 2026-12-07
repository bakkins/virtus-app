import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;
import 'package:virtus_app/app/app_services.dart';
import 'package:virtus_app/app/dev_fresh_start.dart';
import 'package:virtus_app/config/app_config.dart';
import 'package:virtus_app/data/database.dart' as db;
import 'package:virtus_app/data/local_account.dart';
import 'package:virtus_app/data/local_data_service.dart';
import 'package:virtus_app/data/local_owner.dart';
import 'package:virtus_app/data/secure_local_storage.dart';
import 'package:virtus_app/models/auth_user.dart';
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/repositories/activity_repository.dart';
import 'package:virtus_app/repositories/auth_repository.dart';
import 'package:virtus_app/repositories/drift_workout_repository.dart';
import 'package:virtus_app/repositories/friends_repository.dart';
import 'package:virtus_app/repositories/notification_repository.dart';
import 'package:virtus_app/repositories/profile_content_repository.dart';
import 'package:virtus_app/repositories/profile_repository.dart';
import 'package:virtus_app/repositories/routine_repository.dart';
import 'package:virtus_app/repositories/settings_repository.dart';
import 'package:virtus_app/repositories/statistics_repository.dart';
import 'package:virtus_app/repositories/supabase_auth_repository.dart';
import 'package:virtus_app/repositories/supabase_sync_repository.dart';
import 'package:virtus_app/repositories/sync_repository.dart';
import 'package:virtus_app/repositories/workout_repository.dart';
import 'package:virtus_app/screens/home_screen.dart';
import 'package:virtus_app/screens/profile_screen.dart';
import 'package:virtus_app/services/image_picker_service.dart';
import 'package:virtus_app/theme/app_theme.dart';

const _freshStart = bool.fromEnvironment('FRESH_START');
const _freshStartSignOut = bool.fromEnvironment('FRESH_START_SIGNOUT');

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (_freshStart && !kReleaseMode) {
    await resetLocalDataForDevelopment(signOut: _freshStartSignOut);
    debugPrint('FRESH_START: local app data wiped.');
  }

  final config = AppConfig.fromEnvironment();
  if (config.hasSupabaseConfig) {
    await Supabase.initialize(
      url: config.supabaseUrl,
      publishableKey: config.supabaseAnonKey,
      authOptions: FlutterAuthClientOptions(
        localStorage: kIsWeb
            ? null
            : SecureLocalStorage(const FlutterSecureStorage()),
      ),
    );
  }

  final database = db.AppDatabase();

  final AuthRepository authRepository = config.hasSupabaseConfig
      ? SupabaseAuthRepository()
      : const UnconfiguredAuthRepository();

  final accountScope = LocalAccountScope(database: database);
  await accountScope.switchTo(authRepository.currentUser?.id);
  final repository = DriftWorkoutRepository(database, account: accountScope);
  final statisticsRepository = DriftStatisticsRepository(
    database,
    account: accountScope,
  );
  final settingsRepository = DriftSettingsRepository(
    database,
    account: accountScope,
  );
  final routineRepository = DriftRoutineRepository(
    database,
    account: accountScope,
  );

  final SyncRepository syncRepository = config.hasSupabaseConfig
      ? SupabaseSyncRepository(
          workouts: repository,
          settings: settingsRepository,
          statistics: statisticsRepository,
          routines: routineRepository,
          account: accountScope,
        )
      : const NoopSyncRepository();

  final ProfileRepository localProfile = LocalProfileRepository(
    database,
    account: accountScope,
  );
  final ProfileRepository profileRepository = config.hasSupabaseConfig
      ? SupabaseProfileRepository(local: localProfile)
      : localProfile;
  final FriendsRepository friendsRepository = config.hasSupabaseConfig
      ? SupabaseFriendsRepository()
      : const NoopFriendsRepository();
  final ProfileContentRepository profileContentRepository =
      config.hasSupabaseConfig
      ? SupabaseProfileContentRepository()
      : const NoopProfileContentRepository();
  final ActivityRepository activityRepository = config.hasSupabaseConfig
      ? SupabaseActivityRepository(friendsRepository)
      : const NoopActivityRepository();
  final NotificationRepository notificationRepository = config.hasSupabaseConfig
      ? SupabaseNotificationRepository()
      : const NoopNotificationRepository();
  final ImagePickerService imagePicker = DeviceImagePickerService();
  final localDataService = LocalDataService(
    database: database,
    account: accountScope,
  );

  final workout = await repository.loadCurrent();

  runApp(
    MainApp(
      repository: repository,
      statisticsRepository: statisticsRepository,
      settingsRepository: settingsRepository,
      routineRepository: routineRepository,
      authRepository: authRepository,
      syncRepository: syncRepository,
      profileRepository: profileRepository,
      friendsRepository: friendsRepository,
      profileContentRepository: profileContentRepository,
      activityRepository: activityRepository,
      notificationRepository: notificationRepository,
      imagePicker: imagePicker,
      initialWorkout: workout,
      accountScope: accountScope,
      localDataService: localDataService,
      enableOnboarding: true,
    ),
  );
}

class MainApp extends StatefulWidget {
  const MainApp({
    super.key,
    required this.repository,
    required this.statisticsRepository,
    required this.settingsRepository,
    required this.routineRepository,
    this.authRepository = const UnconfiguredAuthRepository(),
    this.syncRepository = const NoopSyncRepository(),
    this.profileRepository = const NoopProfileRepository(),
    this.friendsRepository = const NoopFriendsRepository(),
    this.profileContentRepository = const NoopProfileContentRepository(),
    this.activityRepository = const NoopActivityRepository(),
    this.notificationRepository = const NoopNotificationRepository(),
    this.imagePicker = const NoopImagePickerService(),
    this.initialWorkout,
    this.accountScope,
    this.localDataService,
    this.enableOnboarding = false,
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
  final Workout? initialWorkout;
  final LocalAccountScope? accountScope;
  final LocalDataService? localDataService;
  final bool enableOnboarding;

  @override
  State<MainApp> createState() => _MainAppState();
}

class _MainAppState extends State<MainApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  ThemeMode _themeMode = ThemeMode.system;
  StreamSubscription<AuthUser?>? _authSubscription;
  int _scopeRevision = 0;
  int _profileRevision = 0;
  bool _openingProfileSetup = false;
  bool _profileSetupRequested = false;
  late Workout? _initialWorkout = widget.initialWorkout;

  @override
  void initState() {
    super.initState();
    widget.settingsRepository.loadThemeMode().then((mode) {
      if (!mounted) return;
      setState(() => _themeMode = mode);
    });
    if (widget.accountScope != null) {
      _authSubscription = widget.authRepository.authStateChanges().listen(
        _onAuthChanged,
      );
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  Future<void> _onAuthChanged(AuthUser? user) async {
    final scope = widget.accountScope;
    if (scope == null) return;

    final next = user?.id ?? localOwnerId;
    if (scope.ownerId == next) return;

    await scope.switchTo(user?.id);
    if (!mounted) return;

    // Re-create the home screen so the new account starts from its own draft.
    setState(() {
      _initialWorkout = null;
      _scopeRevision++;
    });

    if (_profileSetupRequested && user != null) {
      _profileSetupRequested = false;
      await _openProfileSetup();
    }
  }

  void _onSignedUp() {
    final user = widget.authRepository.currentUser;
    if (user == null) return;

    _profileSetupRequested = true;
    final scope = widget.accountScope;
    if (scope == null || scope.ownerId == user.id) {
      _profileSetupRequested = false;
      _openProfileSetup();
    }
  }

  Future<void> _openProfileSetup() async {
    if (_openingProfileSetup) return;
    final navigator = _navigatorKey.currentState;
    if (navigator == null) return;

    _openingProfileSetup = true;
    try {
      await navigator.push<bool>(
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
      if (!mounted) return;
      setState(() => _profileRevision++);
    } finally {
      _openingProfileSetup = false;
    }
  }

  Future<void> _changeThemeMode(ThemeMode mode) async {
    await widget.settingsRepository.saveThemeMode(mode);
    if (!mounted) return;
    setState(() => _themeMode = mode);
  }

  @override
  Widget build(BuildContext context) {
    final scope = widget.accountScope;
    final services = AppServices(
      workoutRepository: widget.repository,
      statisticsRepository: widget.statisticsRepository,
      settingsRepository: widget.settingsRepository,
      routineRepository: widget.routineRepository,
      authRepository: widget.authRepository,
      syncRepository: widget.syncRepository,
      profileRepository: widget.profileRepository,
      friendsRepository: widget.friendsRepository,
      profileContentRepository: widget.profileContentRepository,
      activityRepository: widget.activityRepository,
      notificationRepository: widget.notificationRepository,
      imagePicker: widget.imagePicker,
      localDataService: widget.localDataService,
    );

    return MaterialApp(
      navigatorKey: _navigatorKey,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: _themeMode,
      home: HomeScreen(
        key: scope == null
            ? null
            : ValueKey('home-${scope.ownerId}-$_scopeRevision'),
        services: services,
        initialWorkout: _initialWorkout,
        themeMode: _themeMode,
        onThemeModeChanged: _changeThemeMode,
        onSignedUp: _onSignedUp,
        profileRevision: _profileRevision,
        enableOnboarding: widget.enableOnboarding,
      ),
    );
  }
}
