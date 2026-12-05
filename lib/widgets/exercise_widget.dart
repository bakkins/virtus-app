import 'package:flutter/material.dart';
import 'package:virtus_app/models/exercise.dart';
import 'package:virtus_app/models/exercise_type.dart';
import 'package:virtus_app/models/workout_set.dart';
import 'package:virtus_app/repositories/statistics_repository.dart';
import 'package:virtus_app/state/workout_controller.dart';
import 'package:virtus_app/theme/theme_extensions.dart';
import 'package:virtus_app/widgets/common/app_card.dart';
import 'package:virtus_app/widgets/common/number_field.dart';

class ExerciseWidget extends StatelessWidget {
  final Exercise exercise;
  final WorkoutController controller;
  final int index;

  const ExerciseWidget({
    super.key,
    required this.exercise,
    required this.controller,
    required this.index,
  });

  String _weightText(double value) =>
      value % 1 == 0 ? value.toInt().toString() : value.toString();

  String get _weightLabel => switch (exercise.exerciseType) {
    ExerciseType.bodyweight => 'added',
    ExerciseType.assisted => 'assist',
    ExerciseType.weighted => 'kg',
  };

  String _dateText(DateTime date) => '${date.day}/${date.month}/${date.year}';

  String _hintText(SetHint hint) =>
      'Last: ${_weightText(hint.weight)} kg × ${hint.reps} @ RIR ${hint.rir}';

  void _onChanged(int setIndex, {double? weight, int? reps, int? rir}) {
    controller.updateSet(index, setIndex, weight: weight, reps: reps, rir: rir);
  }

  Future<bool> _confirmDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete exercise?'),
        content: Text('Delete "${exercise.name}" and all its sets?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = context.appTokens;
    final sets = exercise.sets;

    return AppSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  exercise.name,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
              ReorderableDragStartListener(
                index: index,
                child: Icon(
                  Icons.drag_handle,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline),
                color: colorScheme.error,
                onPressed: () async {
                  if (await _confirmDelete(context)) {
                    controller.removeExercise(index);
                  }
                },
              ),
            ],
          ),
          SizedBox(height: tokens.spacing.md),
          FutureBuilder<LastSession?>(
            future: controller.lastSessionFor(exercise.name),
            builder: (context, snapshot) {
              final session = snapshot.data;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (session != null) ...[
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Last time: ${_dateText(session.date)} · '
                            '${session.workoutName}',
                            style: TextStyle(
                              fontSize: 12,
                              color: colorScheme.onSurfaceVariant,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        TextButton.icon(
                          key: ValueKey('use-last-time-$index'),
                          icon: Icon(Icons.replay, size: tokens.iconSize.small),
                          label: const Text('Use last time'),
                          onPressed: () =>
                              controller.applyLastSession(index, session),
                        ),
                      ],
                    ),
                    SizedBox(height: tokens.spacing.sm),
                  ],
                  for (int i = 0; i < sets.length; i++)
                    _setRow(
                      colorScheme: colorScheme,
                      setIndex: i,
                      set: sets[i],
                      hint: session != null && i < session.sets.length
                          ? session.sets[i]
                          : null,
                      context: context,
                    ),
                  SizedBox(height: tokens.spacing.sm),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        final hint =
                            session != null && session.sets.length > sets.length
                            ? session.sets[sets.length]
                            : null;
                        controller.addSet(index, hint: hint);
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Add set'),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _setRow({
    required ColorScheme colorScheme,
    required int setIndex,
    required WorkoutSet set,
    required SetHint? hint,
    required BuildContext context,
  }) {
    final tokens = context.appTokens;

    return Padding(
      key: ObjectKey(set),
      padding: EdgeInsets.only(bottom: tokens.spacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '${setIndex + 1}',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              SizedBox(width: tokens.spacing.sm),
              Expanded(
                child: NumberField(
                  fieldKey: Key('weight-$index-$setIndex'),
                  initial: set.weight == 0 ? '' : _weightText(set.weight),
                  label: _weightLabel,
                  decimal: true,
                  onChanged: (value) {
                    _onChanged(setIndex, weight: double.tryParse(value) ?? 0);
                  },
                ),
              ),
              SizedBox(width: tokens.spacing.sm),
              Expanded(
                child: NumberField(
                  fieldKey: Key('reps-$index-$setIndex'),
                  initial: set.reps == 0 ? '' : set.reps.toString(),
                  label: 'reps',
                  decimal: false,
                  onChanged: (value) {
                    _onChanged(setIndex, reps: int.tryParse(value) ?? 0);
                  },
                ),
              ),
              SizedBox(width: tokens.spacing.sm),
              Expanded(
                child: NumberField(
                  fieldKey: Key('rir-$index-$setIndex'),
                  initial: set.rir.toString(),
                  label: 'rir',
                  decimal: false,
                  onChanged: (value) {
                    _onChanged(setIndex, rir: int.tryParse(value) ?? 0);
                  },
                ),
              ),
              SizedBox(width: tokens.spacing.xs),
              IconButton(
                icon: Icon(Icons.delete_outline, size: tokens.iconSize.large),
                color: colorScheme.error,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                onPressed: () async {
                  if (exercise.sets.length == 1) {
                    if (await _confirmDelete(context)) {
                      controller.removeExercise(index);
                    }
                  } else {
                    controller.removeSet(index, setIndex);
                  }
                },
              ),
            ],
          ),
          if (hint != null)
            Padding(
              padding: EdgeInsets.only(top: tokens.spacing.xs, left: 24),
              child: Text(
                _hintText(hint),
                key: ValueKey('last-hint-$index-$setIndex'),
                style: TextStyle(
                  fontSize: 11,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
