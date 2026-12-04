import 'package:flutter/material.dart';
import 'package:virtus_app/models/routine.dart';
import 'package:virtus_app/models/visibility.dart';
import 'package:virtus_app/repositories/profile_content_repository.dart';
import 'package:virtus_app/repositories/routine_repository.dart';
import 'package:virtus_app/screens/history_detail_screen.dart';
import 'package:virtus_app/theme/theme_extensions.dart';
import 'package:virtus_app/widgets/common/app_card.dart';
import 'package:virtus_app/widgets/common/section_title.dart';

class MemberProfileScreen extends StatefulWidget {
  const MemberProfileScreen({
    super.key,
    required this.userId,
    required this.repository,
    this.routineRepository,
    this.fallbackName = '',
  });

  final String userId;
  final ProfileContentRepository repository;
  final RoutineRepository? routineRepository;
  final String fallbackName;

  @override
  State<MemberProfileScreen> createState() => _MemberProfileScreenState();
}

class _MemberProfileScreenState extends State<MemberProfileScreen> {
  late Future<MemberProfile?> _profile = widget.repository.loadMember(
    widget.userId,
  );
  bool _loadingDetail = false;
  String? _copyingRoutineId;

  Future<void> _refresh() async {
    setState(() {
      _profile = widget.repository.loadMember(widget.userId);
    });
    await _profile;
  }

