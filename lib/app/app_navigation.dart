import 'package:flutter/material.dart';
import 'dart:async';
import '../features/lessons/services/published_catalog_service.dart';
import '../features/lessons/services/local_pronunciation_service.dart';
import '../features/explore/services/explore_audio.dart';
import '../features/explore/services/explore_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../features/family/view_models/family_view_models.dart';
import '../shared/index.dart';
import '../shared/widgets/navigation/parent_access_button.dart';

final pronunciationWarmUpProvider = Provider<Future<void> Function()>((ref) {
  return () async {
    final service = LocalPronunciationService();
    try {
      await service.health();
    } finally {
      service.dispose();
    }
  };
});

final appDestinationProvider =
    NotifierProvider<AppDestinationState, AppMainDestination>(
      AppDestinationState.new,
    );

class AppDestinationState extends Notifier<AppMainDestination> {
  bool _warming = false;

  Future<void> _warmUp() async {
    if (_warming) return;
    _warming = true;
    try {
      await ref.read(pronunciationWarmUpProvider)();
    } catch (_) {
      // Assessment can start the models if warm-up fails.
    } finally {
      _warming = false;
    }
  }

  @override
  AppMainDestination build() => AppMainDestination.home;
  Future<void> select(AppMainDestination value) async {
    if (value == AppMainDestination.learn && state != value) {
      unawaited(_warmUp());
    }
    final stopping = value.isChild ? ExploreAudio.stopActive() : null;
    state = value;
    await stopping;
  }
}

final takhtiPageStateProvider =
    NotifierProvider<TakhtiPageState, Map<String, int>>(TakhtiPageState.new);

class TakhtiPageState extends Notifier<Map<String, int>> {
  @override
  Map<String, int> build() => {};
  void save(String key, int page) => state = {...state, key: page};
}

abstract final class AppNavigation {
  static Future<void> goTo(
    BuildContext context,
    AppMainDestination destination, {
    String? childId,
  }) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final current = container.read(appDestinationProvider);
    final currentChild = container
        .read(familyDashboardProvider)
        .value
        ?.selectedChild
        ?.id;
    if (current.isChild &&
        (!destination.isChild ||
            (childId != null && childId != currentChild))) {
      if (!await ParentAccessButton.confirm(context) || !context.mounted) {
        return;
      }
    }
    if (!context.mounted) return;
    if (childId != null) {
      container.read(familyDashboardProvider.notifier).selectChild(childId);
    }
    await container.read(appDestinationProvider.notifier).select(destination);
    if (!context.mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  static void clear(WidgetRef ref) {
    PublishedCatalogService.clearSession();
    ref.invalidate(appDestinationProvider);
    ref.invalidate(exploreStoreProvider);
    ref.invalidate(takhtiPageStateProvider);
    ref.invalidate(selectedLearnerProvider);
    ref.invalidate(familyDashboardProvider);
  }
}

/// Entry point for the legacy Plan and Progress route names.
class ShellDestinationRedirect extends ConsumerStatefulWidget {
  const ShellDestinationRedirect({
    required this.destination,
    this.childId,
    super.key,
  });
  final AppMainDestination destination;
  final String? childId;
  @override
  ConsumerState<ShellDestinationRedirect> createState() => _RedirectState();
}

class _RedirectState extends ConsumerState<ShellDestinationRedirect> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (mounted) {
        await AppNavigation.goTo(
          context,
          widget.destination,
          childId: widget.childId,
        );
        if (mounted && Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}

class ParentRouteGate extends ConsumerStatefulWidget {
  const ParentRouteGate({required this.child, super.key});
  final Widget child;
  @override
  ConsumerState<ParentRouteGate> createState() => _ParentRouteGateState();
}

class _ParentRouteGateState extends ConsumerState<ParentRouteGate> {
  bool _allowed = false;
  @override
  void initState() {
    super.initState();
    _allowed = !ref.read(appDestinationProvider).isChild;
    if (!_allowed) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        final allowed = await ParentAccessButton.confirm(context);
        if (!mounted) return;
        if (allowed) {
          setState(() => _allowed = true);
        } else {
          Navigator.of(context).pop();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) => _allowed
      ? widget.child
      : const Scaffold(body: Center(child: CircularProgressIndicator()));
}
