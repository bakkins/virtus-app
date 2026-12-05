import 'package:flutter/material.dart';
import 'package:virtus_app/data/exercise_library.dart';
import 'package:virtus_app/models/exercise_type.dart';
import 'package:virtus_app/repositories/statistics_repository.dart';
import 'package:virtus_app/theme/theme_extensions.dart';

class AddExerciseSelection {
  const AddExerciseSelection(this.name, this.exerciseType);

  final String name;
  final ExerciseType exerciseType;
}

class AddExerciseBottomSheet extends StatefulWidget {
  const AddExerciseBottomSheet({
    super.key,
    required this.repository,
    this.onTemplatesChanged,
  });

  final StatisticsRepository repository;
  final VoidCallback? onTemplatesChanged;

  @override
  State<AddExerciseBottomSheet> createState() => _AddExerciseBottomSheetState();
}

class _AddExerciseBottomSheetState extends State<AddExerciseBottomSheet> {
  static const _customGroup = 'Custom';

  final TextEditingController _searchController = TextEditingController();
  String _selectedGroup = 'All';
  late Future<List<SavedExercise>> _saved;

  @override
  void initState() {
    super.initState();
    _saved = widget.repository.savedExercises();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<String> get _groups => ['All', ...muscleGroups, _customGroup];

  List<_ExerciseOption> _options(List<SavedExercise> saved) {
    final query = _searchController.text.trim().toLowerCase();
    final catalogNames = exerciseLibrary
        .map((entry) => entry.name.toLowerCase())
        .toSet();

    bool matches(String name) =>
        query.isEmpty || name.toLowerCase().contains(query);

    bool inGroup(String group) =>
        _selectedGroup == 'All' || _selectedGroup == group;

    return [
      for (final entry in exerciseLibrary)
        if (inGroup(entry.muscleGroup) && matches(entry.name))
          _ExerciseOption(
            entry.name,
            entry.muscleGroup,
            entry.equipment,
            null,
            entry.exerciseType,
          ),
      for (final item in saved)
        if (!catalogNames.contains(item.name.toLowerCase()) &&
            inGroup(item.muscleGroup) &&
            matches(item.name))
          _ExerciseOption(
            item.name,
            item.muscleGroup,
            null,
            item.id,
            item.exerciseType,
          ),
    ];
  }

  Future<void> _select(
    String name,
    String muscleGroup,
    ExerciseType exerciseType,
  ) async {
    await widget.repository.ensureTemplate(
      name: name,
      muscleGroup: muscleGroup,
      exerciseType: exerciseType,
    );
    if (!mounted) return;
    widget.onTemplatesChanged?.call();
    Navigator.of(context).pop(AddExerciseSelection(name, exerciseType));
  }

  Future<void> _createCustom(String initialName) async {
    final result = await showDialog<_CustomExerciseResult>(
      context: context,
      builder: (_) => _CustomExerciseDialog(initialName: initialName),
    );
    if (result == null || !mounted) return;
    await _select(result.name, result.muscleGroup, result.type);
  }

  Future<void> _delete(_ExerciseOption option) async {
    final id = option.id;
    if (id == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete exercise?'),
        content: Text('Remove "${option.name}" from custom exercises?'),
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
    if (confirmed != true || !mounted) return;

    await widget.repository.deleteTemplate(id);
    if (!mounted) return;

    setState(() {
      _saved = widget.repository.savedExercises();
    });
    widget.onTemplatesChanged?.call();
  }

  List<Widget> _listChildren(List<_ExerciseOption> options) {
    final children = <Widget>[];

    for (final group in [...muscleGroups, _customGroup]) {
      final groupOptions = options
          .where((option) => option.muscleGroup == group)
          .toList();
      if (groupOptions.isEmpty) continue;

      children.add(_GroupHeader(group: group));
      children.addAll(
        groupOptions.map(
          (option) => ListTile(
            key: ValueKey('library-exercise-${option.name}'),
            dense: true,
            title: Text(option.name),
            subtitle: option.detail == null ? null : Text(option.detail!),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (option.id != null)
                  IconButton(
                    key: ValueKey('delete-custom-${option.name}'),
                    icon: const Icon(Icons.delete_outline, size: 20),
                    tooltip: 'Delete custom exercise',
                    onPressed: () => _delete(option),
                  ),
                const Icon(Icons.add, size: 18),
              ],
            ),
            onTap: () =>
                _select(option.name, option.muscleGroup, option.exerciseType),
          ),
        ),
      );
    }

    return children;
  }

