import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/design_tokens.dart';

/// Restrained neutral slate backdrop without decorative gradient blooms.
class SpatialBackdropShell extends ConsumerWidget {
  final Widget child;

  const SpatialBackdropShell({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: child,
    );
  }
}

/// Consolidated frosted dark glass bento card container with hover lift & entrance polish.
class SpatialGlassPanel extends ConsumerStatefulWidget {
  final String? title;
  final String? subtitle;
  final IconData? icon;
  final Color? iconColor;
  final Widget? trailing;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final VoidCallback? onTap;
  final int animationIndex;

  const SpatialGlassPanel({
    super.key,
    this.title,
    this.subtitle,
    this.icon,
    this.iconColor,
    this.trailing,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.borderRadius = DesignTokens.spatialPanelRadius,
    this.onTap,
    this.animationIndex = 0,
  });

  @override
  ConsumerState<SpatialGlassPanel> createState() => _SpatialGlassPanelState();
}

class _SpatialGlassPanelState extends ConsumerState<SpatialGlassPanel> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(appPreferencesProvider);
    final reduceMotion =
        prefs.reduceMotion || MediaQuery.disableAnimationsOf(context);
    final interactive = widget.onTap != null;

    final colorScheme = Theme.of(context).colorScheme;
    final bgColor = _hovered && interactive
        ? colorScheme.surfaceContainerLow
        : colorScheme.surface;

    final decoration = BoxDecoration(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      color: bgColor,
      border: Border.all(
        color: prefs.highContrast
            ? colorScheme.onSurface
            : (_hovered && interactive
                  ? colorScheme.primary
                  : colorScheme.outlineVariant),
        width: prefs.highContrast ? 1.5 : 1.0,
      ),
      boxShadow: colorScheme.brightness == Brightness.dark
          ? null
          : const [
              BoxShadow(
                color: Color(0x0C0F172A),
                blurRadius: 16,
                offset: Offset(0, 6),
              ),
            ],
    );

    Widget content = Padding(
      padding: widget.padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.title != null || widget.trailing != null) ...[
            _PanelHeaderRow(
              title: widget.title,
              subtitle: widget.subtitle,
              icon: widget.icon,
              iconColor: widget.iconColor,
              trailing: widget.trailing,
            ),
            const SizedBox(height: 12),
          ],
          widget.child,
        ],
      ),
    );

    if (interactive) {
      content = InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(widget.borderRadius),
        child: content,
      );
    }

    final box = AnimatedContainer(
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
      decoration: decoration,
      child: Material(type: MaterialType.transparency, child: content),
    );

    final hoverWrapped = MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: box,
    );

    return SpatialAnimatedEntrance(
      index: widget.animationIndex,
      child: hoverWrapped,
    );
  }
}

class _PanelHeaderRow extends StatelessWidget {
  final String? title;
  final String? subtitle;
  final IconData? icon;
  final Color? iconColor;
  final Widget? trailing;

  const _PanelHeaderRow({
    this.title,
    this.subtitle,
    this.icon,
    this.iconColor,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final scaled14 = MediaQuery.textScalerOf(context).scale(14);
    return LayoutBuilder(
      builder: (context, constraints) {
        final stackTrailingBelow =
            trailing != null && (constraints.maxWidth < 380 || scaled14 > 20);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (title != null)
                    Text(
                      title!,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Theme.of(context).colorScheme.onSurface,
                        letterSpacing: -0.15,
                      ),
                    ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (stackTrailingBelow) ...[
                    const SizedBox(height: 8),
                    trailing!,
                  ],
                ],
              ),
            ),
            if (!stackTrailingBelow && trailing != null) ...[
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * 0.44,
                ),
                child: trailing!,
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Compact inner sub-tile inside a consolidated SpatialGlassPanel.
class SpatialInnerTile extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final Color? borderColor;
  final Color? fillColor;
  final EdgeInsetsGeometry padding;
  final double borderRadius;

  const SpatialInnerTile({
    super.key,
    required this.child,
    this.onTap,
    this.borderColor,
    this.fillColor,
    this.padding = const EdgeInsets.all(14),
    this.borderRadius = 16,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: fillColor ?? Theme.of(context).colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(borderRadius),
        side: BorderSide(
          color: borderColor ?? Theme.of(context).colorScheme.outlineVariant,
          width: 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? Padding(padding: padding, child: child)
          : InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(borderRadius),
              child: Padding(padding: padding, child: child),
            ),
    );
  }
}

/// Interactive status icon box with notification count badge.
/// Red when undone (`pendingCount > 0`), Green when complete (`pendingCount == 0`).
class StatusBadgeIconTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final int pendingCount;
  final String? doneSubtitle;
  final String? pendingSubtitle;
  final VoidCallback? onTap;
  final bool useAmberWhenPending;
  final bool compact;
  final bool vertical;

