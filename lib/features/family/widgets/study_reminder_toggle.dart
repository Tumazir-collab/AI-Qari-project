import 'package:flutter/material.dart';
import '../services/study_reminder_service.dart';

class StudyReminderToggle extends StatefulWidget {
  const StudyReminderToggle({super.key});
  @override
  State<StudyReminderToggle> createState() => _StudyReminderToggleState();
}

class _StudyReminderToggleState extends State<StudyReminderToggle> {
  bool _enabled = false, _busy = true;
  String? _error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final value = await StudyReminderService.shared.enabled();
      if (mounted) {
        setState(() {
          _enabled = value;
          _busy = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _change(bool value) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await StudyReminderService.shared.setEnabled(value);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is StateError
              ? error.message.toString()
              : 'Reminders could not refresh. Reconnect and try again.',
        );
      }
    } finally {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      SwitchListTile(
        title: const Text('Study reminders on this phone'),
        subtitle: const Text(
          'Uses Karachi time. Plan changes update when you reopen or refresh the app. Delivery may be delayed by phone battery settings.',
        ),
        value: _enabled,
        onChanged: _busy ? null : _change,
      ),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            _error!,
            semanticsLabel: _error,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
    ],
  );
}
