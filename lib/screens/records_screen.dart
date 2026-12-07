import 'package:flutter/material.dart';
import 'package:virtus_app/repositories/statistics_repository.dart';
import 'package:virtus_app/screens/tracked_prs_screen.dart';
import 'package:virtus_app/theme/theme_extensions.dart';
import 'package:virtus_app/utils/formatters.dart';
import 'package:virtus_app/widgets/personal_record_card.dart';

class RecordsScreen extends StatefulWidget {
  const RecordsScreen({super.key, required this.repository, this.onChanged});

  final StatisticsRepository repository;
  final VoidCallback? onChanged;

  @override
  State<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends State<RecordsScreen> {
  late Future<List<PersonalRecord>> _records = widget.repository
      .personalRecords();

  void _refresh() {
    setState(() {
      _records = widget.repository.personalRecords();
    });
  }

  Future<void> _addManualPr(PersonalRecord record) async {
    final input = await showDialog<({int repCount, double weight})>(
      context: context,
      builder: (_) => _ManualPrDialog(exerciseName: record.exerciseName),
    );
    if (input == null) return;

    await widget.repository.addManualPr(
      templateId: record.templateId,
      repCount: input.repCount,
      weight: input.weight,
    );
    if (!mounted) return;
    _refresh();
    widget.onChanged?.call();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Manual PR saved')));
  }

  Future<void> _deleteManualPr(PersonalRecord record) async {
    final manual = record.manualPr;
    if (manual == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete manual PR?'),
        content: Text(
          'Remove the manual ${manual.repCount}RM for '
          '"${record.exerciseName}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await widget.repository.deleteManualPr(manual.id);
    if (!mounted) return;
    _refresh();
    widget.onChanged?.call();
  }

  RecordCardData _recordData(PersonalRecord record) {
    final manual = record.manualPr;
    return RecordCardData(
      exerciseName: record.exerciseName,
      setCount: record.setCount,
      bestWeight: '${formatWeight(record.bestWeight.weight)} kg',
      bestReps: '${record.bestWeight.reps} reps',
      manualPr: manual == null
          ? null
          : 'Manual ${manual.repCount}RM: ${formatWeight(manual.weight)} kg',
      recordKey: ValueKey('personal-record-${record.templateId}'),
      manualPrKey: ValueKey('manual-pr-${record.templateId}'),
      addManualPrKey: ValueKey('add-manual-pr-${record.templateId}'),
      deleteManualPrKey: ValueKey('delete-manual-pr-${record.templateId}'),
    );
  }

  Future<void> _manageTrackedExercises() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => TrackedPrsScreen(repository: widget.repository),
      ),
    );
    if (changed != true || !mounted) return;
    _refresh();
    widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTokens;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Personal records'),
        actions: [
          IconButton(
            key: const Key('manage-tracked-prs'),
            icon: const Icon(Icons.tune),
            tooltip: 'Tracked exercises',
            onPressed: _manageTrackedExercises,
          ),
        ],
      ),
      body: FutureBuilder<List<PersonalRecord>>(
        future: _records,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(child: Text('Could not load records'));
          }

          final records = snapshot.data ?? const <PersonalRecord>[];
          if (records.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'No tracked exercises have logged sets yet. Use the '
                      'tune icon to choose which exercises to track.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      key: const Key('manage-tracked-prs-empty'),
                      icon: const Icon(Icons.tune),
                      label: const Text('Choose exercises'),
                      onPressed: _manageTrackedExercises,
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView(
            key: const Key('records-list'),
            padding: tokens.screenPadding,
            children: [
              for (final record in records)
                PersonalRecordCard(
                  data: _recordData(record),
                  onAddManualPr: () => _addManualPr(record),
                  onDeleteManualPr: record.manualPr == null
                      ? null
                      : () => _deleteManualPr(record),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _ManualPrDialog extends StatefulWidget {
  const _ManualPrDialog({required this.exerciseName});

  final String exerciseName;

  @override
  State<_ManualPrDialog> createState() => _ManualPrDialogState();
}

class _ManualPrDialogState extends State<_ManualPrDialog> {
  final TextEditingController _reps = TextEditingController(text: '1');
  final TextEditingController _weight = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _reps.dispose();
    _weight.dispose();
    super.dispose();
  }

  void _save() {
    final reps = int.tryParse(_reps.text.trim());
    final weight = double.tryParse(_weight.text.trim());
    if (reps == null || reps <= 0 || weight == null || weight <= 0) {
      setState(() => _error = 'Enter a rep count and weight above zero');
      return;
    }
    Navigator.of(context).pop((repCount: reps, weight: weight));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Manual PR · ${widget.exerciseName}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const Key('manual-pr-reps'),
            controller: _reps,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Reps',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('manual-pr-weight'),
            controller: _weight,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Weight (kg)',
              errorText: _error,
              border: const OutlineInputBorder(),
            ),
            onSubmitted: (_) => _save(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('manual-pr-save'),
          onPressed: _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
