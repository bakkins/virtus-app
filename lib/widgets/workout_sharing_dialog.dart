import 'package:flutter/material.dart';
import 'package:virtus_app/models/visibility.dart';

class WorkoutSharingChoice {
  const WorkoutSharingChoice({
    required this.visibility,
    required this.showDetails,
  });

  final ContentVisibility visibility;
  final bool showDetails;
}

Future<WorkoutSharingChoice?> showWorkoutSharingDialog(
  BuildContext context, {
  required ContentVisibility initialVisibility,
  required bool initialShowDetails,
  String title = 'Share workout',
  String confirmLabel = 'Save',
}) {
  return showDialog<WorkoutSharingChoice>(
    context: context,
    builder: (context) => _WorkoutSharingDialog(
      initialVisibility: initialVisibility,
      initialShowDetails: initialShowDetails,
      title: title,
      confirmLabel: confirmLabel,
    ),
  );
}

class _WorkoutSharingDialog extends StatefulWidget {
  const _WorkoutSharingDialog({
    required this.initialVisibility,
    required this.initialShowDetails,
    required this.title,
    required this.confirmLabel,
  });

  final ContentVisibility initialVisibility;
  final bool initialShowDetails;
  final String title;
  final String confirmLabel;

  @override
  State<_WorkoutSharingDialog> createState() => _WorkoutSharingDialogState();
}

class _WorkoutSharingDialogState extends State<_WorkoutSharingDialog> {
  late ContentVisibility _visibility = widget.initialVisibility;
  late bool _showDetails = widget.initialShowDetails;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InputDecorator(
            decoration: const InputDecoration(
              labelText: 'Who can see this workout',
              border: OutlineInputBorder(),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<ContentVisibility>(
                key: const Key('workout-sharing-visibility'),
                value: _visibility,
                isExpanded: true,
                onChanged: (value) {
                  if (value != null) setState(() => _visibility = value);
                },
                items: [
                  for (final option in ContentVisibility.values)
                    DropdownMenuItem(value: option, child: Text(option.label)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            key: const Key('workout-sharing-details'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Show exercise details'),
            subtitle: const Text('People can open the full sets and reps'),
            value: _showDetails,
            onChanged: (value) => setState(() => _showDetails = value),
          ),
          if (_visibility == ContentVisibility.private)
            Text(
              'Private workouts stay on your account only.',
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          key: const Key('workout-sharing-cancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('workout-sharing-confirm'),
          onPressed: () => Navigator.of(context).pop(
            WorkoutSharingChoice(
              visibility: _visibility,
              showDetails: _showDetails,
            ),
          ),
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
