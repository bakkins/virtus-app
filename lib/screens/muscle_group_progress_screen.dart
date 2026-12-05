import 'package:flutter/material.dart';
import 'package:virtus_app/models/progression.dart';
import 'package:virtus_app/screens/exercise_progress_screen.dart';
import 'package:virtus_app/theme/theme_extensions.dart';
import 'package:virtus_app/widgets/common/app_card.dart';

class MuscleGroupProgressScreen extends StatelessWidget {
  const MuscleGroupProgressScreen({super.key, required this.group});

  final MuscleGroupProgress group;

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTokens;
    final scheme = Theme.of(context).colorScheme;
    final exercises = _sorted(group.exercises);

    return Scaffold(
      appBar: AppBar(title: Text(group.muscleGroup)),
      body: ListView(
        key: const Key('muscle-group-list'),
        padding: tokens.screenPadding,
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${group.workingSetsThisWeek} working sets · '
                  '${group.volumeThisWeek.toStringAsFixed(0)} volume this week',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final status in ProgressionStatus.values)
                      _StatusPill(
                        label: '${group.count(status)} ${status.label}',
                        status: status,
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          for (final exercise in exercises)
            AppCard(
              key: ValueKey('muscle-exercise-${exercise.templateId}'),
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          ExerciseProgressScreen(progress: exercise),
                    ),
                  );
                },
                title: Text(
                  exercise.name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${exercise.latestStrength?.toStringAsFixed(1) ?? '—'} e1RM · '
                  '${exercise.sessions.length} sessions',
                ),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      exercise.status.label,
                      style: TextStyle(
                        color: statusColor(exercise.status, scheme),
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                    if (exercise.strengthChangePercent != null)
                      Text(
                        '${exercise.strengthChangePercent!.toStringAsFixed(1)}%',
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<ExerciseProgress> _sorted(List<ExerciseProgress> exercises) {
    final sorted = [...exercises];
    sorted.sort((a, b) {
      final byStatus = a.status.index.compareTo(b.status.index);
      if (byStatus != 0) return byStatus;
      final aChange = a.strengthChangePercent ?? 0;
      final bChange = b.strengthChangePercent ?? 0;
      final byChange = bChange.compareTo(aChange);
      return byChange != 0 ? byChange : a.name.compareTo(b.name);
    });
    return sorted;
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.status});

  final String label;
  final ProgressionStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = statusColor(status, scheme);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}

Color statusColor(ProgressionStatus status, ColorScheme scheme) =>
    switch (status) {
      ProgressionStatus.progressing => scheme.primary,
      ProgressionStatus.holding => scheme.tertiary,
      ProgressionStatus.falling => scheme.error,
      ProgressionStatus.newLift => scheme.outline,
    };
