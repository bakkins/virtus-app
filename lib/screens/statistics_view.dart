import 'package:flutter/material.dart';
import 'package:virtus_app/models/progression.dart';
import 'package:virtus_app/repositories/settings_repository.dart';
import 'package:virtus_app/repositories/statistics_repository.dart';
import 'package:virtus_app/screens/muscle_group_progress_screen.dart';
import 'package:virtus_app/screens/records_screen.dart';
import 'package:virtus_app/theme/theme_extensions.dart';
import 'package:virtus_app/widgets/common/app_card.dart';
import 'package:virtus_app/widgets/common/section_title.dart';
import 'package:virtus_app/widgets/goals_dashboard.dart';

class StatisticsView extends StatefulWidget {
  const StatisticsView({
    super.key,
    required this.repository,
    required this.settingsRepository,
    this.revision = 0,
    this.goalsRevision = 0,
    this.onDataChanged,
  });

  final StatisticsRepository repository;
  final SettingsRepository settingsRepository;
  final int revision;
  final int goalsRevision;
  final VoidCallback? onDataChanged;

  @override
  State<StatisticsView> createState() => _StatisticsViewState();
}

class _StatisticsViewState extends State<StatisticsView> {
  late Future<StatisticsOverview> _overview;

  @override
  void initState() {
    super.initState();
    _overview = widget.repository.statisticsOverview();
  }

  @override
  void didUpdateWidget(StatisticsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision ||
        oldWidget.goalsRevision != widget.goalsRevision ||
        oldWidget.repository != widget.repository) {
      setState(() {
        _overview = widget.repository.statisticsOverview();
      });
    }
  }

  String _format(double value) =>
      value % 1 == 0 ? value.toInt().toString() : value.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTokens;

    return FutureBuilder<StatisticsOverview>(
      future: _overview,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return const Center(child: Text('Could not load statistics'));
        }
        final overview = snapshot.data ?? StatisticsOverview.empty;

        return ListView(
          key: const Key('statistics-list'),
          padding: tokens.screenPadding,
          children: [
            GoalsDashboard(
              repository: widget.repository,
              settingsRepository: widget.settingsRepository,
              revision: widget.goalsRevision,
            ),
            const SizedBox(height: 24),
            const SectionTitle('This week'),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _MetricCard(
                    label: 'Workouts',
                    value: overview.workoutsThisWeek.toString(),
                    icon: Icons.fitness_center,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MetricCard(
                    label: 'Working sets',
                    value: overview.workingSetsThisWeek.toString(),
                    icon: Icons.format_list_numbered,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MetricCard(
                    label: 'Volume',
                    value: _format(overview.volumeThisWeek),
                    icon: Icons.stacked_bar_chart,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            const SectionTitle('Progression health'),
            const SizedBox(height: 8),
            if (overview.exercises.isEmpty)
              const AppCard(
                child: Text(
                  'Complete a workout to start tracking progression.',
                ),
              )
            else ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final status in ProgressionStatus.values)
                    _StatusCount(status: status, count: overview.count(status)),
                ],
              ),
              if (overview.falling.isNotEmpty) ...[
                const SizedBox(height: 12),
                _RegressionWatch(exercises: overview.falling),
              ],
              const SizedBox(height: 24),
              const SectionTitle('Muscle groups'),
              const SizedBox(height: 8),
              for (final group in overview.muscleGroups)
                _MuscleGroupCard(
                  group: group,
                  onTap: () => _openGroup(context, group),
                ),
            ],
            const SizedBox(height: 24),
            AppCard(
              key: const Key('statistics-records-card'),
              margin: const EdgeInsets.only(bottom: 8),
              padding: EdgeInsets.zero,
              child: ListTile(
                leading: const Icon(Icons.emoji_events_outlined),
                title: const Text('Personal records'),
                subtitle: const Text('Best lifts, e1RM and manual PRs'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => RecordsScreen(
                      repository: widget.repository,
                      onChanged: widget.onDataChanged,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _openGroup(BuildContext context, MuscleGroupProgress group) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MuscleGroupProgressScreen(group: group),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: scheme.primary),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          Text(
            label,
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _StatusCount extends StatelessWidget {
  const _StatusCount({required this.status, required this.count});

  final ProgressionStatus status;
  final int count;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: _statusColor(status, scheme).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: _statusColor(status, scheme).withValues(alpha: 0.4),
        ),
      ),
      child: Text(
        '$count ${status.label}',
        style: TextStyle(
          color: _statusColor(status, scheme),
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _RegressionWatch extends StatelessWidget {
  const _RegressionWatch({required this.exercises});

  final List<ExerciseProgress> exercises;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.trending_down, color: scheme.error),
              const SizedBox(width: 8),
              Text(
                'Regression watch',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final exercise in exercises)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(child: Text(exercise.name)),
                  Text(
                    exercise.strengthChangePercent == null
                        ? 'Falling'
                        : '${exercise.strengthChangePercent!.toStringAsFixed(1)}%',
                    style: TextStyle(color: scheme.error),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _MuscleGroupCard extends StatelessWidget {
  const _MuscleGroupCard({required this.group, required this.onTap});

  final MuscleGroupProgress group;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final status = group.dominantStatus;

    return AppCard(
      key: ValueKey('muscle-group-${group.muscleGroup}'),
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        onTap: onTap,
        title: Text(
          group.muscleGroup,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${group.workingSetsThisWeek} sets · '
          '${group.volumeThisWeek.toStringAsFixed(0)} volume',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: _statusColor(status, scheme).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                status.label,
                style: TextStyle(
                  color: _statusColor(status, scheme),
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}

Color _statusColor(ProgressionStatus status, ColorScheme scheme) =>
    switch (status) {
      ProgressionStatus.progressing => scheme.primary,
      ProgressionStatus.holding => scheme.tertiary,
      ProgressionStatus.falling => scheme.error,
      ProgressionStatus.newLift => scheme.outline,
    };
