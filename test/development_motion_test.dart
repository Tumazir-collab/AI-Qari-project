import 'package:ai_qari_project/app/motion_preferences.dart';
import 'package:ai_qari_project/features/auth/view_models/auth_view_models.dart';
import 'package:ai_qari_project/features/family/models/family_dashboard_state.dart';
import 'package:ai_qari_project/features/family/screens/family_settings_screen.dart';
import 'package:ai_qari_project/features/family/view_models/family_view_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../tool/courtyard_preview.dart' as preview;

void main() {
  testWidgets(
    'the app motion choice reaches routes and open overlays and preserves other display settings',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final preference = container.read(motionPreferenceProvider.notifier);
      await preference.restore();
      const settings = MediaQueryData(
        disableAnimations: true,
        accessibleNavigation: true,
        highContrast: true,
        textScaler: TextScaler.linear(1.7),
      );
      String describe(BuildContext context) {
        final media = MediaQuery.of(context);
        expect(media.accessibleNavigation, isTrue);
        expect(media.highContrast, isTrue);
        expect(media.textScaler.scale(10), 17);
        return media.disableAnimations ? 'Reduced' : 'Full';
      }

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MediaQuery(
            data: settings,
            child: AppMotionScope(
              child: MaterialApp(
                home: Builder(
                  builder: (context) {
                    return TextButton(
                      onPressed: () => showDialog<void>(
                        context: context,
                        builder: (context) {
                          return AlertDialog(
                            content: Text('Dialog: ${describe(context)}'),
                          );
                        },
                      ),
                      child: Text('Page: ${describe(context)}'),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Page: Full'));
      await tester.pumpAndSettle();
      expect(find.text('Dialog: Full'), findsOneWidget);
      await preference.setReduced(true);
      await tester.pump();
      expect(find.text('Dialog: Reduced'), findsOneWidget);
      expect(find.text('Page: Reduced'), findsOneWidget);
      await preference.setReduced(false);
      await tester.pump();
      expect(find.text('Dialog: Full'), findsOneWidget);
    },
  );

  testWidgets('parent Settings saves both motion choices across restarts', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    Future<void> start() async {
      SharedPreferences.resetStatic();
      final container = ProviderContainer(
        overrides: [
          familyDashboardProvider.overrideWith(preview.PreviewDashboard.new),
          currentUserEmailProvider.overrideWithValue('parent@example.test'),
        ],
      );
      addTearDown(container.dispose);
      await container.read(motionPreferenceProvider.notifier).restore();
      await tester.pumpWidget(
        UncontrolledProviderScope(
          key: UniqueKey(),
          container: container,
          child: const AppMotionScope(
            child: MaterialApp(home: FamilySettingsScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Reduce motion'), 240);
    }

    final tile = find.widgetWithText(SwitchListTile, 'Reduce motion');
    await start();
    expect(tester.widget<SwitchListTile>(tile).value, false);
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(MediaQuery.disableAnimationsOf(tester.element(tile)), true);
    await start();
    expect(tester.widget<SwitchListTile>(tile).value, true);
    await tester.tap(tile);
    await tester.pumpAndSettle();
    await start();
    expect(tester.widget<SwitchListTile>(tile).value, false);
    expect(MediaQuery.disableAnimationsOf(tester.element(tile)), false);
  });

  testWidgets('motion remains available when account settings are offline', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          familyDashboardProvider.overrideWith(_OfflineDashboard.new),
          currentUserEmailProvider.overrideWithValue('parent@example.test'),
        ],
        child: const AppMotionScope(
          child: MaterialApp(home: FamilySettingsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Account settings could not be loaded.'), findsOneWidget);
    final tile = find.widgetWithText(SwitchListTile, 'Reduce motion');
    await tester.ensureVisible(tile);
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(MediaQuery.disableAnimationsOf(tester.element(tile)), true);
  });
}

class _OfflineDashboard extends FamilyDashboardViewModel {
  @override
  Future<FamilyDashboardState> build() async => throw StateError('Offline');
}
