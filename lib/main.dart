import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:virtus_app/config/app_config.dart';
import 'package:virtus_app/data/database.dart' as db;
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/repositories/auth_repository.dart';
import 'package:virtus_app/repositories/drift_workout_repository.dart';
import 'package:virtus_app/repositories/friends_repository.dart';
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
import 'package:virtus_app/services/image_picker_service.dart';
import 'package:virtus_app/theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final config = AppConfig.fromEnvironment();
  if (config.hasSupabaseConfig) {
    await Supabase.initialize(
      url: config.supabaseUrl,
      publishableKey: config.supabaseAnonKey,
    );
  }

  final database = db.AppDatabase();
  final repository = DriftWorkoutRepository(database);
  final statisticsRepository = DriftStatisticsRepository(database);
  final settingsRepository = DriftSettingsRepository(database);
  final routineRepository = DriftRoutineRepository(database);

  final AuthRepository authRepository = config.hasSupabaseConfig
      ? SupabaseAuthRepository()
      : const UnconfiguredAuthRepository();
  final SyncRepository syncRepository = config.hasSupabaseConfig
      ? SupabaseSyncRepository(
          workouts: repository,
          settings: settingsRepository,
          statistics: statisticsRepository,
        )
      : const NoopSyncRepository();

  final ProfileRepository localProfile = LocalProfileRepository(database);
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
  final ImagePickerService imagePicker = DeviceImagePickerService();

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
      imagePicker: imagePicker,
      initialWorkout: workout,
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
    this.imagePicker = const NoopImagePickerService(),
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
  final ImagePickerService imagePicker;
  final Workout? initialWorkout;

  @override
  State<MainApp> createState() => _MainAppState();
}

class _MainAppState extends State<MainApp> {
  ThemeMode _themeMode = ThemeMode.system;

  @override
  void initState() {
    super.initState();
    widget.settingsRepository.loadThemeMode().then((mode) {
      if (!mounted) return;
      setState(() => _themeMode = mode);
    });
  }

  Future<void> _changeThemeMode(ThemeMode mode) async {
    await widget.settingsRepository.saveThemeMode(mode);
    if (!mounted) return;
    setState(() => _themeMode = mode);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: _themeMode,
      home: HomeScreen(
        repository: widget.repository,
        statisticsRepository: widget.statisticsRepository,
        settingsRepository: widget.settingsRepository,
        routineRepository: widget.routineRepository,
        authRepository: widget.authRepository,
        syncRepository: widget.syncRepository,
        profileRepository: widget.profileRepository,
        friendsRepository: widget.friendsRepository,
        profileContentRepository: widget.profileContentRepository,
        imagePicker: widget.imagePicker,
        initialWorkout: widget.initialWorkout,
        themeMode: _themeMode,
        onThemeModeChanged: _changeThemeMode,
      ),
    );
  }
}
