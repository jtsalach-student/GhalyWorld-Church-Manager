import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/design_tokens.dart';
import 'motion_widgets.dart';

class NavDestinationSpec {
  final String label;
  final IconData icon;
  final String semanticHint;

  const NavDestinationSpec({
    required this.label,
    required this.icon,
    required this.semanticHint,
  });
}

const List<NavDestinationSpec> kPrimaryNavDestinations = [
  NavDestinationSpec(label: 'Today', icon: LucideIcons.sun, semanticHint: 'Today pastoral summary and urgent actions'),
  NavDestinationSpec(label: 'People', icon: LucideIcons.users, semanticHint: 'Church directory, first-timers, and care'),
  NavDestinationSpec(label: 'Activities', icon: LucideIcons.calendar, semanticHint: 'Services, midweek meetings, attendance, and outreach'),
  NavDestinationSpec(label: 'Messages', icon: LucideIcons.messageSquare, semanticHint: 'Chats and scoped church announcements'),
  NavDestinationSpec(label: 'More', icon: LucideIcons.layoutGrid, semanticHint: 'Finance, reports, groups, leadership, and settings'),
];

/// Floating Glass Bottom Navigation capsule implementing Appendix B §14.
class FloatingGlassNavBar extends ConsumerStatefulWidget {
  final int currentIndex;
  final ValueChanged<int> onSelectIndex;
  final ValueChanged<int>? onReselectCurrentTab;
  final int urgentCareBadge;
  final int unreadMessagesBadge;
  final bool? overrideReduceMotion;
  final bool? overrideReduceVisualEffects;
  final bool? overrideHide;

  const FloatingGlassNavBar({
    super.key,
    required this.currentIndex,
    required this.onSelectIndex,
    this.onReselectCurrentTab,
    this.urgentCareBadge = 0,
    this.unreadMessagesBadge = 0,
    this.overrideReduceMotion,
    this.overrideReduceVisualEffects,
    this.overrideHide,
  });

  @override
  ConsumerState<FloatingGlassNavBar> createState() => _FloatingGlassNavBarState();
}

