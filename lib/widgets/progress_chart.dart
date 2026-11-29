import 'package:flutter/material.dart';
import 'package:virtus_app/repositories/statistics_repository.dart';
import 'package:virtus_app/theme/theme_extensions.dart';
import 'package:virtus_app/widgets/common/app_card.dart';

enum ActivityMetric { workouts, volume }

class ProgressChart extends StatelessWidget {
  const ProgressChart({
    super.key,
    required this.activity,
    required this.metric,
    required this.title,
    required this.formatter,
  });

  final List<WeeklyActivity> activity;
  final ActivityMetric metric;
  final String title;
  final String Function(double value) formatter;

  double _value(WeeklyActivity item) => metric == ActivityMetric.workouts
      ? item.workouts.toDouble()
      : item.volume;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.appTokens;
    final values = activity.map(_value).toList();
    final peak = values.isEmpty ? 0.0 : values.reduce((a, b) => a > b ? a : b);
    final scale = peak <= 0 ? 1.0 : peak;
    final color = metric == ActivityMetric.workouts
        ? theme.colorScheme.primary
        : theme.colorScheme.tertiary;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                metric == ActivityMetric.workouts
                    ? Icons.fitness_center
                    : Icons.monitor_weight,
                size: tokens.iconSize.medium,
              ),
              SizedBox(width: tokens.spacing.sm),
              Text(title, style: theme.textTheme.titleMedium),
            ],
          ),
          SizedBox(height: tokens.spacing.lg),
          if (activity.isEmpty)
            const Text('No activity yet')
          else
            SizedBox(
              height: 150,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < activity.length; i++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                              formatter(values[i]),
                              key: Key('activity-${metric.name}-value-$i'),
                              style: theme.textTheme.labelSmall,
                            ),
                            SizedBox(height: tokens.spacing.xs),
                            Container(
                              key: Key('activity-${metric.name}-bar-$i'),
                              height: 4 + (values[i] / scale) * 70,
                              decoration: BoxDecoration(
                                color: color,
                                borderRadius: BorderRadius.circular(
                                  tokens.radius.tiny,
                                ),
                              ),
                            ),
                            SizedBox(height: tokens.spacing.xs),
                            Text(
                              '${activity[i].weekStart.day}/'
                              '${activity[i].weekStart.month}',
                              style: theme.textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
