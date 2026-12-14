import '../features/family/widgets/learner_chooser.dart';
import '../features/family/screens/family_settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../features/family/screens/family_dashboard_screen.dart';
import '../features/family/screens/study_planner_screen.dart';
import '../features/family/screens/learning_history_screen.dart';
import '../features/explore/screens/explore_screen.dart';
import '../features/family/view_models/family_view_models.dart';
import '../features/lessons/screens/learner_landing_screens.dart';
import '../shared/index.dart';
import '../shared/widgets/layout/courtyard_home_header.dart';
import 'app_navigation.dart';
import '../shared/widgets/navigation/parent_access_button.dart';
import '../features/family/widgets/learner_rewards_card.dart';
import '../shared/widgets/navigation/app_page_transition.dart';

class MainShellScreen extends ConsumerStatefulWidget {
  const MainShellScreen({
    this.initialDestination = AppMainDestination.home,
    this.initialChildId,
    super.key,
  });
  final AppMainDestination initialDestination;
  final String? initialChildId;
  @override
  ConsumerState<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends ConsumerState<MainShellScreen>
    with WidgetsBindingObserver {
  final Map<String, Widget> _pages = {};
  final PageStorageBucket _bucket = PageStorageBucket();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.initialChildId != null) {
        ref
            .read(familyDashboardProvider.notifier)
            .selectChild(widget.initialChildId!);
      }
      if (widget.initialDestination != AppMainDestination.home) {
        ref
            .read(appDestinationProvider.notifier)
            .select(widget.initialDestination);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        mounted &&
        ModalRoute.of(context)?.isCurrent == true) {
      ref.read(familyDashboardProvider.notifier).refresh();
    }
  }

  void _select(AppMainDestination value) =>
      ref.read(appDestinationProvider.notifier).select(value);
  Widget _page(AppMainDestination destination, String? childId) {
    if (destination == AppMainDestination.home) {
      return const FamilyDashboardScreen();
    }
    if (destination == AppMainDestination.settings) {
      return const FamilySettingsScreen(closeAfterSave: false);
    }
    if (destination == AppMainDestination.explore) {
      return const ExploreScreen();
    }
    if (childId == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: AppEmptyState(
            message: 'Add or select a learner from Home to continue.',
            actionLabel: 'Return Home',
            onAction: () => _select(AppMainDestination.home),
          ),
        ),
      );
    }
    return switch (destination) {
      AppMainDestination.home => const FamilyDashboardScreen(),
      AppMainDestination.explore => const ExploreScreen(),
      AppMainDestination.learn => LearnLandingScreen(childId: childId),
      AppMainDestination.practice => PracticeLandingScreen(childId: childId),
      AppMainDestination.settings => const FamilySettingsScreen(
        closeAfterSave: false,
      ),
      AppMainDestination.stars => LearnerStarsScreen(childId: childId),
      AppMainDestination.studyPlan => StudyPlannerScreen(childId: childId),
      AppMainDestination.progress => LearningHistoryScreen(
        childId: childId,
        embedded: true,
      ),
    };
  }

  Widget _frame(
    AppMainDestination destination,
    String? childId,
    Widget content,
  ) => Consumer(
    child: content,
    builder: (context, ref, childContent) {
      final dashboard = ref.watch(familyDashboardProvider);
      final learner = dashboard.value?.children
          .where((c) => c.id == childId)
          .firstOrNull;
      final toolbarHeight = BrandedPageTitle.toolbarHeight(context);
      final home = destination == AppMainDestination.home;
      return Scaffold(
        backgroundColor: AppColors.appBackground,
        appBar: AppBar(
          backgroundColor: home ? AppColors.primary : AppColors.appBackground,
          systemOverlayStyle: home ? SystemUiOverlayStyle.light : null,
          toolbarHeight: home ? 0 : toolbarHeight,
          title: home
              ? null
              : destination.isChild
              ? BrandedPageTitle(
                  destination == AppMainDestination.learn &&
                          MediaQuery.sizeOf(context).height < 500
                      ? 'Your Takhti Journey'
                      : learner?.displayName ?? destination.label,
                )
              : BrandedPageTitle(destination.label),
          actions: [
            if (destination.isChild)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ParentAccessButton(
                  onAuthorized: () => _select(AppMainDestination.home),
                ),
              ),
          ],
        ),
        body: Column(
          children: [
            if (destination == AppMainDestination.studyPlan ||
                destination == AppMainDestination.progress)
              const LearnerChooser(),
            Expanded(child: childContent!),
          ],
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final dashboard = ref.watch(familyDashboardProvider);
    final childId = dashboard.value?.selectedChild?.id;
    final destination = ref.watch(appDestinationProvider);
    if (dashboard.hasValue && !dashboard.isLoading) {
      final valid = dashboard.requireValue.children.map((c) => c.id).toSet();
      _pages.removeWhere(
        (key, _) =>
            key != 'home' &&
            key != 'settings' &&
            key != 'explore' &&
            key.split('/').first != 'none' &&
            !valid.contains(key.split('/').first),
      );
    }
    final key =
        destination == AppMainDestination.settings ||
            destination == AppMainDestination.home ||
            destination == AppMainDestination.explore
        ? destination.name
        : '${childId ?? 'none'}/${destination.name}';
    _pages.putIfAbsent(
      key,
      () => KeyedSubtree(
        key: ValueKey(key),
        child: _frame(destination, childId, _page(destination, childId)),
      ),
    );
    final stack = PageStorage(
      bucket: _bucket,
      child: AppPageTransition(
        selectedKey: key,
        position: destination.peers.indexOf(destination),
        pages: _pages,
      ),
    );
    final contextualBody = stack;
    final wide = AppMainNavigationRail.usesRail(MediaQuery.sizeOf(context));
    return PopScope(
      canPop:
          destination == AppMainDestination.home ||
          destination == AppMainDestination.learn,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _select(
            destination.isChild
                ? AppMainDestination.learn
                : AppMainDestination.home,
          );
        }
      },
      child: Scaffold(
        extendBody: !wide,
        backgroundColor: wide && destination == AppMainDestination.home
            ? AppColors.primary
            : AppColors.appBackground,
        body: wide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SafeArea(
                    right: false,
                    child: AppMainNavigationRail(
                      selectedDestination: destination,
                      onDestinationSelected: _select,
                      extended: MediaQuery.sizeOf(context).width >= 1180,
                    ),
                  ),
                  Expanded(child: contextualBody),
                ],
              )
            : Builder(
                builder: (context) => Padding(
                  padding: EdgeInsets.only(
                    bottom: MediaQuery.viewInsetsOf(context).bottom > 0
                        ? 0
                        : (MediaQuery.paddingOf(context).bottom -
                                  (MediaQuery.textScalerOf(context).scale(1) >
                                          1.3
                                      ? 0
                                      : FloatingNotchedNavigationBar
                                            .raisedAreaHeight))
                              .clamp(0.0, double.infinity),
                  ),
                  child: MediaQuery.removePadding(
                    context: context,
                    removeBottom: true,
                    child: contextualBody,
                  ),
                ),
              ),
        bottomNavigationBar: wide
            ? null
            : AppMainNavigationBar(
                selectedDestination: destination,
                onDestinationSelected: _select,
              ),
      ),
    );
  }
}
