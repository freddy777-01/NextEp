import 'dart:async';
import 'dart:ui' show ImageFilter, lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/updates/update_providers.dart';
import '../../../core/updates/whats_new_provider.dart';
import '../../../core/widgets/nextep_cinema_pattern_background.dart';
import '../../profile/presentation/widgets/app_update_sheet.dart';
import '../../profile/presentation/widgets/whats_new_modal.dart';
import '../../tracking/data/tracking_providers.dart';

class _NavItemSpec {
  const _NavItemSpec({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

const List<_NavItemSpec> _kNavItems = [
  _NavItemSpec(
    label: 'Shows',
    icon: Icons.tv_outlined,
    selectedIcon: Icons.tv_rounded,
  ),
  _NavItemSpec(
    label: 'Movies',
    icon: Icons.local_movies_outlined,
    selectedIcon: Icons.local_movies_rounded,
  ),
  _NavItemSpec(
    label: 'Explore',
    icon: Icons.search_outlined,
    selectedIcon: Icons.search_rounded,
  ),
  _NavItemSpec(
    label: 'Calendar',
    icon: Icons.calendar_month_outlined,
    selectedIcon: Icons.calendar_month_rounded,
  ),
  _NavItemSpec(
    label: 'Profile',
    icon: Icons.person_outline_rounded,
    selectedIcon: Icons.person_rounded,
  ),
];

const List<String> _kTabRoutes = [
  AppRoutes.shows,
  AppRoutes.movies,
  AppRoutes.explore,
  AppRoutes.calendar,
  AppRoutes.profile,
];

/// Persistent outer navigation shell keeping the elastic Misty Seafoam bottom
/// navigation bar reachable even when browsing deep into Media Details,
/// "More Like This", Catalog Feeds, Library, or About screens.
class AppShellScreen extends ConsumerStatefulWidget {
  const AppShellScreen({
    required this.location,
    required this.shellNavigatorKey,
    required this.child,
    super.key,
  });

  final String location;
  final GlobalKey<NavigatorState> shellNavigatorKey;
  final Widget child;

  @override
  ConsumerState<AppShellScreen> createState() => _AppShellScreenState();
}

class _AppShellScreenState extends ConsumerState<AppShellScreen> {
  int _activeTabIndex = 0;

  bool _whatsNewChecked = false;

  @override
  void initState() {
    super.initState();
    _syncTabIndex(widget.location);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref.read(appUpdateControllerProvider.notifier).checkOnStartupIfDue(),
      );
      unawaited(
        ref.read(continuingShowsSyncProvider.notifier).syncOnStartupIfDue(),
      );
      unawaited(_maybeShowWhatsNew());
    });
  }

  Future<void> _maybeShowWhatsNew() async {
    if (_whatsNewChecked) return;
    _whatsNewChecked = true;
    final controller = ref.read(whatsNewControllerProvider);
    final pending = await controller.checkPendingOnStartup();
    if (pending == null || !mounted) return;
    await controller.markVersionSeen(pending.installedVersion);
    if (!mounted) return;
    await showWhatsNewModal(
      context,
      release: pending.release,
      installedVersion: pending.installedVersion,
    );
  }

  @override
  void didUpdateWidget(covariant AppShellScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.location != widget.location) {
      FocusManager.instance.primaryFocus?.unfocus();
      _syncTabIndex(widget.location);
    }
  }

  void _syncTabIndex(String path) {
    if (path == AppRoutes.shows) {
      _activeTabIndex = 0;
    } else if (path == AppRoutes.movies) {
      _activeTabIndex = 1;
    } else if (path == AppRoutes.explore ||
        path.startsWith('/explore/feed/') ||
        path.startsWith('/explore/for-you/')) {
      _activeTabIndex = 2;
    } else if (path == AppRoutes.calendar) {
      _activeTabIndex = 3;
    } else if (path == AppRoutes.profile || path.startsWith('/profile/')) {
      _activeTabIndex = 4;
    }
    // For `/explore/detail/...`, preserve `_activeTabIndex` so the user stays
    // anchored to whichever tab they opened the title from.
  }

  void _onDestinationSelected(int index) {
    FocusManager.instance.primaryFocus?.unfocus();
    if (index != _activeTabIndex) {
      HapticFeedback.selectionClick();
    }
    setState(() => _activeTabIndex = index);

    // Pop any imperative sub-pages (e.g. RelatedMediaScreen) sitting on top of
    // GoRouter's page stack, then jump directly back to the chosen root tab.
    widget.shellNavigatorKey.currentState
        ?.popUntil((route) => route.settings is Page);
    context.go(_kTabRoutes[index]);
  }

  @override
  Widget build(BuildContext context) {
    return NextEpCinemaPatternBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: true,
        body: widget.child,
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppUpdateBanner(),
            ElasticBottomNavBar(
              selectedIndex: _activeTabIndex,
              onDestinationSelected: _onDestinationSelected,
            ),
          ],
        ),
      ),
    );
  }
}

