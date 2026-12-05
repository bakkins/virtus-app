import 'package:flutter/material.dart';
import 'package:virtus_app/models/exercise.dart';
import 'package:virtus_app/theme/theme_extensions.dart';
import 'package:virtus_app/widgets/common/app_card.dart';

class TodayPlanCard extends StatelessWidget {
  const TodayPlanCard({
    super.key,
    required this.exercises,
    required this.date,
    this.name,
    this.onRename,
  });

  final List<Exercise> exercises;
  final DateTime date;
  final String? name;
  final VoidCallback? onRename;

  int get _totalSets =>
      exercises.fold(0, (total, exercise) => total + exercise.sets.length);

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final tokens = context.appTokens;
    final scheme = Theme.of(context).colorScheme;

    return AppCard(
      margin: EdgeInsets.fromLTRB(
        tokens.spacing.lg,
        tokens.spacing.lg,
        tokens.spacing.lg,
        tokens.spacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.calendar_today, size: tokens.iconSize.medium),
              SizedBox(width: tokens.spacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Today's plan", style: textTheme.titleMedium),
                    if (name?.trim().isNotEmpty == true)
                      Text(
                        name!,
                        style: textTheme.bodySmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                    Text(
                      '${date.day}/${date.month}/${date.year}',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (onRename != null)
                IconButton(
                  key: const Key('rename-workout-button'),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  tooltip: 'Rename workout',
                  onPressed: onRename,
                ),
            ],
          ),
          SizedBox(height: tokens.spacing.sm),
          if (exercises.isEmpty)
            const Text('No exercises planned yet')
          else ...[
            Text(
              '${exercises.length} '
              '${exercises.length == 1 ? 'exercise' : 'exercises'} · '
              '$_totalSets ${_totalSets == 1 ? 'set' : 'sets'}',
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
            SizedBox(height: tokens.spacing.xs),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final exercise in exercises) ...[
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: tokens.spacing.sm,
                        vertical: tokens.spacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest,
                        borderRadius: tokens.smallRadius,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.fitness_center,
                            size: tokens.iconSize.small,
                            color: scheme.onSurfaceVariant,
                          ),
                          SizedBox(width: tokens.spacing.xs),
                          Text(exercise.name),
                          SizedBox(width: tokens.spacing.xs),
                          Text(
                            '${exercise.sets.length} '
                            '${exercise.sets.length == 1 ? 'set' : 'sets'}',
                            style: TextStyle(
                              fontSize: 12,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: tokens.spacing.sm),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
