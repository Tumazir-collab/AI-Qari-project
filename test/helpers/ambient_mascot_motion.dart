import 'package:flutter_test/flutter_test.dart';

/// Disable ambient loops in tests that use pumpAndSettle.
void useReducedMotionForAmbientMascots() {
  setUp(() {
    final dispatcher =
        TestWidgetsFlutterBinding.ensureInitialized().platformDispatcher;
    dispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
    addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);
  });
}
