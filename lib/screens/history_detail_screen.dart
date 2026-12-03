import 'package:flutter/material.dart';
import 'package:virtus_app/models/visibility.dart';
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/repositories/workout_repository.dart';
import 'package:virtus_app/theme/theme_extensions.dart';
import 'package:virtus_app/widgets/common/app_card.dart';
import 'package:virtus_app/widgets/workout_sharing_dialog.dart';

class HistoryDetailScreen extends StatefulWidget {
  final Workout workout;
  final WorkoutRepository? repository;

  const HistoryDetailScreen({
    super.key,
    required this.workout,
    this.repository,
  });

  @override
  State<HistoryDetailScreen> createState() => _HistoryDetailScreenState();
}

class _HistoryDetailScreenState extends State<HistoryDetailScreen> {
  late ContentVisibility _visibility = widget.workout.visibility;
  late bool _showDetails = widget.workout.showDetails;
  bool _saving = false;

  Workout get _workout => widget.workout;

  String _weightText(double value) =>
      value % 1 == 0 ? value.toInt().toString() : value.toString();

  Future<void> _editSharing() async {
    final repository = widget.repository;
    if (repository == null) return;

    final choice = await showWorkoutSharingDialog(
      context,
      initialVisibility: _visibility,
      initialShowDetails: _showDetails,
    );
    if (choice == null) return;

    setState(() => _saving = true);
    try {
      await repository.updateWorkoutSharing(
        _workout.id,
        visibility: choice.visibility,
        showDetails: choice.showDetails,
      );
      if (!mounted) return;
      setState(() {
        _visibility = choice.visibility;
        _showDetails = choice.showDetails;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Sharing updated')));
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Could not update sharing')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String get _sharingLabel => switch (_visibility) {
    ContentVisibility.private => 'Private',
    ContentVisibility.friends => 'Friends only',
    ContentVisibility.everyone => 'Everyone',
  };

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = context.appTokens;
    final date = MaterialLocalizations.of(
      context,
    ).formatMediumDate(_workout.date);
    final canEditSharing = widget.repository != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(_workout.name),
        actions: [
          if (canEditSharing)
            IconButton(
              key: const Key('workout-sharing-button'),
              icon: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      _visibility == ContentVisibility.private
                          ? Icons.lock_outline
                          : Icons.ios_share,
                    ),
              tooltip: 'Sharing',
              onPressed: _saving ? null : _editSharing,
            ),
        ],
      ),
      body: ListView(
        padding: tokens.screenPadding,
        children: [
          Text(date, style: TextStyle(color: colorScheme.onSurfaceVariant)),
          if (canEditSharing) ...[
            SizedBox(height: tokens.spacing.xs),
            Text(
              _showDetails
                  ? 'Shared with: $_sharingLabel · details visible'
                  : 'Shared with: $_sharingLabel · summary only',
              key: const Key('workout-sharing-summary'),
              style: TextStyle(color: colorScheme.onSurfaceVariant),
            ),
          ],
          SizedBox(height: tokens.spacing.sm),
          for (final exercise in _workout.exercises)
            AppSurface(
              margin: EdgeInsets.only(bottom: tokens.spacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    exercise.name,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  SizedBox(height: tokens.spacing.md),
                  for (int i = 0; i < exercise.sets.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        '${i + 1}. ${_weightText(exercise.sets[i].weight)} kg × '
                        '${exercise.sets[i].reps} reps @ RIR ${exercise.sets[i].rir}',
                        style: TextStyle(color: colorScheme.onSurfaceVariant),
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
