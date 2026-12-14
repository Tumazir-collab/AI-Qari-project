import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef MotionSettings = ({bool reduced, bool saving});

final motionPreferenceProvider =
    NotifierProvider<MotionPreference, MotionSettings>(MotionPreference.new);

class MotionPreference extends Notifier<MotionSettings> {
  static const _key = 'app.reduce_motion';

  @override
  MotionSettings build() => (reduced: false, saving: false);

  Future<void> restore() async {
    try {
      final preferences = await SharedPreferences.getInstance().timeout(
        const Duration(seconds: 2),
      );
      state = (reduced: preferences.getBool(_key) ?? false, saving: false);
    } catch (_) {
      // Storage errors must not block startup.
    }
  }

  Future<void> setReduced(bool reduced) async {
    final previous = state;
    if (previous.saving || previous.reduced == reduced) return;
    state = (reduced: reduced, saving: true);
    try {
      final preferences = await SharedPreferences.getInstance();
      if (!await preferences.setBool(_key, reduced)) {
        throw StateError('Could not save the motion preference.');
      }
    } catch (_) {
      state = previous;
      rethrow;
    }
    state = (reduced: reduced, saving: false);
  }
}

class AppMotionScope extends ConsumerWidget {
  const AppMotionScope({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reduced = ref.watch(
      motionPreferenceProvider.select((s) => s.reduced),
    );
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
      child: child,
    );
  }
}
