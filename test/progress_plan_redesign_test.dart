import 'package:ai_qari_project/core/learning_date.dart';
import 'package:ai_qari_project/features/family/models/study_plan_item.dart';
import 'package:ai_qari_project/features/family/screens/learning_history_screen.dart';
import 'package:ai_qari_project/features/family/screens/study_planner_screen.dart';
import 'package:ai_qari_project/features/family/services/learning_history_service.dart';
import 'package:ai_qari_project/shared/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test(
    'weekly activity includes every page and uses Karachi completion dates',
    () async {
      final client = SupabaseClient(
        'http://localhost',
        'test-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );
      addTearDown(client.dispose);
      final service = _PagedHistory(client, [
        for (var index = 0; index < 24; index++)
          {
            'id': 'monday-$index',
            'session_status': 'completed',
            'completed_at': '2026-11-15T20:00:00Z',
          },
        {
          'id': 'wednesday',
          'session_status': 'completed',
          'completed_at': '2026-11-18T17:00:00Z',
        },
        {
          'id': 'monday-0',
          'session_status': 'completed',
          'completed_at': '2026-11-15T20:00:00Z',
        },
        {
          'id': 'before-week',
          'session_status': 'completed',
          'completed_at': '2026-11-15T18:59:00Z',
        },
        {
          'id': 'future',
          'session_status': 'completed',
          'completed_at': '2026-11-21T20:00:00Z',
        },
        {'id': 'legacy', 'session_status': 'completed'},
        {
          'id': 'not-complete',
          'session_status': 'in_progress',
          'completed_at': '2026-11-16T10:00:00Z',
        },
      ]);
      expect(
        await service.completedSessionsThisWeek(
          'child',
          today: DateTime(2026, 11, 18),
        ),
        [24, 0, 1, 0, 0, 0, 0],
      );
      expect(service.offsets, [0, 20]);
      expect(service.since, DateTime(2026, 11, 16));
    },
  );

  test(
    'weekly activity crosses year boundaries without counting unknown timestamps',
    () async {
      final client = SupabaseClient(
        'http://localhost',
        'test-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );
      addTearDown(client.dispose);
      final service = _PagedHistory(client, [
        {
          'id': 'new-year',
          'session_status': 'completed',
          'completed_at': '2026-12-31T20:00:00Z',
        },
        {
          'id': 'unknown',
          'session_status': 'completed',
          'completed_at': 'invalid',
        },
      ]);
      expect(
        await service.completedSessionsThisWeek(
          'child',
          today: DateTime(2027, 1, 1),
        ),
        [0, 0, 0, 0, 1, 0, 0],
      );
      expect(service.since, DateTime(2026, 12, 28));
    },
  );

  testWidgets(
    'activity bars communicate real counts at narrow width and enlarged text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: const Scaffold(
              body: Padding(
                padding: EdgeInsets.all(16),
                child: LearningActivityWeek(counts: [2, 0, 1, 0, 0, 0, 0]),
              ),
            ),
          ),
        ),
      );
      expect(find.text('3 sessions completed'), findsOneWidget);
      expect(
        tester.getSize(find.byKey(const ValueKey('activity-bar-0'))).height,
        76,
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('activity-bar-2'))).height,
        38,
      );
      expect(tester.takeException(), isNull);
    },
  );

  for (final scale in [1.0, 2.0]) {
    testWidgets(
      'week strip selects exact dates across a year boundary at ${scale}x',
      (tester) async {
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        var selected = 1;
        final start = DateTime(2026, 12, 28);
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: Scaffold(
                body: StatefulBuilder(
                  builder: (context, setState) => Padding(
                    padding: const EdgeInsets.all(16),
                    child: PlannerWeekStrip(
                      weekStart: start,
                      selectedWeekday: selected,
                      items: [_item(DateTime(2027, 1, 1))],
                      onSelected: (day) => setState(() => selected = day),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        final dot = tester.widget<Container>(
          find.byKey(const ValueKey('plan-date-dot-2027-01-01')),
        );
        expect((dot.decoration as BoxDecoration).color, AppColors.secondary);
        await tester.tap(find.byKey(const ValueKey('plan-date-2027-01-01')));
        await tester.pump();
        expect(selected, 5);
        expect(LearningDate.addDays(start, selected - 1), DateTime(2027, 1, 1));
        expect(tester.takeException(), isNull);
      },
    );
  }
}

class _PagedHistory extends LearningHistoryService {
  _PagedHistory(SupabaseClient client, this.rows) : super(client: client);
  final List<Map<String, dynamic>> rows;
  final offsets = <int>[];
  DateTime? since;

  @override
  Future<LearningHistoryPage> fetchPage({
    required String childId,
    required HistoryKind kind,
    DateTime? since,
    int offset = 0,
  }) async {
    expect(childId, 'child');
    expect(kind, HistoryKind.sessions);
    this.since = since;
    offsets.add(offset);
    return LearningHistoryPage(
      rows: rows.skip(offset).take(LearningHistoryService.pageSize).toList(),
      hasMore: offset + LearningHistoryService.pageSize < rows.length,
    );
  }
}

StudyPlanItem _item(DateTime date) => StudyPlanItem(
  id: 'item',
  routineId: 'routine',
  childId: 'child',
  parentId: 'parent',
  takhtiNumber: 2,
  lessonDate: date,
  sessionTime: '17:00:00',
  sessionMinutes: 30,
  reminderMinutesBefore: 60,
  status: StudyPlanItemStatus.scheduled,
);
