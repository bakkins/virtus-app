import 'package:flutter/material.dart';
import 'package:virtus_app/repositories/settings_repository.dart';
import 'package:virtus_app/repositories/statistics_repository.dart';
import 'package:virtus_app/theme/theme_extensions.dart';
import 'package:virtus_app/widgets/common/app_card.dart';
import 'package:virtus_app/widgets/common/section_title.dart';
import 'package:virtus_app/widgets/goals_dashboard.dart';
import 'package:virtus_app/widgets/progress_chart.dart';

class StatisticsView extends StatefulWidget {
  const StatisticsView({
    super.key,
    required this.repository,
    required this.settingsRepository,
    this.revision = 0,
    this.goalsRevision = 0,
  });

  final StatisticsRepository repository;
  final SettingsRepository settingsRepository;
  final int revision;
  final int goalsRevision;

  @override
  State<StatisticsView> createState() => _StatisticsViewState();
}

class _StatisticsViewState extends State<StatisticsView> {
  late Future<List<SavedExercise>> _saved;
  late Future<List<WeeklyActivity>> _activity;
  late Future<List<PersonalRecord>> _records;
  Future<List<SetProgress>> _history = Future.value(const <SetProgress>[]);
  String? _selectedId;

  @override
  void initState() {
    super.initState();
    _saved = widget.repository.savedExercises();
    _activity = widget.repository.weeklyActivity();
    _records = widget.repository.personalRecords();
    _watchSaved();
  }

