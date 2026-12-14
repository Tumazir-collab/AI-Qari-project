import 'dart:async';

import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/family/view_models/family_view_models.dart';
import 'package:ai_qari_project/features/family/widgets/learner_rewards_card.dart';
import 'package:ai_qari_project/features/lessons/models/lesson_launch.dart';
import 'package:ai_qari_project/features/lessons/models/child_checklist_item.dart';
import 'package:ai_qari_project/features/lessons/models/lesson_preparation_state.dart';
import 'package:ai_qari_project/features/lessons/screens/lesson_preparation_screen.dart';
import 'package:ai_qari_project/features/lessons/view_models/lesson_view_models.dart';
import 'package:ai_qari_project/features/lessons/widgets/checklist_label_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tool/courtyard_preview.dart' as preview;
import 'helpers/ambient_mascot_motion.dart';

class _ChecklistService extends preview.PreviewLessons {
  bool fail = false;
  String? savedLabel;

  @override
  Future<LessonPreparationState> fetchPreparationSettings(
    LessonLaunch launch,
  ) => fetchPreparation(launch);

  @override
  Future<ChildChecklistItem> updateChecklistItemLabel({
    required String itemId,
    required String label,
  }) async {
    if (fail) throw StateError('Simulated save failure');
    savedLabel = label;
    return ChildChecklistItem(
      id: itemId,
      parentId: 'preview',
      childId: preview.previewChild.id,
      label: label,
      sortOrder: 0,
      isActive: true,
    );
  }
}

void main() {
  useReducedMotionForAmbientMascots();

  testWidgets(
    'checklist edit closes with Back and Cancel without teardown errors',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            lessonServiceProvider.overrideWithValue(_ChecklistService()),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => LessonPreparationScreen(
                        launch: preview.previewLaunch,
                        manage: true,
                      ),
                    ),
                  ),
                  child: const Text('Open settings'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open settings'));
      await tester.pumpAndSettle();
      final edit = find.byIcon(Icons.edit_outlined).first;
      await tester.ensureVisible(edit);
      await tester.tap(edit);
      await tester.pumpAndSettle();
      expect(find.text('Edit checklist step'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Changed but not saved');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Changed but not saved'), findsNothing);
      await tester.tap(edit);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Find a quiet place'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Open settings'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'checklist validation and failed save retain text, then save safely',
    (tester) async {
      final service = _ChecklistService()..fail = true;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [lessonServiceProvider.overrideWithValue(service)],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: LessonPreparationScreen(
              launch: preview.previewLaunch,
              manage: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final edit = find.byIcon(Icons.edit_outlined).first;
      await tester.ensureVisible(edit);
      await tester.tap(edit);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'a');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Use at least two characters.'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Be ready to listen');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(
        find.text('Could not save. Your text is still here.'),
        findsOneWidget,
      );
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'Be ready to listen',
      );
      service.fail = false;
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(service.savedLabel, 'Be ready to listen');
      expect(find.byType(ChecklistLabelDialog), findsNothing);
      expect(find.text('Be ready to listen'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Back during a pending save ignores late dialog callbacks', (
    tester,
  ) async {
    final pending = Completer<void>();
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => ChecklistLabelDialog(
                  initialLabel: 'Quiet place',
                  onSave: (_) => pending.future,
                ),
              ),
              child: const Text('Edit'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Saving…'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    pending.completeError(StateError('Late save failure'));
    await tester.pumpAndSettle();
    expect(find.text('Edit'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'every weekly day shows its status without tooltip overlay errors',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            familyDashboardProvider.overrideWith(preview.PreviewDashboard.new),
            learnerRewardWeekProvider.overrideWith(
              (ref, childId) async => preview.previewWeek,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              body: LearnerStarsScreen(childId: preview.previewChild.id),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final days = find.byWidgetPredicate(
        (widget) =>
            widget is InkWell &&
            widget.key is ValueKey<String> &&
            (widget.key! as ValueKey<String>).value.startsWith('study-day-'),
      );
      expect(days, findsNWidgets(7));
      for (var i = 0; i < 7; i++) {
        final day = days.at(i);
        await tester.ensureVisible(day);
        final value = preview.previewWeek[i];
        final message =
            '${MaterialLocalizations.of(tester.element(day)).formatFullDate(value.date)}: ${value.status.replaceAll('_', ' ')}';
        await tester.tap(day);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text(message), findsOneWidget);
        ScaffoldMessenger.of(tester.element(day)).hideCurrentSnackBar();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      expect(find.text('12 stars'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}
