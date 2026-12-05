import 'package:flutter/material.dart';
import 'package:virtus_app/models/activity.dart';
import 'package:virtus_app/utils/formatters.dart';
import 'package:virtus_app/widgets/activity/activity_actor_header.dart';
import 'package:virtus_app/widgets/common/app_card.dart';

class ActivityRecordCard extends StatelessWidget {
  const ActivityRecordCard({
    super.key,
    required this.record,
    required this.onTapActor,
  });

  final ActivityRecord record;
  final VoidCallback onTapActor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return AppCard(
      margin: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ActivityActorHeader(actor: record.actor, onTap: onTapActor),
          const SizedBox(height: 10),
          Text(
            '${record.exerciseName} PR',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Best e1RM ${formatWeight(record.bestE1rm)} kg '
            '(${formatWeight(record.bestE1rmWeight)} × ${record.bestE1rmReps})',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          Text(
            'Top set ${formatWeight(record.bestWeight)} kg × '
            '${record.bestWeightReps}',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