/// Custom Material 3-styled bottom navigation bar whose active Misty Seafoam pill
/// stretches and glides elastically from the previous menu to the newly tapped menu.
class ElasticBottomNavBar extends StatefulWidget {
  const ElasticBottomNavBar({
    required this.selectedIndex,
    required this.onDestinationSelected,
    super.key,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  @override
  State<ElasticBottomNavBar> createState() => _ElasticBottomNavBarState();
}

class _ElasticBottomNavBarState extends State<ElasticBottomNavBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pillController;
  double _fromIndex = 0;
  double _toIndex = 0;

  static const double _pillWidth = 64.0;
  static const double _pillHeight = 32.0;
  static const double _barHeight = 72.0;

  @override
  void initState() {
    super.initState();
    _fromIndex = widget.selectedIndex.toDouble();
    _toIndex = widget.selectedIndex.toDouble();
    _pillController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 440),
      value: 1.0,
    );
  }

  @override
  void didUpdateWidget(covariant ElasticBottomNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex) {
      // Capture current mid-flight center if user taps rapidly between menus.
      final currentMid = lerpDouble(
        _fromIndex,
        _toIndex,
        Curves.easeInOutCubic.transform(_pillController.value),
      )!;
      _fromIndex = currentMid;
      _toIndex = widget.selectedIndex.toDouble();
      final distance = (_toIndex - _fromIndex).abs();
      _pillController.duration = Duration(
        milliseconds: (380 + distance * 35).round().clamp(380, 520),
      );
      _pillController.reset();
      unawaited(_pillController.forward());
    }
  }

  @override
  void dispose() {
    _pillController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final baseBg =
        theme.navigationBarTheme.backgroundColor ?? colors.surfaceContainer;
    final frostedBg = baseBg.withValues(alpha: isDark ? 0.46 : 0.44);

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 3.2, sigmaY: 3.2),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: frostedBg,
            border: Border(
              top: BorderSide(
                color: colors.outline.withValues(alpha: isDark ? 0.35 : 0.40),
              ),
            ),
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: _barHeight,
              child: LayoutBuilder(
            builder: (context, constraints) {
              final count = _kNavItems.length;
              final itemWidth = constraints.maxWidth / count;

              return Stack(
                children: [
                  // Elastic stretching & sliding Misty Seafoam pill behind icons
                  AnimatedBuilder(
                    animation: _pillController,
                    builder: (context, _) {
                      final t = disableAnimations ? 1.0 : _pillController.value;
                      final startCenter = (_fromIndex + 0.5) * itemWidth;
                      final endCenter = (_toIndex + 0.5) * itemWidth;
                      final movingRight = endCenter >= startCenter;

                      final startLeft = startCenter - _pillWidth / 2;
                      final startRight = startCenter + _pillWidth / 2;
                      final endLeft = endCenter - _pillWidth / 2;
                      final endRight = endCenter + _pillWidth / 2;

                      // Leading edge arrives faster with elastic overshoot;
                      // trailing edge follows smoothly to create liquid stretch.
                      final lead = Curves.easeOutBack.transform(t);
                      final trail = Curves.easeInOutCubic.transform(t);

                      var left = movingRight
                          ? lerpDouble(startLeft, endLeft, trail)!
                          : lerpDouble(startLeft, endLeft, lead)!;
                      var right = movingRight
                          ? lerpDouble(startRight, endRight, lead)!
                          : lerpDouble(startRight, endRight, trail)!;

                      // Keep multi-tab stretch sleek and compact (max ~1.65x pill width).
                      const maxStretchWidth = _pillWidth * 1.65;
                      if (right - left > maxStretchWidth) {
                        if (movingRight) {
                          left = right - maxStretchWidth;
                        } else {
                          right = left + maxStretchWidth;
                        }
                      }

                      final width = (right - left).clamp(
                        _pillWidth * 0.88,
                        constraints.maxWidth,
                      );
                      final clampedLeft =
                          left.clamp(4.0, constraints.maxWidth - width - 4.0);

                      // Subtle vertical squash while stretched in flight.
                      final extraRatio =
                          ((width - _pillWidth) / _pillWidth).clamp(0.0, 0.65);
                      final height = _pillHeight * (1.0 - extraRatio * 0.14);
                      final top = 12.0 + (_pillHeight - height) / 2;

                      return Positioned(
                        left: clampedLeft,
                        top: top,
                        width: width,
                        height: height,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: colors.primaryContainer,
                            borderRadius: BorderRadius.circular(height / 2),
                          ),
                        ),
                      );
                    },
                  ),

                  // Interactive tab items rendered cleanly above the sliding pill
                  Row(
                    children: [
                      for (var i = 0; i < count; i++)
                        Expanded(
                          child: _ElasticNavItem(
                            spec: _kNavItems[i],
                            selected: i == widget.selectedIndex,
                            onTap: () => widget.onDestinationSelected(i),
                          ),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
        ),
      ),
    );
  }
}

