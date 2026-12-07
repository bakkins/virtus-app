import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/repositories/statistics_repository.dart';
import '../support/test_repos.dart';

void main() {
  late TestRepos repos;
  late DriftStatisticsRepository stats;
  setUp(() {
    repos = TestRepos();
    stats = repos.statistics;
  });
  tearDown(() => repos.close());

  test('deleted exercise templates can be restored by name', () async {
    await stats.ensureTemplate(name: 'My Lift', muscleGroup: 'Custom');
    final original = (await stats.savedExercises()).single;

    await stats.deleteTemplate(original.id);
    expect(await stats.savedExercises(), isEmpty);

    await stats.ensureTemplate(name: 'my lift', muscleGroup: 'Custom');

    final restored = (await stats.savedExercises()).single;
    expect(restored.id, original.id);
    expect(restored.name, 'My Lift');
  });
}
