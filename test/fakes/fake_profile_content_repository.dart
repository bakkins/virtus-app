import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/repositories/profile_content_repository.dart';

class FakeProfileContentRepository implements ProfileContentRepository {
  FakeProfileContentRepository({this.member, this.detail});

  MemberProfile? member;
  Workout? detail;
  int loadMemberCount = 0;
  int loadDetailCount = 0;
  String? lastUserId;
  String? lastWorkoutId;

  @override
  bool get isAvailable => true;

  @override
  Future<MemberProfile?> loadMember(String userId) async {
    loadMemberCount++;
    lastUserId = userId;
    return member;
  }

  @override
  Future<Workout?> loadWorkoutDetail(String workoutId) async {
    loadDetailCount++;
    lastWorkoutId = workoutId;
    return detail;
  }
}
