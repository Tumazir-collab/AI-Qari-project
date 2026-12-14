import 'package:ai_qari_project/app/motion_preferences.dart';
import 'package:ai_qari_project/main.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'Flutter animation timing follows the stored choice before startup',
    () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final binding = AppMotionBinding(container);
      debugSemanticsDisableAnimations = true;
      addTearDown(() => debugSemanticsDisableAnimations = null);
      SharedPreferences.setMockInitialValues({});
      final preference = container.read(motionPreferenceProvider.notifier);
      await preference.restore();
      expect(binding.disableAnimations, false);
      await preference.setReduced(true);
      debugSemanticsDisableAnimations = false;
      expect(binding.disableAnimations, true);
      await preference.setReduced(false);
      expect(binding.disableAnimations, false);
    },
  );
}
