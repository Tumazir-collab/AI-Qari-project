import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/index.dart';
import '../models/family_settings.dart';
import '../view_models/family_view_models.dart';

class FamilySettingsScreen extends ConsumerStatefulWidget {
  const FamilySettingsScreen({super.key});

  @override
  ConsumerState<FamilySettingsScreen> createState() =>
      _FamilySettingsScreenState();
}

class _FamilySettingsScreenState extends ConsumerState<FamilySettingsScreen> {
  double _studyDays = 5;
  double _sessionMinutes = 30;
  double _repetitions = 5;
  bool _seeded = false;
  bool _saving = false;

  void _seed(FamilySettings? settings) {
    if (_seeded || settings == null) {
      return;
    }
    _studyDays = settings.studyDaysPerWeek.toDouble();
    _sessionMinutes = settings.sessionMinutes.toDouble();
    _repetitions = settings.repetitionsPerLetter.toDouble();
    _seeded = true;
  }

  Future<void> _save(FamilySettings current) async {
    setState(() => _saving = true);
    try {
      await ref
          .read(familyDashboardProvider.notifier)
          .saveSettings(
            current.copyWith(
              studyDaysPerWeek: _studyDays.round(),
              sessionMinutes: _sessionMinutes.round(),
              repetitionsPerLetter: _repetitions.round(),
            ),
          );
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save family settings: $error')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dashboard = ref.watch(familyDashboardProvider);
    final strings = ref.watch(appStringsProvider);
    final settings = dashboard.value?.settings;
    _seed(settings);

    return Directionality(
      textDirection: strings.textDirection,
      child: Scaffold(
        appBar: AppBar(title: Text(strings.text('settings'))),
        body: dashboard.when(
          loading: () => const AppCenteredLoading(),
          error: (error, _) => AppErrorState(
            message: error.toString(),
            onRetry: () => ref.read(familyDashboardProvider.notifier).refresh(),
          ),
          data: (state) => ListView(
            padding: const EdgeInsets.all(AppSpacing.screenPadding),
            children: [
              AppSliderField(
                label: strings.text('studyDays'),
                value: _studyDays,
                min: 4,
                max: 6,
                divisions: 2,
                suffix: _studyDays.round().toString(),
                onChanged: (value) => setState(() => _studyDays = value),
              ),
              AppSliderField(
                label: strings.text('sessionDuration'),
                value: _sessionMinutes,
                min: 15,
                max: 60,
                divisions: 9,
                suffix: '${_sessionMinutes.round()} min',
                onChanged: (value) => setState(() => _sessionMinutes = value),
              ),
              AppSliderField(
                label: strings.text('repetitions'),
                value: _repetitions,
                min: 3,
                max: 10,
                divisions: 7,
                suffix: _repetitions.round().toString(),
                onChanged: (value) => setState(() => _repetitions = value),
              ),
              const SizedBox(height: AppSpacing.xxl),
              AppButton(
                label: strings.text('save'),
                onPressed: _saving ? null : () => _save(state.settings),
                iconData: Icons.save_outlined,
                loading: _saving,
                fullWidth: true,
              ),
            ],
          ),
        ),
      ),
    );
  }
}