  Future<void> _openWorkout(MemberWorkoutSummary workout) async {
    if (!workout.showDetails) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("This workout's details are private")),
      );
      return;
    }

    setState(() => _loadingDetail = true);
    try {
      final detail = await widget.repository.loadWorkoutDetail(workout.id);
      if (!mounted) return;
      if (detail == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not load this workout')),
        );
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => HistoryDetailScreen(workout: detail)),
      );
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(profileContentErrorMessage(error))),
      );
    } finally {
      if (mounted) setState(() => _loadingDetail = false);
    }
  }

  Future<void> _copyRoutine(MemberRoutine routine) async {
    final repository = widget.routineRepository;
    if (repository == null || _copyingRoutineId != null) return;

    setState(() => _copyingRoutineId = routine.id);
    try {
      await repository.saveRoutine(
        Routine(
          name: routine.name,
          visibility: ContentVisibility.private,
          exercises: [
            for (final exercise in routine.exercises)
              RoutineExercise(name: exercise.name, setCount: exercise.setCount),
          ],
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Copied "${routine.name}"')));
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not copy this routine')),
      );
    } finally {
      if (mounted) setState(() => _copyingRoutineId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTokens;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.fallbackName.isEmpty ? 'Profile' : widget.fallbackName,
        ),
        actions: [
          if (_loadingDetail)
            const Padding(
              padding: EdgeInsets.all(14),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
        ],
      ),
      body: FutureBuilder<MemberProfile?>(
        future: _profile,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _ErrorBody(
              message: profileContentErrorMessage(snapshot.error!),
              onRetry: _refresh,
            );
          }
          final profile = snapshot.data;
          if (profile == null) {
            return const Center(child: Text('Profile not found'));
          }

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              key: const Key('member-profile-list'),
              padding: tokens.screenPadding,
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                _ProfileHeader(profile: profile),
                if (profile.bio.trim().isNotEmpty) ...[
                  SizedBox(height: tokens.spacing.md),
                  AppCard(
                    child: Text(
                      profile.bio,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
                SizedBox(height: tokens.spacing.lg),
                const SectionTitle(
                  'Personal records',
                  style: SectionTitleStyle.compact,
                ),
                SizedBox(height: tokens.spacing.sm),
                if (profile.personalRecords.isEmpty)
                  const Text('No personal records shared yet')
                else
                  for (final record in profile.personalRecords)
                    _RecordCard(record: record),
                SizedBox(height: tokens.spacing.lg),
                const SectionTitle(
                  'Recent workouts',
                  style: SectionTitleStyle.compact,
                ),
                SizedBox(height: tokens.spacing.sm),
                if (profile.recentWorkouts.isEmpty)
                  const Text('No workouts shared yet')
                else
                  for (final workout in profile.recentWorkouts)
                    _WorkoutCard(
                      workout: workout,
                      onTap: () => _openWorkout(workout),
                    ),
                SizedBox(height: tokens.spacing.lg),
                const SectionTitle(
                  'Shared routines',
                  style: SectionTitleStyle.compact,
                ),
                SizedBox(height: tokens.spacing.sm),
                if (profile.routines.isEmpty)
                  const Text('No routines shared yet')
                else
                  for (final routine in profile.routines)
                    _RoutineCard(
                      routine: routine,
                      copying: _copyingRoutineId == routine.id,
                      onCopy: widget.routineRepository == null
                          ? null
                          : () => _copyRoutine(routine),
                    ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.profile});

  final MemberProfile profile;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = context.appTokens;
    final initials = Text(
      profile.initials,
      style: TextStyle(
        color: scheme.onPrimaryContainer,
        fontSize: 32,
        fontWeight: FontWeight.bold,
      ),
    );

    return AppCard(
      child: Column(
        children: [
          CircleAvatar(
            radius: 48,
            backgroundColor: scheme.primaryContainer,
            child: profile.avatarUrl == null || profile.avatarUrl!.isEmpty
                ? initials
                : ClipOval(
                    child: Image(
                      image: NetworkImage(profile.avatarUrl!),
                      width: 96,
                      height: 96,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => initials,
                    ),
                  ),
          ),
          SizedBox(height: tokens.spacing.sm),
          Text(
            profile.displayName.isEmpty ? profile.handle : profile.displayName,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: scheme.onSurface,
            ),
          ),
          if (profile.username != null && profile.username!.isNotEmpty)
            Text(
              '@${profile.username}',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
        ],
      ),
    );
  }
}

class _RecordCard extends StatelessWidget {
  const _RecordCard({required this.record});

  final MemberPersonalRecord record;

  String _weight(double value) =>
      value % 1 == 0 ? value.toInt().toString() : value.toStringAsFixed(1);

  String _volume(double value) =>
      value % 1 == 0 ? value.toInt().toString() : value.toStringAsFixed(0);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return AppCard(
      margin: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            record.exerciseName,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Best e1RM ${_weight(record.bestE1rm)} kg '
            '(${_weight(record.bestE1rmWeight)} × ${record.bestE1rmReps})',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          Text(
            'Top set ${_weight(record.bestWeight)} kg × '
            '${record.bestWeightReps}',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          Text(
            'Best volume ${_volume(record.bestVolume)} kg '
            '(${_weight(record.bestVolumeWeight)} × ${record.bestVolumeReps})',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          Text(
            'Best reps ${record.bestReps} @ '
            '${_weight(record.bestRepsWeight)} kg',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _WorkoutCard extends StatelessWidget {
  const _WorkoutCard({required this.workout, required this.onTap});

  final MemberWorkoutSummary workout;
  final VoidCallback onTap;

  String _volume(double value) =>
      value % 1 == 0 ? value.toInt().toString() : value.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final date = MaterialLocalizations.of(
      context,
    ).formatMediumDate(workout.date);

    return AppCard(
      margin: const EdgeInsets.only(bottom: 8),
      padding: EdgeInsets.zero,
      child: ListTile(
        title: Text(workout.name),
        subtitle: Text(
          '$date · ${workout.exerciseCount} exercises · '
          '${workout.setCount} sets · ${_volume(workout.totalVolume)} kg',
        ),
        trailing: workout.showDetails
            ? const Icon(Icons.chevron_right)
            : const Icon(Icons.lock_outline, size: 18),
        onTap: onTap,
      ),
    );
  }
}

class _RoutineCard extends StatelessWidget {
  const _RoutineCard({
    required this.routine,
    required this.copying,
    required this.onCopy,
  });

  final MemberRoutine routine;
  final bool copying;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return AppCard(
      margin: const EdgeInsets.only(bottom: 8),
      padding: EdgeInsets.zero,
      child: ExpansionTile(
        key: ValueKey('member-routine-${routine.id}'),
        shape: const Border(),
        collapsedShape: const Border(),
        title: Text(routine.name),
        subtitle: Text('${routine.exerciseCount} exercises'),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          for (final exercise in routine.exercises)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      exercise.name,
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  ),
                  Text(
                    '${exercise.setCount} sets',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          if (onCopy != null)
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonalIcon(
                key: ValueKey('copy-routine-${routine.id}'),
                onPressed: copying ? null : onCopy,
                icon: copying
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.copy),
                label: Text(copying ? 'Copying' : 'Copy'),
              ),
            ),
        ],
      ),
    );
  }
}

class _ErrorBody extends StatelessWidget {
  const _ErrorBody({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