  @override
  void didUpdateWidget(StatisticsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision ||
        oldWidget.goalsRevision != widget.goalsRevision ||
        oldWidget.repository != widget.repository) {
      final saved = widget.repository.savedExercises();
      final activity = widget.repository.weeklyActivity();
      final records = widget.repository.personalRecords();
      setState(() {
        _saved = saved;
        _activity = activity;
        _records = records;
      });
      _watchSaved();
    }
  }

  void _watchSaved() {
    _saved.then((items) {
      if (!mounted) return;
      setState(() {
        _selectedId = items.isEmpty ? null : items.first.id;
        _history = _selectedId == null
            ? Future.value(const <SetProgress>[])
            : widget.repository.exerciseHistory(_selectedId!);
      });
    });
  }

  void _select(String id) {
    setState(() {
      _selectedId = id;
      _history = widget.repository.exerciseHistory(id);
    });
  }

  void _refreshRecords() {
    if (!mounted) return;
    setState(() {
      _records = widget.repository.personalRecords();
    });
  }

  Future<void> _logManualPr(String templateId) async {
    final input = await showDialog<({int repCount, double weight})>(
      context: context,
      builder: (context) => const _ManualPrDialog(initialRepCount: 1),
    );
    if (input == null) return;

    await widget.repository.addManualPr(
      templateId: templateId,
      repCount: input.repCount,
      weight: input.weight,
    );
    _refreshRecords();
  }

  Future<void> _removeManualPr(String id) async {
    await widget.repository.deleteManualPr(id);
    _refreshRecords();
  }

  Widget _buildPrCard(
    BuildContext context,
    int index,
    PersonalRecord record,
    TextTheme textTheme,
  ) {
    final tokens = context.appTokens;
    final manual = record.manualPr;

    Widget metric(String label, String value, String detail, Key key) {
      return Container(
        key: key,
        padding: EdgeInsets.all(tokens.spacing.sm),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(tokens.radius.small),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: textTheme.labelMedium),
            SizedBox(height: tokens.spacing.xs),
            Text(
              value,
              style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            SizedBox(height: tokens.spacing.xs),
            Text(detail, style: textTheme.bodySmall),
          ],
        ),
      );
    }

    return AppCard(
      key: ValueKey('personal-record-${record.templateId}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(record.exerciseName, style: textTheme.titleMedium),
          SizedBox(height: tokens.spacing.xs),
          Text(
            '${record.setCount} sets logged',
            style: textTheme.bodySmall,
          ),
          SizedBox(height: tokens.spacing.md),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: tokens.spacing.sm,
            crossAxisSpacing: tokens.spacing.sm,
            childAspectRatio: 1.55,
            children: [
              metric(
                'Best weight',
                '${_format(record.bestWeight.weight)} kg',
                '${record.bestWeight.reps} reps · ${_date(record.bestWeight.date)}',
                ValueKey('pr-best-weight-$index'),
              ),
              metric(
                'Best e1RM',
                '${_format(record.bestEstimatedOneRm.estimatedOneRm)} kg',
                '${_format(record.bestEstimatedOneRm.weight)} × ${record.bestEstimatedOneRm.reps} · ${_date(record.bestEstimatedOneRm.date)}',
                ValueKey('pr-best-e1rm-$index'),
              ),
              metric(
                'Best volume',
                '${_format(record.bestVolume.volume)} kg',
                '${_format(record.bestVolume.weight)} × ${record.bestVolume.reps} · ${_date(record.bestVolume.date)}',
                ValueKey('pr-best-volume-$index'),
              ),
              metric(
                'Best reps',
                '${record.bestReps.reps} reps',
                '${_format(record.bestReps.weight)} kg · ${_date(record.bestReps.date)}',
                ValueKey('pr-best-reps-$index'),
              ),
            ],
          ),
          if (manual != null) ...[
            SizedBox(height: tokens.spacing.md),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Manual ${manual.repCount}RM: ${_format(manual.weight)} kg · ${_date(manual.date)}',
                    key: ValueKey('pr-manual-$index'),
                    style: textTheme.bodySmall,
                  ),
                ),
                IconButton(
                  key: ValueKey('delete-pr-button-$index'),
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Delete manual PR',
                  onPressed: () => _removeManualPr(manual.id),
                ),
              ],
            ),
          ],
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              key: ValueKey('log-pr-button-$index'),
              icon: const Icon(Icons.add),
              label: const Text('Log manual PR'),
              onPressed: () => _logManualPr(record.templateId),
            ),
          ),
        ],
      ),
    );
  }

  String _format(double value) =>
      value % 1 == 0 ? value.toInt().toString() : value.toStringAsFixed(1);

  String _date(DateTime date) => '${date.day}/${date.month}/${date.year}';

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final tokens = context.appTokens;

    return FutureBuilder<List<SavedExercise>>(
      future: _saved,
      builder: (context, savedSnapshot) {
        if (savedSnapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }

        final saved = savedSnapshot.data ?? const <SavedExercise>[];

        return ListView(
          padding: tokens.screenPadding,
          children: [
            GoalsDashboard(
              repository: widget.repository,
              settingsRepository: widget.settingsRepository,
              revision: widget.goalsRevision,
            ),
            const SizedBox(height: 24),
            if (saved.isEmpty) ...[
              const AppCard(child: Text('No exercises saved yet')),
              const SizedBox(height: 24),
            ],
            const SectionTitle('Progress'),
            const SizedBox(height: 8),
            FutureBuilder<List<WeeklyActivity>>(
              future: _activity,
              builder: (context, snapshot) {
                final activity = snapshot.data ?? const <WeeklyActivity>[];
                return Column(
                  children: [
                    ProgressChart(
                      activity: activity,
                      metric: ActivityMetric.workouts,
                      title: 'Workouts per week',
                      formatter: (value) => value.toInt().toString(),
                    ),
                    const SizedBox(height: 12),
                    ProgressChart(
                      activity: activity,
                      metric: ActivityMetric.volume,
                      title: 'Volume per week (kg)',
                      formatter: _format,
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 24),
            const SectionTitle('Personal records'),
            const SizedBox(height: 8),
            FutureBuilder<List<PersonalRecord>>(
              future: _records,
              builder: (context, snapshot) {
                final records = snapshot.data ?? const <PersonalRecord>[];
                if (records.isEmpty) {
                  return const AppCard(child: Text('No personal records yet'));
                }

                return Column(
                  children: [
                    for (final entry in records.asMap().entries)
                      _buildPrCard(context, entry.key, entry.value, textTheme),
                  ],
                );
              },
            ),
            if (saved.isNotEmpty) ...[
              const SizedBox(height: 24),
              const SectionTitle('Exercise history'),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _selectedId,
                decoration: const InputDecoration(
                  labelText: 'Exercise',
                  border: OutlineInputBorder(),
                ),
                hint: const Text('Select exercise'),
                items: saved
                    .map(
                      (e) => DropdownMenuItem<String>(
                        value: e.id,
                        child: Text('${e.name} · ${e.muscleGroup}'),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) _select(value);
                },
              ),
              const SizedBox(height: 16),
              FutureBuilder<List<SetProgress>>(
                future: _history,
                builder: (context, historySnapshot) {
                  if (historySnapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final history = historySnapshot.data ?? const <SetProgress>[];
                  if (history.isEmpty) {
                    return const AppCard(
                      child: Text('No sets logged for this exercise yet'),
                    );
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ...history.map(
                        (s) => ListTile(
                          title: Text(
                            '${_format(s.weight)} kg × ${s.reps} '
                            '@ RIR ${s.rir}',
                          ),
                          subtitle: Text('${_date(s.date)} · ${s.workoutName}'),
                          trailing: Text(_format(s.volume)),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ],
        );
      },
    );
  }
}

class _ManualPrDialog extends StatefulWidget {
  const _ManualPrDialog({required this.initialRepCount});

  final int initialRepCount;

  @override
  State<_ManualPrDialog> createState() => _ManualPrDialogState();
}

class _ManualPrDialogState extends State<_ManualPrDialog> {
  late int _repCount = widget.initialRepCount == 5 ? 5 : 1;
  final TextEditingController _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final weight = double.tryParse(_controller.text.trim());
    if (weight == null || weight <= 0) {
      setState(() => _error = 'Enter a weight greater than zero');
      return;
    }
    Navigator.of(context).pop((repCount: _repCount, weight: weight));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Log PR'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ChoiceChip(
                key: const Key('manual-pr-reps-1'),
                label: const Text('1RM'),
                selected: _repCount == 1,
                onSelected: (_) => setState(() => _repCount = 1),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                key: const Key('manual-pr-reps-5'),
                label: const Text('5RM'),
                selected: _repCount == 5,
                onSelected: (_) => setState(() => _repCount = 5),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('manual-pr-weight-field'),
            controller: _controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Weight (kg)',
              errorText: _error,
              border: const OutlineInputBorder(),
            ),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('manual-pr-save'),
          onPressed: _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