  const StatusBadgeIconTile({
    super.key,
    required this.icon,
    required this.label,
    required this.pendingCount,
    this.doneSubtitle,
    this.pendingSubtitle,
    this.onTap,
    this.useAmberWhenPending = false,
    this.compact = false,
    this.vertical = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDone = pendingCount <= 0;
    final statusColor = isDone
        ? DesignTokens.success
        : (useAmberWhenPending
              ? DesignTokens.warning
              : const Color(0xFFFF3B5C));
    final tileFill = isDone
        ? const Color(0xFF0E2C22)
        : (useAmberWhenPending
              ? const Color(0xFF332610)
              : const Color(0xFF391421));
    final glowColor = isDone
        ? DesignTokens.spatialGlowGreen
        : (useAmberWhenPending
              ? const Color(0x55FBBF24)
              : DesignTokens.spatialGlowRed);
    final subtitleText = isDone
        ? (doneSubtitle ?? 'Done')
        : (pendingSubtitle ?? '$pendingCount pending');

    final iconBox = Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: compact ? 44 : 50,
          height: compact ? 44 : 50,
          decoration: BoxDecoration(
            color: tileFill,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: statusColor.withValues(alpha: 0.72),
              width: 1.4,
            ),
            boxShadow: [
              BoxShadow(color: glowColor, blurRadius: 12, spreadRadius: 0),
            ],
          ),
          child: Icon(icon, color: statusColor, size: compact ? 20 : 23),
        ),
        Positioned(
          top: -6,
          right: -6,
          child: Container(
            constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: statusColor,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: const Color(0xFF0E1626), width: 2),
              boxShadow: [BoxShadow(color: glowColor, blurRadius: 8)],
            ),
            child: Center(
              child: isDone
                  ? const Icon(Icons.check, size: 12, color: Colors.white)
                  : Text(
                      pendingCount > 99 ? '99+' : '$pendingCount',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        height: 1.1,
                      ),
                    ),
            ),
          ),
        ),
      ],
    );

    return Semantics(
      button: onTap != null,
      label: '$label: ${isDone ? "done" : "$pendingCount pending"}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            constraints: const BoxConstraints(
              minHeight: DesignTokens.minTouchTarget,
            ),
            padding: EdgeInsets.symmetric(
              horizontal: vertical ? 16 : (compact ? 10 : 12),
              vertical: vertical ? 14 : (compact ? 10 : 12),
            ),
            decoration: BoxDecoration(
              color: DesignTokens.isDark(context)
                  ? DesignTokens.spatialInnerTileFill
                  : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(vertical ? 20 : 16),
              border: Border.all(color: statusColor.withValues(alpha: 0.36)),
            ),
            child: vertical
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          iconBox,
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: statusColor.withValues(alpha: 0.45),
                              ),
                            ),
                            child: Text(
                              isDone ? 'Done' : 'Open',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: statusColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            subtitleText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: statusColor,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: DesignTokens.ink(context),
                            ),
                          ),
                        ],
                      ),
                    ],
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      iconBox,
                      const SizedBox(width: 12),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: DesignTokens.ink(context),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              subtitleText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: statusColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Circular spatial radial progress gauge matching Image 1's dial widget.
class SpatialCircularGauge extends StatelessWidget {
  final double progress; // 0.0 to 1.0
  final String valueText;
  final String label;
  final String? sublabel;
  final Color activeColor;
  final double size;

  const SpatialCircularGauge({
    super.key,
    required this.progress,
    required this.valueText,
    required this.label,
    this.sublabel,
    this.activeColor = DesignTokens.primary,
    this.size = 152,
  });