class _FloatingGlassNavBarState extends ConsumerState<FloatingGlassNavBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bounceCtrl;
  late final Animation<double> _translateYAnim;
  late final Animation<double> _scaleAnim;
  int? _bouncingIndex;

  @override
  void initState() {
    super.initState();
    _bounceCtrl = AnimationController(vsync: this, duration: DesignTokens.navBounceTotal);
    _translateYAnim = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.0, end: DesignTokens.navBouncePeakTranslateY)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 90,
      ),
      TweenSequenceItem(
        tween: Tween<double>(
          begin: DesignTokens.navBouncePeakTranslateY,
          end: DesignTokens.navBounceSettleTranslateY,
        ).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 85,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: DesignTokens.navBounceSettleTranslateY, end: 0.0)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 85,
      ),
    ]).animate(_bounceCtrl);

    _scaleAnim = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: DesignTokens.navBouncePeakScale)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 90,
      ),
      TweenSequenceItem(
        tween: Tween<double>(
          begin: DesignTokens.navBouncePeakScale,
          end: DesignTokens.navBounceSettleScale,
        ).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 85,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: DesignTokens.navBounceSettleScale, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 85,
      ),
    ]).animate(_bounceCtrl);
  }

  @override
  void dispose() {
    _bounceCtrl.dispose();
    super.dispose();
  }

  bool _shouldReduceMotion(BuildContext context, AppPreferencesState prefs) {
    return widget.overrideReduceMotion ?? (prefs.reduceMotion || MediaQuery.disableAnimationsOf(context));
  }

  void _startBounceFor(int index, bool reduceMotion) {
    if (reduceMotion) {
      _bouncingIndex = null;
      _bounceCtrl.value = 1.0;
      return;
    }
    setState(() {
      _bouncingIndex = index;
    });
    _bounceCtrl.forward(from: 0.0);
  }

  @override
  void didUpdateWidget(covariant FloatingGlassNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.currentIndex != oldWidget.currentIndex) {
      final prefs = ref.read(appPreferencesProvider);
      _startBounceFor(widget.currentIndex, _shouldReduceMotion(context, prefs));
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(appPreferencesProvider);
    final providerHide = ref.watch(hideBottomNavProvider);
    final keyboardOpen =
        MediaQuery.viewInsetsOf(context).bottom > 0 || View.of(context).viewInsets.bottom > 0;
    final hidden = widget.overrideHide ?? (providerHide || keyboardOpen);

    if (hidden) {
      return const SizedBox.shrink(key: Key('floating-nav-hidden'));
    }

    final reduceMotion = _shouldReduceMotion(context, prefs);
    final reduceEffects = widget.overrideReduceVisualEffects ?? (prefs.reduceVisualEffects || prefs.highContrast);
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final capsuleContent = Container(
      height: DesignTokens.navCapsuleHeight,
      decoration: BoxDecoration(
        color: isDark
            ? (reduceEffects ? DesignTokens.surface : const Color(0xCC11192B))
            : (reduceEffects ? Colors.white : const Color(0xF2FFFFFF)),
        borderRadius: BorderRadius.circular(DesignTokens.navCapsuleRadius),
        border: Border.all(
          color: isDark
              ? (reduceEffects
                  ? DesignTokens.inkSecondary
                  : DesignTokens.spatialGlassBorder)
              : const Color(0xFFCBD5E1),
          width: 1.0,
        ),
        boxShadow: DesignTokens.softShadow,
      ),
      padding: const EdgeInsets.symmetric(horizontal: DesignTokens.space8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: List.generate(kPrimaryNavDestinations.length, (i) {
          final item = kPrimaryNavDestinations[i];
          final active = i == widget.currentIndex;
          final badgeCount = i == 0
              ? widget.urgentCareBadge
              : i == 3
                  ? widget.unreadMessagesBadge
                  : 0;

          final color = active
              ? DesignTokens.primary
              : (isDark ? DesignTokens.inkSecondary : const Color(0xFF334155));

          return Expanded(
            child: Semantics(
              button: true,
              selected: active,
              label: badgeCount > 0 ? '${item.label}, $badgeCount items' : item.label,
              hint: item.semanticHint,
              child: InkWell(
                key: Key('nav-tab-$i'),
                borderRadius: BorderRadius.circular(DesignTokens.radiusCard),
                onTap: () {
                  if (active) {
                    widget.onReselectCurrentTab?.call(i);
                  } else {
                    widget.onSelectIndex(i);
                  }
                },
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: DesignTokens.minTouchTarget,
                    minHeight: DesignTokens.minTouchTarget,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedBuilder(
                        animation: _bounceCtrl,
                        builder: (context, child) {
                          final shouldBounce = !reduceMotion && _bouncingIndex == i && _bounceCtrl.isAnimating;
                          final dy = shouldBounce ? _translateYAnim.value : 0.0;
                          final scale = shouldBounce ? _scaleAnim.value : 1.0;
                          return Transform(
                            key: Key('nav-icon-transform-$i'),
                            alignment: Alignment.center,
                            transform: Matrix4.identity()
                              ..translateByDouble(0.0, dy, 0.0, 1.0)
                              ..scaleByDouble(scale, scale, 1.0, 1.0),
                            child: child,
                          );
                        },
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Icon(item.icon, size: 22, color: color),
                            if (badgeCount > 0)
                              Positioned(
                                right: -7,
                                top: -5,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: i == 0 ? DesignTokens.warning : DesignTokens.primary,
                                    borderRadius: BorderRadius.circular(DesignTokens.radiusPill),
                                  ),
                                  child: Text(
                                    badgeCount > 99 ? '99+' : '$badgeCount',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 3),
                      StableBoldText(
                        item.label,
                        boldWeight: FontWeight.w700,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                          color: color,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 3),
                      AnimatedContainer(
                        key: Key('nav-dot-$i'),
                        duration: reduceMotion ? Duration.zero : DesignTokens.navDotTransition,
                        curve: Curves.easeOutCubic,
                        height: 4,
                        width: active ? 16 : 0,
                        decoration: BoxDecoration(
                          color: active ? DesignTokens.primary : Colors.transparent,
                          borderRadius: BorderRadius.circular(DesignTokens.radiusPill),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );

    return SafeArea(
      top: false,
      bottom: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          DesignTokens.navCapsuleHorizontalMargin,
          0,
          DesignTokens.navCapsuleHorizontalMargin,
          DesignTokens.navCapsuleBottomGap + bottomInset,
        ),
        child: Align(
          alignment: Alignment.bottomCenter,
          heightFactor: 1.0,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: DesignTokens.navCapsuleMaxWidth),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(DesignTokens.navCapsuleRadius),
              child: reduceEffects
                  ? KeyedSubtree(key: const Key('nav-opaque-surface'), child: capsuleContent)
                  : BackdropFilter(
                      key: const Key('nav-blur-filter'),
                      filter: ImageFilter.blur(
                        sigmaX: DesignTokens.navBlurSigma,
                        sigmaY: DesignTokens.navBlurSigma,
                      ),
                      child: capsuleContent,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
