import 'package:flutter/material.dart';

class BodyweightDialog extends StatefulWidget {
  const BodyweightDialog({super.key, this.initialValue});

  final double? initialValue;

  @override
  State<BodyweightDialog> createState() => _BodyweightDialogState();
}

class _BodyweightDialogState extends State<BodyweightDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialValue == null
        ? ''
        : widget.initialValue!.toStringAsFixed(1),
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final value = double.tryParse(_controller.text.trim());
    if (value == null || value <= 0) {
      setState(() => _error = 'Enter a bodyweight greater than zero');
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Bodyweight'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'This workout includes bodyweight or assisted exercises. '
            'Your bodyweight is saved with the workout so historical stats '
            'stay accurate.',
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('bodyweight-field'),
            controller: _controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Bodyweight (kg)',
              errorText: _error,
              border: const OutlineInputBorder(),
            ),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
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
          key: const Key('bodyweight-save'),
          onPressed: _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