  @override
  Widget build(BuildContext context) {
    final clamped = progress.clamp(0.0, 1.0);
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      label: '$label: $valueText${sublabel != null ? ", $sublabel" : ""}',
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0.0, end: clamped),
        duration: disableAnim
            ? Duration.zero
            : const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (context, animValue, child) {
          return SizedBox(
            width: size,
            height: size,
            child: CustomPaint(
              painter: _SpatialGaugePainter(
                progress: animValue,
                activeColor: activeColor,
                trackColor: DesignTokens.isDark(context)
                    ? DesignTokens.spatialTrack
                    : const Color(0xFFE2E8F0),
              ),
              child: child,
            ),
          );
        },
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(size * 0.25),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    valueText,
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                      color: DesignTokens.ink(context),
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: DesignTokens.inkMutedFor(context),
                    ),
                  ),
                  if (sublabel != null && sublabel!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      sublabel!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11,
                        color: DesignTokens.inkMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SpatialGaugePainter extends CustomPainter {
  final double progress;
  final Color activeColor;
  final Color trackColor;

  _SpatialGaugePainter({
    required this.progress,
    required this.activeColor,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final strokeWidth = (size.width * 0.082).clamp(8.0, 14.0);
    final radius = (size.width / 2) - strokeWidth;

    const startAngle = math.pi * 0.75; // 135 deg
    const totalSweep = math.pi * 1.5; // 270 deg

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawArc(rect, startAngle, totalSweep, false, trackPaint);

    if (progress <= 0) return;

    final sweepAngle = totalSweep * progress;
    final glowPaint = Paint()
      ..color = activeColor.withValues(alpha: 0.34)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth + 6
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawArc(rect, startAngle, sweepAngle, false, glowPaint);

    final activePaint = Paint()
      ..shader = SweepGradient(
        startAngle: startAngle,
        endAngle: startAngle + totalSweep,
        colors: [
          activeColor,
          Color.lerp(activeColor, Colors.white, 0.32) ?? activeColor,
        ],
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, startAngle, sweepAngle, false, activePaint);
  }

  @override
  bool shouldRepaint(covariant _SpatialGaugePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.activeColor != activeColor;
}

/// Data item for [SpatialPillBarChart].
class SpatialBarItem {
  final String label;
  final double value;
  final bool highlighted;
  final Color? color;
  final VoidCallback? onTap;

  const SpatialBarItem({
    required this.label,
    required this.value,
    this.highlighted = false,
    this.color,
    this.onTap,
  });
}

/// Rounded stadium vertical pill bar chart matching Image 1's Power Consumption card.
class SpatialPillBarChart extends StatelessWidget {
  final List<SpatialBarItem> bars;
  final double height;
  final String? unitLabel;

  const SpatialPillBarChart({
    super.key,
    required this.bars,
    this.height = 148,
    this.unitLabel,
  });

  @override
  Widget build(BuildContext context) {
    if (bars.isEmpty) {
      return const SizedBox(
        height: 90,
        child: Center(
          child: Text(
            'No chart metrics yet',
            style: TextStyle(color: DesignTokens.inkMuted),
          ),
        ),
      );
    }

    final maxVal = bars.fold<double>(1.0, (m, b) => math.max(m, b.value));
    final chartHeight = math.max(96.0, height - 28.0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: chartHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // Subtle Y-axis labels matching Image 1
              Padding(
                padding: const EdgeInsets.only(right: 10, bottom: 2),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${maxVal.round()}${unitLabel ?? ''}',
                      style: const TextStyle(
                        fontSize: 10,
                        color: DesignTokens.inkMuted,
                      ),
                    ),
                    Text(
                      '${(maxVal / 2).round()}${unitLabel ?? ''}',
                      style: const TextStyle(
                        fontSize: 10,
                        color: DesignTokens.inkMuted,
                      ),
                    ),
                    Text(
                      '0${unitLabel ?? ''}',
                      style: const TextStyle(
                        fontSize: 10,
                        color: DesignTokens.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (final item in bars)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 5),
                          child: _SinglePillColumn(
                            item: item,
                            maxVal: maxVal,
                            maxBarHeight: chartHeight - 8,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const SizedBox(width: 28),
            Expanded(
              child: Row(
                children: [
                  for (final item in bars)
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Text(
                            item.label,
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: item.highlighted
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: item.highlighted
                                  ? DesignTokens.ink(context)
                                  : DesignTokens.inkMuted,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SinglePillColumn extends StatelessWidget {
  final SpatialBarItem item;
  final double maxVal;
  final double maxBarHeight;

  const _SinglePillColumn({
    required this.item,
    required this.maxVal,
    required this.maxBarHeight,
  });

  @override
  Widget build(BuildContext context) {
    final ratio = (item.value / maxVal).clamp(0.08, 1.0);
    final barHeight = math.max(14.0, maxBarHeight * ratio);
    final barColor =
        item.color ??
        (item.highlighted ? DesignTokens.primary : const Color(0xFF47556D));
    final disableAnim = MediaQuery.disableAnimationsOf(context);

    final pill = Tooltip(
      message: '${item.label}: ${item.value.round()}',
      child: Container(
        height: maxBarHeight,
        alignment: Alignment.bottomCenter,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 10.0, end: barHeight),
          duration: disableAnim
              ? Duration.zero
              : const Duration(milliseconds: 550),
          curve: Curves.easeOutCubic,
          builder: (context, animH, _) {
            return Container(
              width: 18,
              height: animH,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                gradient: item.highlighted || item.color != null
                    ? LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color.lerp(barColor, Colors.white, 0.2) ?? barColor,
                          barColor,
                        ],
                      )
                    : null,
                color: item.highlighted || item.color != null ? null : barColor,
                boxShadow: item.highlighted || item.color != null
                    ? [
                        BoxShadow(
                          color: barColor.withValues(alpha: 0.45),
                          blurRadius: 12,
                          offset: const Offset(0, 3),
                        ),
                      ]
                    : null,
              ),
            );
          },
        ),
      ),
    );

    if (item.onTap == null) return pill;
    return InkWell(
      onTap: item.onTap,
      borderRadius: BorderRadius.circular(12),
      child: pill,
    );
  }
}

/// Destination entry for [SpatialSideRail].
class SpatialNavDestination {
  final IconData icon;
  final String label;
  final int badgeCount;
  final bool badgeDoneWhenZero;

  const SpatialNavDestination({
    required this.icon,
    required this.label,
    this.badgeCount = 0,
    this.badgeDoneWhenZero = false,
  });
}

/// Left floating frosted glass navigation pill matching the Spatial UI sidebar:
/// compact, vertically centered, rounded icon-only items with no text labels.
class SpatialSideRail extends ConsumerWidget {
  final int currentIndex;
  final List<SpatialNavDestination> destinations;
  final ValueChanged<int> onSelectIndex;
  final String userInitials;
  final VoidCallback? onSettingsTap;
  final VoidCallback? onProfileTap;
  final VoidCallback? onLogoutTap;

  const SpatialSideRail({
    super.key,
    required this.currentIndex,
    required this.destinations,
    required this.onSelectIndex,
    this.userInitials = 'GW',
    this.onSettingsTap,
    this.onProfileTap,
    this.onLogoutTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(appPreferencesProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final railBody = Container(
      width: 224,
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: prefs.highContrast
              ? colorScheme.onSurface
              : colorScheme.outlineVariant,
        ),
        boxShadow: prefs.reduceVisualEffects || prefs.highContrast
            ? null
            : DesignTokens.softShadow,
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: colorScheme.primary,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: const Text(
                  'GW',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'GhalyWorld',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    Text(
                      'Church Manager',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          for (var i = 0; i < destinations.length; i++)
            Padding(
              padding: EdgeInsets.only(
                bottom: i == destinations.length - 1 ? 0 : 4,
              ),
              child: _RailItem(
                key: Key('nav-tab-$i'),
                destination: destinations[i],
                selected: i == currentIndex,
                onTap: () => onSelectIndex(i),
              ),
            ),
          const SizedBox(height: 18),
          Divider(height: 1, color: colorScheme.outlineVariant),
          const SizedBox(height: 10),
          if (onSettingsTap != null) ...[
            _RailAction(
              key: const Key('rail-settings-btn'),
              label: 'Settings',
              icon: LucideIcons.settings,
              onTap: onSettingsTap!,
            ),
          ],
          _RailAction(
            key: const Key('rail-profile-btn'),
            label: 'Workspace & account',
            icon: LucideIcons.userRound,
            onTap: onProfileTap,
            leadingLabel: userInitials,
          ),
          if (onLogoutTap != null) ...[
            _RailAction(
              key: const Key('rail-logout-btn'),
              label: 'Log out',
              icon: LucideIcons.logOut,
              onTap: onLogoutTap!,
              color: colorScheme.error,
            ),
          ],
          const SizedBox(height: 8),
          Divider(height: 1, color: colorScheme.outlineVariant),
          const SizedBox(height: 6),
          Tooltip(
            message: prefs.darkMode
                ? 'Switch to Light Mode'
                : 'Switch to Dark Mode',
            child: InkWell(
              key: const Key('rail-theme-btn'),
              borderRadius: BorderRadius.circular(12),
              onTap: () =>
                  ref.read(appPreferencesProvider.notifier).toggleDarkMode(),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Icon(
                      prefs.darkMode ? LucideIcons.sun : LucideIcons.moon,
                      size: 18,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        prefs.darkMode ? 'Light appearance' : 'Dark appearance',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );

    return Center(child: SingleChildScrollView(child: railBody));
  }
}

class _RailAction extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final Color? color;
  final String? leadingLabel;

  const _RailAction({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.color,
    this.leadingLabel,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final itemColor = color ?? scheme.onSurfaceVariant;
    return Tooltip(
      message: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              children: [
                if (leadingLabel != null)
                  CircleAvatar(
                    radius: 15,
                    backgroundColor: scheme.primaryContainer,
                    child: Text(
                      leadingLabel!,
                      style: TextStyle(
                        color: scheme.onPrimaryContainer,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  )
                else
                  Icon(icon, size: 18, color: itemColor),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: itemColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  final SpatialNavDestination destination;
  final bool selected;
  final VoidCallback onTap;

  const _RailItem({
    super.key,
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final selectedColor = scheme.primary;

    return Tooltip(
      message: destination.label,
      child: Semantics(
        button: true,
        selected: selected,
        label: destination.label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: selected
                    ? selectedColor.withValues(alpha: 0.12)
                    : Colors.transparent,
              ),
              child: Row(
                children: [
                  Icon(
                    destination.icon,
                    size: 19,
                    color: selected ? selectedColor : scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      destination.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: selected ? selectedColor : scheme.onSurface,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                  if (destination.badgeCount > 0 ||
                      destination.badgeDoneWhenZero)
                    Container(
                      constraints: const BoxConstraints(
                        minWidth: 18,
                        minHeight: 18,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      decoration: BoxDecoration(
                        color: destination.badgeCount > 0
                            ? scheme.error
                            : DesignTokens.success,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        destination.badgeCount > 0
                            ? '${destination.badgeCount}'
                            : '0',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Floating frosted bottom branch/scope pill strip matching Image 1's bottom dock on desktop/web.
class SpatialBottomScopeBar extends ConsumerWidget {
  final VoidCallback? onQuickAdd;

  const SpatialBottomScopeBar({super.key, this.onQuickAdd});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authSessionProvider);
    final prefs = ref.watch(appPreferencesProvider);
    final colorScheme = Theme.of(context).colorScheme;
    final ctx = session.tenantContext;
    if (ctx == null || ctx.branches.isEmpty || !ctx.isSeniorPastor) {
      return const SizedBox.shrink();
    }

    final isDark = prefs.darkMode;
    final reduceEffects = prefs.reduceVisualEffects || prefs.highContrast;
    final selectedBranch = session.selectedBranchId;

    final bar = Container(
      constraints: const BoxConstraints(maxWidth: 680),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: isDark
            ? (reduceEffects ? DesignTokens.surface : const Color(0xCC121B2D))
            : Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isDark
              ? (prefs.highContrast
                    ? DesignTokens.inkSecondary
                    : DesignTokens.spatialGlassBorder)
              : const Color(0xFFCBD5E1),
        ),
        boxShadow: reduceEffects
            ? null
            : [
                BoxShadow(
                  color: isDark
                      ? const Color(0x66040812)
                      : const Color(0x160F172A),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ScopePill(
              label: 'All Branches',
              selected: selectedBranch == null,
              onTap: () => ref
                  .read(authSessionProvider.notifier)
                  .selectScope(branchId: null),
            ),
            for (final branch in ctx.branches) ...[
              const SizedBox(width: 4),
              _ScopePill(
                label: branch.name,
                selected: selectedBranch == branch.id,
                onTap: () => ref
                    .read(authSessionProvider.notifier)
                    .selectScope(branchId: branch.id),
              ),
            ],
            if (onQuickAdd != null) ...[
              const SizedBox(width: 10),
              InkWell(
                onTap: onQuickAdd,
                borderRadius: BorderRadius.circular(999),
                child: Tooltip(
                  message: 'New Activity / Quick Action',
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: colorScheme.primary,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: colorScheme.primary.withValues(alpha: 0.35),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    child: const Icon(Icons.add, color: Colors.white, size: 19),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );

    if (reduceEffects) return bar;

    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: bar,
      ),
    );
  }
}

class _ScopePill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ScopePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? colorScheme.primary.withValues(alpha: 0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? colorScheme.primary : Colors.transparent,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected
                ? colorScheme.primary
                : colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

/// Cobalt backdrop shared by sign-in and onboarding screens.
class GlassmorphismBackdrop extends StatelessWidget {
  final Widget child;

  const GlassmorphismBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            DesignTokens.canvas,
            DesignTokens.surface,
            DesignTokens.canvas,
          ],
        ),
      ),
      child: child,
    );
  }
}

/// Cobalt surface card used on top of [GlassmorphismBackdrop].
class GlassmorphismCard extends ConsumerWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;

  const GlassmorphismCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(26),
    this.borderRadius = 26,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(appPreferencesProvider);
    final reduceEffects = prefs.reduceVisualEffects || prefs.highContrast;

    final container = Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        color: reduceEffects
            ? DesignTokens.surface
            : DesignTokens.spatialGlassFillStrong,
        border: Border.all(color: DesignTokens.border, width: 1),
        boxShadow: reduceEffects ? null : DesignTokens.softShadow,
      ),
      padding: padding,
      child: Material(
        type: MaterialType.transparency,
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: Colors.white),
          child: child,
        ),
      ),
    );

    return container;
  }
}

/// Frosted white-tinted InputDecoration for form controls inside [GlassmorphismCard].
InputDecoration glassInputDecoration({
  required String label,
  String? hint,
  IconData? prefixIcon,
}) {
  return InputDecoration(
    labelText: label,
    hintText: hint,
    prefixIcon: prefixIcon != null
        ? Icon(prefixIcon, color: Colors.white70)
        : null,
    filled: true,
    fillColor: const Color(0x26FFFFFF),
    labelStyle: const TextStyle(
      color: Colors.white70,
      fontWeight: FontWeight.w500,
    ),
    hintStyle: const TextStyle(color: Colors.white54),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(DesignTokens.radiusInput),
      borderSide: const BorderSide(color: Color(0x66FFFFFF)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(DesignTokens.radiusInput),
      borderSide: const BorderSide(color: Colors.white, width: 1.6),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(DesignTokens.radiusInput),
      borderSide: const BorderSide(color: Color(0xFFFF8CA0), width: 1.4),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(DesignTokens.radiusInput),
      borderSide: const BorderSide(color: Color(0xFFFF8CA0), width: 1.6),
    ),
  );
}

/// Staggered fade + gentle rise entrance animation for Spatial cards and list items.
class SpatialAnimatedEntrance extends ConsumerStatefulWidget {
  final Widget child;
  final int index;

  const SpatialAnimatedEntrance({
    super.key,
    required this.child,
    this.index = 0,
  });

  @override
  ConsumerState<SpatialAnimatedEntrance> createState() =>
      _SpatialAnimatedEntranceState();
}

class _SpatialAnimatedEntranceState
    extends ConsumerState<SpatialAnimatedEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    final curved = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic);
    _fade = curved;
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.035),
      end: Offset.zero,
    ).animate(curved);

    final delayMs = (widget.index.clamp(0, 6)) * 45;
    if (delayMs == 0) {
      _ctrl.forward();
    } else {
      Future.delayed(Duration(milliseconds: delayMs), () {
        if (mounted) _ctrl.forward();
      });
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(appPreferencesProvider);
    if (prefs.reduceMotion || MediaQuery.disableAnimationsOf(context)) {
      return widget.child;
    }
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}

/// Animated shimmer placeholder box for Spatial skeleton loaders.
class SpatialShimmerBox extends StatefulWidget {
  final double? width;
  final double height;
  final double borderRadius;

  const SpatialShimmerBox({
    super.key,
    this.width,
    required this.height,
    this.borderRadius = 16,
  });

  @override
  State<SpatialShimmerBox> createState() => _SpatialShimmerBoxState();
}

class _SpatialShimmerBoxState extends State<SpatialShimmerBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    if (disableAnim) {
      return Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: const Color(0x661E2B42),
          borderRadius: BorderRadius.circular(widget.borderRadius),
        ),
      );
    }

    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final v = _ctrl.value * 2 - 1; // -1 to 1
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            border: Border.all(color: DesignTokens.spatialGlassBorder),
            gradient: LinearGradient(
              begin: Alignment(-1.2 + v, -0.3),
              end: Alignment(0.2 + v, 0.3),
              colors: const [
                Color(0x88151F31),
                Color(0xB8253754),
                Color(0x88151F31),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Spatial bento skeleton matching the desktop & mobile dashboard layout.
class SpatialDashboardSkeleton extends StatelessWidget {
  const SpatialDashboardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.sizeOf(context).width >= 960;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1280),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 112),
          child: isDesktop
              ? const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 2,
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: SpatialShimmerBox(
                                  height: 230,
                                  borderRadius: 24,
                                ),
                              ),
                              SizedBox(width: 14),
                              Expanded(
                                child: SpatialShimmerBox(
                                  height: 230,
                                  borderRadius: 24,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: SpatialShimmerBox(
                                  height: 104,
                                  borderRadius: 20,
                                ),
                              ),
                              SizedBox(width: 14),
                              Expanded(
                                child: SpatialShimmerBox(
                                  height: 104,
                                  borderRadius: 20,
                                ),
                              ),
                              SizedBox(width: 14),
                              Expanded(
                                child: SpatialShimmerBox(
                                  height: 104,
                                  borderRadius: 20,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: SpatialShimmerBox(
                                  height: 112,
                                  borderRadius: 20,
                                ),
                              ),
                              SizedBox(width: 14),
                              Expanded(
                                child: SpatialShimmerBox(
                                  height: 112,
                                  borderRadius: 20,
                                ),
                              ),
                              SizedBox(width: 14),
                              Expanded(
                                child: SpatialShimmerBox(
                                  height: 112,
                                  borderRadius: 20,
                                ),
                              ),
                              SizedBox(width: 14),
                              Expanded(
                                child: SpatialShimmerBox(
                                  height: 112,
                                  borderRadius: 20,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: 14),
                    Expanded(
                      flex: 1,
                      child: Column(
                        children: [
                          SpatialShimmerBox(height: 348, borderRadius: 24),
                          SizedBox(height: 14),
                          SpatialShimmerBox(height: 112, borderRadius: 24),
                        ],
                      ),
                    ),
                  ],
                )
              : const Column(
                  children: [
                    SpatialShimmerBox(height: 260, borderRadius: 24),
                    SizedBox(height: 14),
                    SpatialShimmerBox(height: 160, borderRadius: 24),
                    SizedBox(height: 14),
                    SpatialShimmerBox(height: 140, borderRadius: 24),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Spatial skeleton loader for list/hub screens.
class SpatialListSkeleton extends StatelessWidget {
  final int count;

  const SpatialListSkeleton({super.key, this.count = 5});

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 112),
      itemCount: count,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, i) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1680),
          child: SpatialShimmerBox(height: i == 0 ? 110 : 76, borderRadius: 20),
        ),
      ),
    );
  }
}

/// Centered desktop Spatial bento container with overlapping bottom branch bar,
/// matching the Today dashboard frame across all primary web shell pages.
class SpatialDesktopPageFrame extends StatelessWidget {
  final Widget child;
  final Future<void> Function()? onRefresh;
  final VoidCallback? onQuickAdd;
  final bool showBottomBar;

  const SpatialDesktopPageFrame({
    super.key,
    required this.child,
    this.onRefresh,
    this.onQuickAdd,
    this.showBottomBar = true,
  });

  @override
  Widget build(BuildContext context) {
    final content = LayoutBuilder(
      builder: (context, viewport) {
        final scroll = SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(10, 18, 20, 44),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (viewport.maxHeight - 62).clamp(0.0, double.infinity),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1680),
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.bottomCenter,
                  children: [
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        12,
                        12,
                        12,
                        showBottomBar ? 48 : 16,
                      ),
                      child: child,
                    ),
                    if (showBottomBar)
                      Positioned(
                        bottom: -22,
                        child: SpatialBottomScopeBar(onQuickAdd: onQuickAdd),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );

        if (onRefresh == null) return scroll;
        return RefreshIndicator(onRefresh: onRefresh!, child: scroll);
      },
    );
    return content;
  }
}

/// Converts internal snake_case codes (e.g. 'first_timer') into readable Title Case labels.
String humanizeLabel(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return trimmed;
  return trimmed
      .split(RegExp(r'[_\s]+'))
      .where((w) => w.isNotEmpty)
      .map(
        (w) =>
            '${w[0].toUpperCase()}${w.length > 1 ? w.substring(1).toLowerCase() : ''}',
      )
      .join(' ');
}

/// Consistent secondary-page container using the Spatial backdrop and aligned maxWidth.
class SpatialSecondaryShell extends StatelessWidget {
  final String title;
  final List<Widget>? actions;
  final Widget child;
  final Widget? floatingActionButton;
  final double maxWidth;

  const SpatialSecondaryShell({
    super.key,
    required this.title,
    required this.child,
    this.actions,
    this.floatingActionButton,
    this.maxWidth = 1120,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title), actions: actions),
      floatingActionButton: floatingActionButton,
      body: SpatialBackdropShell(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Adaptive task panel: bottom sheet on phones (< 720px), right-hand side drawer on desktop/tablet.
Future<T?> showSpatialTaskPanel<T>(
  BuildContext context, {
  required String title,
  required Widget Function(BuildContext panelContext) builder,
  double drawerWidth = 480,
}) {
  final width = MediaQuery.sizeOf(context).width;
  if (width < 720) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: DesignTokens.surfaceFor(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetCtx).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 10),
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: DesignTokens.spatialGlassBorder,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(sheetCtx).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(sheetCtx).pop(),
                    icon: const Icon(LucideIcons.x, size: 18),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: builder(sheetCtx),
              ),
            ),
          ],
        ),
      ),
    );
  }

  final container = ProviderScope.containerOf(context, listen: false);
  final reduced = MotionTokens.isReducedMotion(
    context,
    appPref: container.read(appPreferencesProvider).reduceMotion,
  );

  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: title,
    barrierColor: Colors.black54,
    transitionDuration: reduced ? Duration.zero : MotionTokens.drawerEnter,
    transitionBuilder: (ctx, anim, _, child) {
      if (reduced) return child;
      final curved = CurvedAnimation(
        parent: anim,
        curve: anim.status == AnimationStatus.reverse
            ? MotionTokens.exitCurve
            : MotionTokens.enterCurve,
      );
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(1.0, 0.0),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      );
    },
    pageBuilder: (dialogCtx, _, _) {
      return Align(
        alignment: Alignment.centerRight,
        child: Material(
          color: DesignTokens.surfaceFor(dialogCtx),
          elevation: 16,
          shape: RoundedRectangleBorder(
            borderRadius: const BorderRadius.horizontal(
              left: Radius.circular(26),
            ),
            side: BorderSide(color: DesignTokens.borderFor(dialogCtx)),
          ),
          child: SizedBox(
            width: drawerWidth,
            height: double.infinity,
            child: SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 18, 12, 14),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: Theme.of(dialogCtx).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close',
                          onPressed: () => Navigator.of(dialogCtx).pop(),
                          icon: const Icon(LucideIcons.x, size: 20),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        22,
                        20,
                        22,
                        24 + MediaQuery.viewInsetsOf(dialogCtx).bottom,
                      ),
                      child: builder(dialogCtx),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
