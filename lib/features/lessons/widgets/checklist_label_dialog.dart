import 'package:flutter/material.dart';

class ChecklistLabelDialog extends StatefulWidget {
  const ChecklistLabelDialog({
    required this.initialLabel,
    required this.onSave,
    super.key,
  });

  final String? initialLabel;
  final Future<void> Function(String label) onSave;

  @override
  State<ChecklistLabelDialog> createState() => _ChecklistLabelDialogState();
}

class _ChecklistLabelDialogState extends State<ChecklistLabelDialog> {
  late final TextEditingController _controller;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialLabel ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final label = _controller.text.trim();
    if (label.length < 2) {
      setState(() => _error = 'Use at least two characters.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(label);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not save. Your text is still here.';
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.initialLabel == null
          ? 'Add checklist step'
          : 'Edit checklist step',
    ),
    content: TextField(
      controller: _controller,
      autofocus: true,
      enabled: !_saving,
      decoration: InputDecoration(
        labelText: 'What should the learner do?',
        errorText: _error,
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _saving ? null : _save,
        child: Text(_saving ? 'Saving…' : 'Save'),
      ),
    ],
  );
}
