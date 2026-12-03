import 'package:flutter/material.dart';
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/repositories/workout_repository.dart';
import 'package:virtus_app/screens/history_detail_screen.dart';
import 'package:virtus_app/screens/history_grouping.dart';
import 'package:virtus_app/theme/theme_extensions.dart';
import 'package:virtus_app/widgets/common/app_card.dart';
import 'package:virtus_app/widgets/common/section_title.dart';

class HistoryScreen extends StatefulWidget {
  final WorkoutRepository repository;

  const HistoryScreen({super.key, required this.repository});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late Future<List<Workout>> _history = widget.repository.loadHistory();

  Future<void> _refresh() async {
    setState(() {
      _history = widget.repository.loadHistory();
    });
    await _history;
  }

  Future<bool> _confirmDelete(BuildContext context, Workout workout) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete workout?'),
        content: Text('Delete "${workout.name}" from history?'),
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
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _delete(Workout workout) async {
    final messenger = ScaffoldMessenger.of(context);
    await widget.repository.deleteWorkout(workout.id);
    if (!mounted) return;
    messenger.showSnackBar(const SnackBar(content: Text('Workout deleted')));
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTokens;

    return Scaffold(
      appBar: AppBar(title: const Text('History')),
      body: FutureBuilder<List<Workout>>(
        future: _history,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(child: Text('Could not load history'));
          }
          final workouts = snapshot.data ?? const <Workout>[];
          if (workouts.isEmpty) {
            return const Center(child: Text('No finished workouts yet'));
          }

          final sections = groupHistory(workouts, DateTime.now());
          final hasOlder =
              sections.recentWeeks.isNotEmpty || sections.months.isNotEmpty;

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              padding: tokens.screenPadding,
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                if (sections.recent.isNotEmpty) ...[
                  if (hasOlder) ...[
                    const SectionTitle(
                      'Recent',
                      style: SectionTitleStyle.compact,
                    ),
                    SizedBox(height: tokens.spacing.sm),
                  ],
                  for (final workout in sections.recent)
                    _dismissibleTile(workout),
                ],
                if (sections.recentWeeks.isNotEmpty) ...[
                  SizedBox(height: tokens.spacing.sm),
                  const SectionTitle(
                    'Past weeks',
                    style: SectionTitleStyle.compact,
                  ),
                  SizedBox(height: tokens.spacing.sm),
                  for (final week in sections.recentWeeks) _weekTile(week),
                ],
                if (sections.months.isNotEmpty) ...[
                  SizedBox(height: tokens.spacing.sm),
                  const SectionTitle('Older', style: SectionTitleStyle.compact),
                  SizedBox(height: tokens.spacing.sm),
                  for (final month in sections.months) _monthTile(month),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _dismissibleTile(Workout workout) {
    return Dismissible(
      key: ValueKey('history-workout-${workout.id}'),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => _confirmDelete(context, workout),
      onDismissed: (_) => _delete(workout),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Icon(
          Icons.delete,
          color: Theme.of(context).colorScheme.onErrorContainer,
        ),
      ),
      child: _HistoryTile(workout: workout, repository: widget.repository),
    );
  }

  Widget _weekTile(HistoryWeek week) {
    final tokens = context.appTokens;

    return AppCard(
      margin: EdgeInsets.only(bottom: tokens.spacing.sm),
      padding: EdgeInsets.zero,
      child: ExpansionTile(
        key: ValueKey('history-week-${_dateKey(week.start)}'),
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: EdgeInsets.symmetric(horizontal: tokens.spacing.lg),
        childrenPadding: EdgeInsets.fromLTRB(
          tokens.spacing.lg,
          0,
          tokens.spacing.lg,
          tokens.spacing.sm,
        ),
        title: Text(_weekLabel(week.start)),
        subtitle: Text(
          '${week.workouts.length} '
          '${week.workouts.length == 1 ? 'workout' : 'workouts'} · '
          '${week.totalSets} sets',
        ),
        children: [
          for (final workout in week.workouts) _dismissibleTile(workout),
        ],
      ),
    );
  }

  Widget _monthTile(HistoryMonth month) {
    final tokens = context.appTokens;
    final localizations = MaterialLocalizations.of(context);

    return AppCard(
      margin: EdgeInsets.only(bottom: tokens.spacing.md),
      padding: EdgeInsets.zero,
      child: ExpansionTile(
        key: ValueKey('history-month-${month.month.year}-${month.month.month}'),
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: EdgeInsets.symmetric(horizontal: tokens.spacing.lg),
        childrenPadding: EdgeInsets.fromLTRB(
          tokens.spacing.sm,
          0,
          tokens.spacing.sm,
          tokens.spacing.sm,
        ),
        title: Text(localizations.formatMonthYear(month.month)),
        subtitle: Text(
          '${month.workoutCount} '
          '${month.workoutCount == 1 ? 'workout' : 'workouts'} · '
          '${month.weeks.length} '
          '${month.weeks.length == 1 ? 'week' : 'weeks'}',
        ),
        children: [for (final week in month.weeks) _weekTile(week)],
      ),
    );
  }

  String _weekLabel(DateTime start) {
    final thisWeek = startOfWeek(DateTime.now());
    if (start.isAtSameMomentAs(thisWeek)) return 'This week';
    if (start.isAtSameMomentAs(addDays(thisWeek, -7))) return 'Last week';
    final date = MaterialLocalizations.of(context).formatMediumDate(start);
    return 'Week of $date';
  }

  String _dateKey(DateTime date) => '${date.year}-${date.month}-${date.day}';
}

class _HistoryTile extends StatelessWidget {
  final Workout workout;
  final WorkoutRepository repository;

  const _HistoryTile({required this.workout, required this.repository});

  String _volumeText(double value) =>
      value % 1 == 0 ? value.toInt().toString() : value.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = context.appTokens;
    final date = MaterialLocalizations.of(
      context,
    ).formatMediumDate(workout.date);

    return AppCard(
      margin: EdgeInsets.only(bottom: tokens.spacing.md),
      padding: EdgeInsets.zero,
      color: colorScheme.surfaceContainerHighest,
      child: ListTile(
        title: Text(workout.name),
        subtitle: Text(
          '$date · ${workout.exercises.length} exercises · '
          '${workout.totalSets} sets · ${_volumeText(workout.totalVolume)} kg',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                HistoryDetailScreen(workout: workout, repository: repository),
          ),
        ),
      ),
    );
  }
}
