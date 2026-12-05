import 'package:flutter/material.dart';

class FinishWorkoutDialog extends StatelessWidget {
  const FinishWorkoutDialog({
    super.key,
    required this.exerciseCount,
    required this.setCount,
  });

  final int exerciseCount;
  final int setCount;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Finish workout?'),
      content: Text(
        '$exerciseCount ${exerciseCount == 1 ? 'exercise' : 'exercises'} · '
        '$setCount ${setCount == 1 ? 'set' : 'sets'}\n\n'
        'This saves the workout to history and starts a new draft.',
      ),
      actions: [
        TextButton(
          key: const Key('finish-workout-cancel'),
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Keep editing'),
        ),
        FilledButton(
          key: const Key('finish-workout-confirm'),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Finish'),
        ),
      ],
    );
  }
}
