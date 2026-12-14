import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ai_qari_project/app/app_navigation.dart';
import 'package:ai_qari_project/shared/index.dart';

void main() {
  test('Learn warms in background, deduplicates and retries on reentry', () async {
    var calls = 0;
    var pending = Completer<void>();
    final container = ProviderContainer(overrides: [
      pronunciationWarmUpProvider.overrideWithValue(() {
        calls++;
        return pending.future;
      }),
    ]);
    addTearDown(container.dispose);
    final navigation = container.read(appDestinationProvider.notifier);
    navigation.select(AppMainDestination.explore);
    expect(calls, 0);
    navigation.select(AppMainDestination.learn);
    expect(container.read(appDestinationProvider), AppMainDestination.learn);
    expect(calls, 1);
    navigation.select(AppMainDestination.learn);
    navigation.select(AppMainDestination.explore);
    navigation.select(AppMainDestination.learn);
    expect(calls, 1);
    pending.completeError(StateError('offline'));
    await Future<void>.delayed(Duration.zero);
    pending = Completer<void>();
    navigation.select(AppMainDestination.explore);
    navigation.select(AppMainDestination.learn);
    expect(calls, 2);
    pending.complete();
    await Future<void>.delayed(Duration.zero);
  });
}