class _ElasticNavItem extends StatelessWidget {
  const _ElasticNavItem({
    required this.spec,
    required this.selected,
    required this.onTap,
  });

  final _NavItemSpec spec;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Semantics(
      selected: selected,
      button: true,
      label: spec.label,
      child: InkWell(
        onTap: onTap,
        splashFactory: InkSparkle.splashFactory,
        borderRadius: BorderRadius.circular(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(height: 2),
            SizedBox(
              height: 32,
              child: Center(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  transitionBuilder: (child, anim) => ScaleTransition(
                    scale: Tween<double>(begin: 0.80, end: 1.0).animate(
                      CurvedAnimation(
                        parent: anim,
                        curve: Curves.easeOutBack,
                      ),
                    ),
                    child: child,
                  ),
                  child: Icon(
                    selected ? spec.selectedIcon : spec.icon,
                    key: ValueKey('${spec.label}_$selected'),
                    size: 24,
                    color: selected
                        ? colors.onPrimaryContainer
                        : colors.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              style: theme.textTheme.labelSmall!.copyWith(
                color: selected ? colors.onSurface : colors.onSurfaceVariant,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
              child: Text(
                spec.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Keeps all 5 tab branches alive (preserving scroll & sub-tab state) while
/// smoothly fading and subtly sliding the active tab into view.
class AnimatedBranchStack extends StatefulWidget {
  const AnimatedBranchStack({
    required this.currentIndex,
    required this.children,
    super.key,
  });

  final int currentIndex;
  final List<Widget> children;

  @override
  State<AnimatedBranchStack> createState() => _AnimatedBranchStackState();
}

class _AnimatedBranchStackState extends State<AnimatedBranchStack>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _movingRight = true;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      value: 1.0,
    );
  }

  @override
  void didUpdateWidget(covariant AnimatedBranchStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex) {
      _movingRight = widget.currentIndex >= oldWidget.currentIndex;
      _controller
        ..reset()
        ..forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return Stack(
      fit: StackFit.expand,
      children: [
        for (var i = 0; i < widget.children.length; i++)
          _BranchSlot(
            isActive: i == widget.currentIndex,
            movingRight: _movingRight,
            disableAnimations: disableAnimations,
            animation: _controller,
            child: widget.children[i],
          ),
      ],
    );
  }
}

class _BranchSlot extends StatelessWidget {
  const _BranchSlot({
    required this.isActive,
    required this.movingRight,
    required this.disableAnimations,
    required this.animation,
    required this.child,
  });

  final bool isActive;
  final bool movingRight;
  final bool disableAnimations;
  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Offstage(
      offstage: !isActive,
      child: ExcludeFocus(
        excluding: !isActive,
        child: TickerMode(
          enabled: isActive,
          child: (!isActive || disableAnimations)
              ? child
              : AnimatedBuilder(
                  animation: animation,
                  builder: (context, child) {
                    final t = Curves.easeOutCubic.transform(animation.value);
                    final dx = (1.0 - t) * (movingRight ? 14.0 : -14.0);
                    return Opacity(
                      opacity: (0.45 + 0.55 * t).clamp(0.0, 1.0),
                      child: Transform.translate(
                        offset: Offset(dx, 0),
                        child: child,
                      ),
                    );
                  },
                  child: child,
                ),
        ),
      ),
    );
  }
}
