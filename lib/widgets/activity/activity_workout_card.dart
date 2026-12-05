import 'package:flutter/material.dart';
import 'package:virtus_app/models/activity.dart';
import 'package:virtus_app/utils/formatters.dart';
import 'package:virtus_app/widgets/activity/activity_actor_header.dart';
import 'package:virtus_app/widgets/common/app_card.dart';

class ActivityWorkoutCard extends StatelessWidget {
  const ActivityWorkoutCard({
    super.key,
    required this.workout,
    required this.opening,
    required this.onTapActor,
    required this.onTapWorkout,
    required this.onToggleLike,
    required this.onTapComments,
  });

  final ActivityWorkout workout;
  final bool opening;
  final VoidCallback onTapActor;
  final VoidCallback onTapWorkout;
  final VoidCallback onToggleLike;
  final VoidCallback onTapComments;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final date = formatDate(context, workout.date);

    return AppCard(
      margin: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ActivityActorHeader(
            actor: workout.actor,
            detail: date,
            onTap: onTapActor,
          ),
          const SizedBox(height: 10),
          InkWell(
            key: ValueKey('activity-workout-${workout.id}'),
            onTap: onTapWorkout,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    workout.name,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${workout.exerciseCount} exercises · '
                    '${workout.setCount} sets · '
                    '${formatVolume(workout.totalVolume)} kg',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              IconButton(
                key: ValueKey('activity-like-${workout.id}'),
                icon: Icon(
                  workout.likedByMe ? Icons.favorite : Icons.favorite_border,
                ),
                color: workout.likedByMe ? scheme.primary : null,
                tooltip: workout.likedByMe ? 'Unlike' : 'Like',
                onPressed: onToggleLike,
              ),
              Text(
                '${workout.likeCount}',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(width: 8),
              IconButton(
                key: ValueKey('activity-comments-${workout.id}'),
                icon: const Icon(Icons.mode_comment_outlined),
                tooltip: 'Comments',
                onPressed: onTapComments,
              ),
              Text(
                '${workout.commentCount}',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              const Spacer(),
              if (opening)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else if (!workout.showDetails)
                Icon(
                  Icons.lock_outline,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
