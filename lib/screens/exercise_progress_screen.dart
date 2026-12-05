import 'package:flutter/material.dart';
import 'package:virtus_app/models/progression.dart';
import 'package:virtus_app/screens/muscle_group_progress_screen.dart'
    show statusColor;
import 'package:virtus_app/theme/theme_extensions.dart';
import 'package:virtus_app/widgets/common/app_card.dart';

enum _Timeframe {
  month1('1M'),
  month3('3M'),
  month6('6M'),
  year1('1Y'),
  year2('2Y'),
  all('ALL');

  const _Timeframe(this.label);
  final String label;
}

enum _MetricMode { strength, volume, both }

class ExerciseProgressScreen extends StatefulWidget {
  const ExerciseProgressScreen({super.key, required this.progress});

  final ExerciseProgress progress;

  @override
  State<ExerciseProgressScreen> createState() => _ExerciseProgressScreenState();
}

class _ExerciseProgressScreenState extends State<ExerciseProgressScreen> {
  _Timeframe _timeframe = _Timeframe.month3;
  _MetricMode _metric = _MetricMode.strength;

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTokens;
    final scheme = Theme.of(context).colorScheme;
    final buckets = _buckets(widget.progress.sessions, _timeframe);

    return Scaffold(
      appBar: AppBar(title: Text(widget.progress.name)),
      body: ListView(
        key: const Key('exercise-progress-list'),
        padding: tokens.screenPadding,
        children: [
          _SummaryCard(progress: widget.progress),
          const SizedBox(height: 16),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final timeframe in _Timeframe.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      key: Key('timeframe-${timeframe.label.toLowerCase()}'),
                      label: Text(timeframe.label),
                      selected: _timeframe == timeframe,
                      onSelected: (_) => setState(() => _timeframe = timeframe),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SegmentedButton<_MetricMode>(
            key: const Key('metric-switcher'),
            segments: const [
              ButtonSegment(
                value: _MetricMode.strength,
                label: Text('Strength'),
              ),
              ButtonSegment(value: _MetricMode.volume, label: Text('Volume')),
              ButtonSegment(value: _MetricMode.both, label: Text('Both')),
            ],
            selected: {_metric},
            onSelectionChanged: (selection) {
              setState(() => _metric = selection.first);
            },
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _metric == _MetricMode.strength
                      ? 'Strength (kg e1RM)'
                      : _metric == _MetricMode.volume
                      ? 'Volume'
                      : 'Strength and volume',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 16),
                if (buckets.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(child: Text('No sessions in this timeframe')),
                  )
                else
                  _ProgressionChart(
                    buckets: buckets,
                    metric: _metric,
                    status: widget.progress.status,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Sessions',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                for (final session in widget.progress.sessions.reversed.take(8))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            session.workoutName,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          '${session.strength.toStringAsFixed(1)} e1RM',
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<_ChartBucket> _buckets(
    List<ExerciseSession> sessions,
    _Timeframe timeframe,
  ) {
    final now = DateTime.now();
    final cutoff = switch (timeframe) {
      _Timeframe.month1 => now.subtract(const Duration(days: 30)),
      _Timeframe.month3 => now.subtract(const Duration(days: 90)),
      _Timeframe.month6 => now.subtract(const Duration(days: 182)),
      _Timeframe.year1 => now.subtract(const Duration(days: 365)),
      _Timeframe.year2 => now.subtract(const Duration(days: 730)),
      _Timeframe.all => null,
    };

    final filtered = [
      for (final session in sessions)
        if (cutoff == null || !session.date.isBefore(cutoff)) session,
    ];
    if (filtered.isEmpty) return const [];

    final buckets = <String, _ChartBucket>{};
    for (final session in filtered) {
      final key = switch (timeframe) {
        _Timeframe.month1 || _Timeframe.month3 =>
          '${session.workoutId}-${session.date.toIso8601String()}',
        _Timeframe.month6 => _weekKey(session.date),
        _Timeframe.year1 ||
        _Timeframe.year2 ||
        _Timeframe.all => '${session.date.year}-${session.date.month}',
      };
      final label = switch (timeframe) {
        _Timeframe.month1 ||
        _Timeframe.month3 => '${session.date.day}/${session.date.month}',
        _Timeframe.month6 => '${session.date.day}/${session.date.month}',
        _Timeframe.year1 || _Timeframe.year2 || _Timeframe.all =>
          '${session.date.month}/${session.date.year.toString().substring(2)}',
      };
      final existing = buckets[key];
      if (existing == null) {
        buckets[key] = _ChartBucket(
          label: label,
          strength: session.strength,
          volume: session.volume,
        );
      } else {
        buckets[key] = _ChartBucket(
          label: existing.label,
          strength: session.strength > existing.strength
              ? session.strength
              : existing.strength,
          volume: session.volume > existing.volume
              ? session.volume
              : existing.volume,
        );
      }
    }

    final result = buckets.values.toList();
    if (timeframe == _Timeframe.all && result.length > 36) {
      return result.sublist(result.length - 36);
    }
    return result;
  }

  String _weekKey(DateTime date) {
    final monday = date.subtract(Duration(days: date.weekday - 1));
    return '${monday.year}-${monday.month}-${monday.day}';
  }
}

class _ChartBucket {
  const _ChartBucket({
    required this.label,
    required this.strength,
    required this.volume,
  });

  final String label;
  final double strength;
  final double volume;
}

class _ProgressionChart extends StatelessWidget {
  const _ProgressionChart({
    required this.buckets,
    required this.metric,
    required this.status,
  });

  final List<_ChartBucket> buckets;
  final _MetricMode metric;
  final ProgressionStatus status;

  @override
  Widget build(BuildContext context) {
    final maxStrength = buckets.fold<double>(
      0,
      (max, bucket) => bucket.strength > max ? bucket.strength : max,
    );
    final maxVolume = buckets.fold<double>(
      0,
      (max, bucket) => bucket.volume > max ? bucket.volume : max,
    );

    return SizedBox(
      height: 220,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var index = 0; index < buckets.length; index++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: _ChartBar(
                  bucket: buckets[index],
                  metric: metric,
                  maxStrength: maxStrength,
                  maxVolume: maxVolume,
                  status: status,
                  showLabel:
                      buckets.length <= 8 ||
                      index % (buckets.length / 6).ceil() == 0,
                  index: index,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ChartBar extends StatelessWidget {
  const _ChartBar({
    required this.bucket,
    required this.metric,
    required this.maxStrength,
    required this.maxVolume,
    required this.status,
    required this.showLabel,
    required this.index,
  });

  final _ChartBucket bucket;
  final _MetricMode metric;
  final double maxStrength;
  final double maxVolume;
  final ProgressionStatus status;
  final bool showLabel;
  final int index;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final strengthHeight = maxStrength <= 0
        ? 0.0
        : (bucket.strength / maxStrength) * 130;
    final volumeHeight = maxVolume <= 0
        ? 0.0
        : (bucket.volume / maxVolume) * 130;
    final tooltip = StringBuffer(bucket.label)
      ..write('\nStrength: ${bucket.strength.toStringAsFixed(1)} kg')
      ..write('\nVolume: ${bucket.volume.toStringAsFixed(1)}')
      ..write('\nStatus: ${status.label}');
    final color = switch (status) {
      ProgressionStatus.progressing => scheme.primary,
      ProgressionStatus.holding => scheme.tertiary,
      ProgressionStatus.falling => scheme.error,
      ProgressionStatus.newLift => scheme.outline,
    };

    Widget bar(double height) => Container(
      width: 10,
      height: 4 + height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(3),
      ),
    );

    return Tooltip(
      key: Key('exercise-progress-bar-$index'),
      triggerMode: TooltipTriggerMode.tap,
      message: tooltip.toString(),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (metric != _MetricMode.volume) bar(strengthHeight),
              if (metric == _MetricMode.both) const SizedBox(width: 3),
              if (metric != _MetricMode.strength) bar(volumeHeight),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            showLabel ? bucket.label : '',
            style: TextStyle(fontSize: 9, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.progress});

  final ExerciseProgress progress;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final latest = progress.latest;
    final previous = progress.previous;
    final strengthChange = progress.strengthChangePercent;
    final rirChange = latest != null && previous != null
        ? latest.avgRir - previous.avgRir
        : null;
    final repsChange = latest != null && previous != null
        ? latest.avgReps - previous.avgReps
        : null;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  progress.status.label,
                  key: const Key('exercise-progress-status'),
                  style: TextStyle(
                    color: statusColor(progress.status, scheme),
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (strengthChange != null)
                Text(
                  '${strengthChange >= 0 ? '+' : ''}'
                  '${strengthChange.toStringAsFixed(1)}%',
                  style: TextStyle(
                    color: statusColor(progress.status, scheme),
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          _SummaryRow(
            label: 'Strength',
            value: latest == null
                ? '—'
                : '${latest.strength.toStringAsFixed(1)} kg e1RM',
            previous: previous?.strength.toStringAsFixed(1),
          ),
          _SummaryRow(
            label: 'Volume',
            value: latest == null ? '—' : latest.volume.toStringAsFixed(0),
            previous: previous?.volume.toStringAsFixed(0),
          ),
          _SummaryRow(
            label: 'Avg RIR',
            value: latest == null ? '—' : latest.avgRir.toStringAsFixed(1),
            previous: previous?.avgRir.toStringAsFixed(1),
            change: rirChange,
          ),
          _SummaryRow(
            label: 'Avg reps',
            value: latest == null ? '—' : latest.avgReps.toStringAsFixed(1),
            previous: previous?.avgReps.toStringAsFixed(1),
            change: repsChange,
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.previous,
    this.change,
  });

  final String label;
  final String value;
  final String? previous;
  final double? change;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
          ),
          Text(value),
          if (previous != null) ...[
            const SizedBox(width: 8),
            Text(
              '(prev $previous)',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
            ),
          ],
          if (change != null) ...[
            const SizedBox(width: 8),
            Text(
              '${change! >= 0 ? '+' : ''}${change!.toStringAsFixed(1)}',
              style: TextStyle(
                color: change! >= 0 ? scheme.primary : scheme.error,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
