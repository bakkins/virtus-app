import 'package:flutter/material.dart';
import 'package:virtus_app/repositories/statistics_repository.dart';
import 'package:virtus_app/widgets/common/app_card.dart';

class PersonalRecordCard extends StatelessWidget {
  const PersonalRecordCard({
    super.key,
    required this.record,
    this.onAddManualPr,
    this.onDeleteManualPr,
  });

  final PersonalRecord record;
  final VoidCallback? onAddManualPr;
  final VoidCallback? onDeleteManualPr;

  String _weight(double value) =>
      value % 1 == 0 ? value.toInt().toString() : value.toStringAsFixed(1);

  String _volume(double value) =>
      value % 1 == 0 ? value.toInt().toString() : value.toStringAsFixed(0);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final manual = record.manualPr;

    Widget metric(String label, String value, String detail) {
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 2),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
            Text(
              detail,
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      );
    }

    return AppCard(
      key: ValueKey('personal-record-${record.templateId}'),
      margin: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            record.exerciseName,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${record.setCount} ${record.setCount == 1 ? 'set' : 'sets'} logged',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              metric(
                'Best e1RM',
                '${_weight(record.bestEstimatedOneRm.estimatedOneRm)} kg',
                '${_weight(record.bestEstimatedOneRm.weight)} × '
                    '${record.bestEstimatedOneRm.reps}',
              ),
              metric(
                'Top set',
                '${_weight(record.bestWeight.weight)} kg',
                '${record.bestWeight.reps} reps',
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              metric(
                'Best volume',
                '${_volume(record.bestVolume.volume)} kg',
                '${_weight(record.bestVolume.weight)} × '
                    '${record.bestVolume.reps}',
              ),
              metric(
                'Most reps',
                '${record.bestReps.reps}',
                '@ ${_weight(record.bestReps.weight)} kg',
              ),
            ],
          ),
          if (manual != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Manual ${manual.repCount}RM: '
                    '${_weight(manual.weight)} kg',
                    key: ValueKey('manual-pr-${record.templateId}'),
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                IconButton(
                  key: ValueKey('delete-manual-pr-${record.templateId}'),
                  icon: const Icon(Icons.delete_outline, size: 18),
                  tooltip: 'Delete manual PR',
                  onPressed: onDeleteManualPr,
                ),
              ],
            ),
          ],
          if (onAddManualPr != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                key: ValueKey('add-manual-pr-${record.templateId}'),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Log manual PR'),
                onPressed: onAddManualPr,
              ),
            ),
        ],
      ),
    );
  }
}
