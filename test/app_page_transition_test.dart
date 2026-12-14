import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ai_qari_project/shared/widgets/navigation/app_page_transition.dart';

void main() {
  testWidgets('whole pages slide without fading and retain editable state', (
    tester,
  ) async {
    var selected = 'a';
    late StateSetter update;
    final pages = <String, Widget>{
      'a': const Column(children: [Text('Page A'), TextField()]),
      'b': const Center(child: Text('Page B')),
    };
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return Scaffold(
              body: AppPageTransition(
                selectedKey: selected,
                position: selected == 'a' ? 0 : 1,
                pages: pages,
              ),
            );
          },
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'Saved input');
    update(() => selected = 'b');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 190));
    expect(find.byType(Opacity), findsNothing);
    final incoming = tester.widget<Transform>(
      find.ancestor(of: find.text('Page B'), matching: find.byType(Transform)),
    );
    expect(incoming.transform.storage[12], greaterThan(0));
    await tester.pumpAndSettle();
    expect(find.text('Page A'), findsNothing);
    update(() => selected = 'a');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 190));
    final returning = tester.widget<Transform>(
      find.ancestor(of: find.text('Page A'), matching: find.byType(Transform)),
    );
    expect(returning.transform.storage[12], lessThan(0));
    await tester.pumpAndSettle();
    expect(find.text('Saved input'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'reduced motion switches immediately and hides outgoing content',
    (tester) async {
      var selected = 'a';
      late StateSetter update;
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return MediaQuery(
                data: const MediaQueryData(disableAnimations: true),
                child: Scaffold(
                  body: AppPageTransition(
                    selectedKey: selected,
                    position: selected == 'a' ? 0 : 1,
                    pages: const {'a': Text('Page A'), 'b': Text('Page B')},
                  ),
                ),
              );
            },
          ),
        ),
      );
      update(() => selected = 'b');
      await tester.pump();
      expect(find.text('Page A'), findsNothing);
      expect(find.text('Page B'), findsOneWidget);
      final transform = tester.widget<Transform>(
        find.ancestor(
          of: find.text('Page B'),
          matching: find.byType(Transform),
        ),
      );
      expect(transform.transform.storage[12], 0);
      expect(tester.takeException(), isNull);
    },
  );
}
