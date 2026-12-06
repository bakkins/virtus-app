import 'package:virtus_app/data/local_data_service.dart';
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
import 'package:virtus_app/services/image_picker_service.dart';

class AppServices {
  const AppServices({
    required this.workoutRepository,
    required this.statisticsRepository,
    required this.settingsRepository,
    required this.routineRepository,
    required this.authRepository,
    required this.syncRepository,
    required this.profileRepository,
    required this.friendsRepository,
    required this.profileContentRepository,
    required this.activityRepository,
    required this.notificationRepository,
    required this.imagePicker,
    this.localDataService,
  });

  final WorkoutRepository workoutRepository;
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
  final LocalDataService? localDataService;
}
