import 'package:flutter/material.dart';
import 'package:virtus_app/data/pr_tracking.dart';
import 'package:virtus_app/repositories/statistics_repository.dart';
import 'package:virtus_app/theme/theme_extensions.dart';

class TrackedPrsScreen extends StatefulWidget {
  const TrackedPrsScreen({super.key, required this.repository});

  final StatisticsRepository repository;

  @override
  State<TrackedPrsScreen> createState() => _TrackedPrsScreenState();
}

class _TrackedPrsScreenState extends State<TrackedPrsScreen> {
  List<SavedExercise> _exercises = const [];
  Set<String> _selected = const {};
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final exercises = await widget.repository.savedExercises();
      final tracked = await widget.repository.trackedPrExercises();
      if (!mounted) return;
      final available = {
        for (final exercise in exercises) normalizeExerciseName(exercise.name),
      };
      setState(() {
        _exercises = exercises;
        _selected = tracked.intersection(available);
        _loading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load your exercises.';
      });
    }
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.repository.saveTrackedPrExercises(_selected);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on Object {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not save your tracked exercises.';
      });
    }
  }

  void _setTracked(String normalizedName, bool tracked) {
    setState(() {
      if (tracked) {
        _selected = {..._selected, normalizedName};
      } else {
        _selected = {..._selected}..remove(normalizedName);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTokens;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tracked exercises'),
        actions: [
          IconButton(
            key: const Key('tracked-prs-save'),
            icon: const Icon(Icons.check),
            tooltip: 'Save tracked exercises',
            onPressed: _loading || _saving ? null : _save,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _exercises.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Add exercises to a workout before choosing which personal '
                  'records to track.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView(
              key: const Key('tracked-prs-list'),
              padding: tokens.screenPadding,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${_selected.length} of ${_exercises.length} tracked',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    TextButton(
                      key: const Key('tracked-prs-select-all'),
                      onPressed: () => setState(
                        () => _selected = {
                          for (final exercise in _exercises)
                            normalizeExerciseName(exercise.name),
                        },
                      ),
                      child: const Text('Select all'),
                    ),
                    TextButton(
                      key: const Key('tracked-prs-clear'),
                      onPressed: () =>
                          setState(() => _selected = const <String>{}),
                      child: const Text('Clear'),
                    ),
                  ],
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _error!,
                    key: const Key('tracked-prs-status'),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                for (final exercise in _exercises)
                  CheckboxListTile(
                    key: ValueKey(
                      'tracked-pr-${normalizeExerciseName(exercise.name)}',
                    ),
                    value: _selected.contains(
                      normalizeExerciseName(exercise.name),
                    ),
                    onChanged: _saving
                        ? null
                        : (value) => _setTracked(
                            normalizeExerciseName(exercise.name),
                            value ?? false,
                          ),
                    title: Text(exercise.name),
                    subtitle: Text(exercise.muscleGroup),
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                  ),
                const SizedBox(height: 12),
                Text(
                  'Only tracked exercises appear on the personal records '
                  'screen. Tracking is stored on this device.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
    );
  }
}