  @override
  Widget build(BuildContext context) {
    final typed = _searchController.text.trim();
    final tokens = context.appTokens;

    return SafeArea(
      child: Padding(
        padding: tokens.screenPadding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('exercise-search-field'),
              controller: _searchController,
              decoration: const InputDecoration(
                labelText: 'Search or create exercise',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
            SizedBox(height: tokens.spacing.md),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final group in _groups)
                    Padding(
                      padding: EdgeInsets.only(right: tokens.spacing.sm),
                      child: FilterChip(
                        key: ValueKey('muscle-chip-$group'),
                        label: Text(group),
                        selected: _selectedGroup == group,
                        onSelected: (_) =>
                            setState(() => _selectedGroup = group),
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(height: tokens.spacing.sm),
            Flexible(
              child: FutureBuilder<List<SavedExercise>>(
                future: _saved,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final options = _options(
                    snapshot.data ?? const <SavedExercise>[],
                  );
                  if (options.isEmpty) {
                    return const Center(child: Text('No exercises match'));
                  }

                  return SingleChildScrollView(
                    child: Column(children: _listChildren(options)),
                  );
                },
              ),
            ),
            SizedBox(height: tokens.spacing.sm),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('create-custom-exercise'),
                icon: const Icon(Icons.add),
                label: Text(
                  typed.isEmpty ? 'Create custom exercise' : 'Create "$typed"',
                ),
                onPressed: typed.isEmpty ? null : () => _createCustom(typed),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExerciseOption {
  const _ExerciseOption(
    this.name,
    this.muscleGroup,
    this.detail, [
    this.id,
    this.exerciseType = ExerciseType.weighted,
  ]);

  final String name;
  final String muscleGroup;
  final String? detail;
  final String? id;
  final ExerciseType exerciseType;
}

class _CustomExerciseResult {
  const _CustomExerciseResult(this.name, this.muscleGroup, this.type);

  final String name;
  final String muscleGroup;
  final ExerciseType type;
}

class _CustomExerciseDialog extends StatefulWidget {
  const _CustomExerciseDialog({required this.initialName});

  final String initialName;

  @override
  State<_CustomExerciseDialog> createState() => _CustomExerciseDialogState();
}

class _CustomExerciseDialogState extends State<_CustomExerciseDialog> {
  late final TextEditingController _name = TextEditingController(
    text: widget.initialName,
  );
  String _muscleGroup = 'Full body';
  ExerciseType _type = ExerciseType.weighted;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Create exercise'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            key: const Key('custom-exercise-name'),
            controller: _name,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Exercise name',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            key: const Key('custom-exercise-group'),
            initialValue: _muscleGroup,
            decoration: const InputDecoration(
              labelText: 'Muscle group',
              border: OutlineInputBorder(),
            ),
            items: [
              for (final group in muscleGroups)
                DropdownMenuItem(value: group, child: Text(group)),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _muscleGroup = value);
            },
          ),
          const SizedBox(height: 16),
          Text('Exercise type', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 8),
          SegmentedButton<ExerciseType>(
            key: const Key('custom-exercise-type'),
            segments: const [
              ButtonSegment(
                value: ExerciseType.weighted,
                label: Text('Weighted'),
              ),
              ButtonSegment(
                value: ExerciseType.bodyweight,
                label: Text('Bodyweight'),
              ),
              ButtonSegment(
                value: ExerciseType.assisted,
                label: Text('Assisted'),
              ),
            ],
            selected: {_type},
            onSelectionChanged: (selection) {
              setState(() => _type = selection.first);
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('custom-exercise-save'),
          onPressed: () {
            final name = _name.text.trim();
            if (name.isEmpty) return;
            Navigator.of(
              context,
            ).pop(_CustomExerciseResult(name, _muscleGroup, _type));
          },
          child: const Text('Create'),
        ),
      ],
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.group});

  final String group;

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTokens;

    return Padding(
      key: ValueKey('muscle-header-$group'),
      padding: EdgeInsets.fromLTRB(
        tokens.spacing.sm,
        tokens.spacing.md,
        tokens.spacing.sm,
        tokens.spacing.xs,
      ),
      child: Text(
        group.toUpperCase(),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}
