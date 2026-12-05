import 'package:flutter/material.dart';
import 'package:virtus_app/widgets/common/app_card.dart';

class RecordCardData {
  const RecordCardData({
    required this.exerciseName,
    required this.setCount,
    required this.bestE1rm,
    required this.bestE1rmDetail,
    required this.topSet,
    required this.topSetDetail,
    required this.bestVolume,
    required this.bestVolumeDetail,
    required this.bestReps,
    required this.bestRepsDetail,
    this.manualPr,
    this.recordKey,
    this.manualPrKey,
    this.addManualPrKey,
    this.deleteManualPrKey,
  });

  final String exerciseName;
  final int setCount;
  final String bestE1rm;
  final String bestE1rmDetail;
  final String topSet;
  final String topSetDetail;
  final String bestVolume;
  final String bestVolumeDetail;
  final String bestReps;
  final String bestRepsDetail;
  final String? manualPr;
  final Key? recordKey;
  final Key? manualPrKey;
  final Key? addManualPrKey;
  final Key? deleteManualPrKey;
}

class PersonalRecordCard extends StatelessWidget {
  const PersonalRecordCard({
    super.key,
    required this.data,
    this.onAddManualPr,
    this.onDeleteManualPr,
  });

  final RecordCardData data;
  final VoidCallback? onAddManualPr;
  final VoidCallback? onDeleteManualPr;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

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
      key: data.recordKey,
      margin: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            data.exerciseName,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${data.setCount} ${data.setCount == 1 ? 'set' : 'sets'} logged',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              metric('Best e1RM', data.bestE1rm, data.bestE1rmDetail),
              metric('Top set', data.topSet, data.topSetDetail),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              metric('Best volume', data.bestVolume, data.bestVolumeDetail),
              metric('Most reps', data.bestReps, data.bestRepsDetail),
            ],
          ),
          if (data.manualPr != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    data.manualPr!,
                    key: data.manualPrKey,
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                IconButton(
                  key: data.deleteManualPrKey,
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
                key: data.addManualPrKey,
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
