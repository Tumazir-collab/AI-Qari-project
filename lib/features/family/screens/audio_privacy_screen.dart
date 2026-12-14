import 'package:flutter/material.dart';
import '../../../shared/index.dart';
import '../services/audio_consent_service.dart';

class AudioPrivacyScreen extends StatefulWidget {
  const AudioPrivacyScreen({required this.childId, required this.learnerName, super.key});
  final String childId;
  final String learnerName;
  @override
  State<AudioPrivacyScreen> createState() => _AudioPrivacyScreenState();
}

class _AudioPrivacyScreenState extends State<AudioPrivacyScreen> {
  final _service = AudioConsentService();
  AudioConsent? _saved;
  bool _matching = false, _training = false, _busy = false;
  String? _message;
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    setState(() { _busy = true; _message = null; });
    try {
      final value = await _service.fetch(widget.childId);
      if (mounted) setState(() { _saved = value; _matching = value.matching; _training = value.training; });
    } catch (_) {
      if (mounted) setState(() => _message = 'Could not load your choices. Connect and try again.');
    } finally { if (mounted) setState(() => _busy = false); }
  }
  Future<void> _save() async {
    final saved = _saved;
    if (saved == null || _busy) return;
    setState(() { _busy = true; _message = null; });
    try {
      final value = await _service.save(widget.childId, saved.revision, _matching, _training);
      if (mounted) setState(() { _saved = value; _message = 'Your choices have been saved.'; });
    } catch (_) {
      if (mounted) setState(() => _message = 'Could not save. Reload your choices before trying again.');
    } finally { if (mounted) setState(() => _busy = false); }
  }
  @override
  Widget build(BuildContext context) => AppScreenScaffold(
    title: 'Recording privacy', maxContentWidth: 760,
    children: [
      Text(widget.learnerName, style: AppTextStyles.headlineSmall(context)),
      const SizedBox(height: 12),
      const Text('Recordings are used to assess pronunciation and can be reviewed by an authorized teacher. The choices below are optional and do not affect access to learning.'),
      const SizedBox(height: 20),
      SwitchListTile.adaptive(title: const Text('Help recognize pronunciation'),
        subtitle: const Text('Allow approved recordings to be private references for internal matching. Other families cannot play them.'),
        value: _matching, onChanged: _busy || _saved == null ? null : (v) => setState(() => _matching = v)),
      SwitchListTile.adaptive(title: const Text('Help improve future models'),
        subtitle: const Text('Allow labelled recordings in restricted research and training datasets, using a speaker code instead of your learner’s name.'),
        value: _training, onChanged: _busy || _saved == null ? null : (v) => setState(() => _training = v)),
      const SizedBox(height: 16),
      const Text('You can withdraw either permission here. Withdrawal stops future reuse and removes managed copies. Previously downloaded datasets require a separate removal process.'),
      if (_message != null) Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Text(_message!, semanticsLabel: _message)),
      const SizedBox(height: AppSpacing.lg),
      AppButtonGroup(
        axis: Axis.vertical,
        children: [
          AppButton(
            label: _busy ? 'Please wait…' : 'Save choices',
            onPressed: _busy || _saved == null ? null : _save,
          ),
          AppButton(
            label: 'Reload choices',
            variant: AppButtonVariant.outlined,
            onPressed: _busy ? null : _load,
          ),
        ],
      ),
    ],
  );
}
