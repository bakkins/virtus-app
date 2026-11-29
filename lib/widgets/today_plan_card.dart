import 'package:flutter/material.dart';
import 'package:virtus_app/models/exercise.dart';
import 'package:virtus_app/theme/theme_extensions.dart';
import 'package:virtus_app/widgets/common/app_card.dart';

class TodayPlanCard extends StatelessWidget {
  const TodayPlanCard({super.key, required this.exercises, required this.date});

  final List<Exercise> exercises;
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final tokens = context.appTokens;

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
              Text("Today's plan", style: textTheme.titleMedium),
            ],
          ),
          SizedBox(height: tokens.spacing.xs),
          Text(
            '${date.day}/${date.month}/${date.year}',
            style: textTheme.bodySmall,
          ),
          SizedBox(height: tokens.spacing.md),
          if (exercises.isEmpty)
            const Text('No exercises planned yet')
          else
            ...exercises.map(
              (exercise) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Icon(Icons.fitness_center, size: tokens.iconSize.small),
                    SizedBox(width: tokens.spacing.sm),
                    Expanded(child: Text(exercise.name)),
                    Text(
                      '${exercise.sets.length} '
                      '${exercise.sets.length == 1 ? 'set' : 'sets'}',
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
