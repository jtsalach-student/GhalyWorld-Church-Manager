import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/design_tokens.dart';

/// Optional quiet audio feedback — off by default, never plays on keystrokes or background events.
abstract final class AppFeedbackSound {
  static void playConfirmedIfEnabled(WidgetRef ref) {
    if (!ref.read(appPreferencesProvider).soundEnabled) return;
    SystemSound.play(SystemSoundType.click);
  }
}

/// Restrained, interruptible button press squash (scale 0.97 over ~100 ms).
class MotionPressScale extends ConsumerStatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final BorderRadius? borderRadius;

  const MotionPressScale({
    super.key,
    required this.child,
    this.onTap,
    this.borderRadius,
  });

  @override
  ConsumerState<MotionPressScale> createState() => _MotionPressScaleState();
}

class _MotionPressScaleState extends ConsumerState<MotionPressScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduced = MotionTokens.isReducedMotion(
      context,
      appPref: ref.watch(appPreferencesProvider).reduceMotion,
    );

    return Listener(
      onPointerDown: reduced ? null : (_) => setState(() => _pressed = true),
      onPointerUp: reduced ? null : (_) => setState(() => _pressed = false),
      onPointerCancel: reduced ? null : (_) => setState(() => _pressed = false),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: (_pressed && !reduced) ? MotionTokens.buttonPressScale : 1.0,
          duration: reduced ? Duration.zero : MotionTokens.buttonPress,
          curve: MotionTokens.enterCurve,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Capped first-mount list entrance (~30 ms step, capped at 6 visible rows, never replays on filter rebuilds).
class MotionStaggerRow extends ConsumerStatefulWidget {
  final int index;
  final Widget child;

  const MotionStaggerRow({
    super.key,
    required this.index,
    required this.child,
  });

  @override
  ConsumerState<MotionStaggerRow> createState() => _MotionStaggerRowState();
}

class _MotionStaggerRowState extends ConsumerState<MotionStaggerRow> {
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    final capped = widget.index.clamp(0, MotionTokens.listStaggerMaxItems);
    final delay = MotionTokens.listStaggerStep * capped;
    if (delay == Duration.zero) {
      _visible = true;
    } else {
      Future.delayed(delay, () {
        if (mounted) setState(() => _visible = true);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MotionTokens.isReducedMotion(
      context,
      appPref: ref.watch(appPreferencesProvider).reduceMotion,
    );
    if (reduced) return widget.child;

    return AnimatedOpacity(
      opacity: _visible ? 1.0 : 0.0,
      duration: MotionTokens.popoverEnter,
      curve: MotionTokens.enterCurve,
      child: AnimatedSlide(
        offset: _visible ? Offset.zero : const Offset(0, 0.04),
        duration: MotionTokens.popoverEnter,
        curve: MotionTokens.enterCurve,
        child: widget.child,
      ),
    );
  }
}

/// Anchored popover emerging from its trigger's transform origin (scale 0.95 -> 1.0).
Future<T?> showAnchoredSpatialPopover<T>(
  BuildContext triggerContext, {
  required Widget Function(BuildContext popoverContext) builder,
  double maxWidth = 340,
}) {
  final renderObj = triggerContext.findRenderObject();
  final overlay = Overlay.of(triggerContext).context.findRenderObject();
  Rect anchorRect = const Rect.fromLTWH(24, 80, 48, 48);
  Size screenSize = MediaQuery.sizeOf(triggerContext);

  if (renderObj is RenderBox && overlay is RenderBox) {
    final topLeft = renderObj.localToGlobal(Offset.zero, ancestor: overlay);
    anchorRect = topLeft & renderObj.size;
    screenSize = overlay.size;
  }

  final openRight = anchorRect.left + maxWidth <= screenSize.width - 16;
  final left = openRight
      ? anchorRect.left.clamp(12.0, (screenSize.width - maxWidth - 12).clamp(12.0, screenSize.width))
      : (anchorRect.right - maxWidth).clamp(12.0, screenSize.width - 12);
  final openBelow = anchorRect.bottom + 260 <= screenSize.height - 16;
  final top = openBelow ? anchorRect.bottom + 6 : (anchorRect.top - 220).clamp(16.0, screenSize.height - 16);
  final origin = Alignment(openRight ? -0.85 : 0.85, openBelow ? -0.9 : 0.9);

  final container = ProviderScope.containerOf(triggerContext, listen: false);
  final reduced = MotionTokens.isReducedMotion(
    triggerContext,
    appPref: container.read(appPreferencesProvider).reduceMotion,
  );

  return showGeneralDialog<T>(
    context: triggerContext,
    barrierDismissible: true,
    barrierLabel: 'Popover',
    barrierColor: Colors.black26,
    transitionDuration: reduced ? Duration.zero : MotionTokens.popoverEnter,
    pageBuilder: (dialogCtx, _, _) => Stack(
      children: [
        Positioned(
          left: left,
          top: top,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Material(
              color: DesignTokens.surface,
              elevation: 12,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: DesignTokens.spatialGlassBorder),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: builder(dialogCtx),
              ),
            ),
          ),
        ),
      ],
    ),
    transitionBuilder: (ctx, anim, secAnim, child) {
      if (reduced) return child;
      final isReversing = anim.status == AnimationStatus.reverse;
      final curved = CurvedAnimation(
        parent: anim,
        curve: isReversing ? MotionTokens.exitCurve : MotionTokens.enterCurve,
      );
      final scale = Tween<double>(
        begin: MotionTokens.popoverStartScale,
        end: 1.0,
      ).animate(curved);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: scale,
          alignment: origin,
          child: child,
        ),
      );
    },
  );
}

/// Primary sending CTA with stable width, hover/focus encouraging label, and looping curved-arc send plane.
class SendActionButton extends ConsumerStatefulWidget {
  final String label;
  final String hoverLabel;
  final bool busy;
  final VoidCallback? onPressed;

  const SendActionButton({
    super.key,
    required this.label,
    this.hoverLabel = 'Send Now',
    this.busy = false,
    required this.onPressed,
  });

  @override
  ConsumerState<SendActionButton> createState() => _SendActionButtonState();
}

class _SendActionButtonState extends ConsumerState<SendActionButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _arcCtrl;
  bool _hovered = false;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _arcCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  void _syncLoop(bool reduced) {
    final shouldLoop = (_hovered || _focused) && !widget.busy && widget.onPressed != null && !reduced;
    if (shouldLoop && !_arcCtrl.isAnimating) {
      _arcCtrl.repeat();
    } else if (!shouldLoop && _arcCtrl.isAnimating) {
      _arcCtrl.stop();
      _arcCtrl.value = 0.0;
    }
  }

  @override
  void didUpdateWidget(covariant SendActionButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    final reduced = MotionTokens.isReducedMotion(
      context,
      appPref: ref.read(appPreferencesProvider).reduceMotion,
    );
    _syncLoop(reduced);
  }

  @override
  void dispose() {
    _arcCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MotionTokens.isReducedMotion(
      context,
      appPref: ref.watch(appPreferencesProvider).reduceMotion,
    );
    _syncLoop(reduced);

    final activeHover = (_hovered || _focused) && !widget.busy && widget.onPressed != null;
    final visibleText = widget.busy
        ? 'Sending...'
        : (activeHover ? widget.hoverLabel : widget.label);

    return FocusableActionDetector(
      onShowFocusHighlight: (f) => setState(() => _focused = f),
      onShowHoverHighlight: (h) => setState(() => _hovered = h),
      child: MotionPressScale(
        onTap: widget.busy ? null : widget.onPressed,
        child: FilledButton(
          onPressed: widget.busy ? null : widget.onPressed,
          style: FilledButton.styleFrom(
            backgroundColor: DesignTokens.primary,
            foregroundColor: Colors.white,
            minimumSize: const Size(120, 48),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedBuilder(
                animation: _arcCtrl,
                builder: (context, child) {
                  final t = _arcCtrl.value;
                  final dx = reduced ? 0.0 : math.sin(t * math.pi) * 5.0;
                  final dy = reduced ? 0.0 : -math.sin(t * 2 * math.pi) * 2.5;
                  final angle = reduced ? 0.0 : -math.sin(t * math.pi) * 0.16;
                  return Transform.translate(
                    offset: Offset(dx, dy),
                    child: Transform.rotate(
                      angle: angle,
                      child: child,
                    ),
                  );
                },
                child: const Icon(LucideIcons.send, size: 16),
              ),
              const SizedBox(width: 8),
              // Stack reserves the wider of label / hoverLabel so width never shifts on hover
              Stack(
                alignment: Alignment.center,
                children: [
                  Opacity(opacity: 0, child: Text(widget.label)),
                  Opacity(opacity: 0, child: Text(widget.hoverLabel)),
                  Text(visibleText),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Horizontal damped-sine shake via Transform.translate (no top/left layout repaint) for wrong passwords.
class MotionShake extends StatefulWidget {
  final int trigger;
  final Widget child;

  const MotionShake({
    super.key,
    required this.trigger,
    required this.child,
  });

  @override
  State<MotionShake> createState() => _MotionShakeState();
}

class _MotionShakeState extends State<MotionShake>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
  }

  @override
  void didUpdateWidget(covariant MotionShake oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.trigger != oldWidget.trigger && widget.trigger > 0) {
      if (!MediaQuery.disableAnimationsOf(context)) {
        _ctrl.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) {
        final t = _ctrl.value;
        final dx = t == 0 || t == 1
            ? 0.0
            : math.sin(t * math.pi * 6) * (1.0 - t) * 10.0;
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: widget.child,
    );
  }
}

/// Slides between stepper steps in the appropriate direction instead of fading.
class DirectionalStepSwitcher extends StatefulWidget {
  final int stepIndex;
  final Widget child;
  final Duration duration;

  const DirectionalStepSwitcher({
    super.key,
    required this.stepIndex,
    required this.child,
    this.duration = const Duration(milliseconds: 240),
  });

  @override
  State<DirectionalStepSwitcher> createState() => _DirectionalStepSwitcherState();
}

class _DirectionalStepSwitcherState extends State<DirectionalStepSwitcher> {
  int _prevStep = 0;
  bool _forward = true;

  @override
  void initState() {
    super.initState();
    _prevStep = widget.stepIndex;
  }

  @override
  void didUpdateWidget(covariant DirectionalStepSwitcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.stepIndex != _prevStep) {
      _forward = widget.stepIndex >= _prevStep;
      _prevStep = widget.stepIndex;
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return AnimatedSwitcher(
      duration: reduced ? Duration.zero : widget.duration,
      switchInCurve: MotionTokens.springCurve,
      switchOutCurve: MotionTokens.exitCurve,
      transitionBuilder: (child, anim) {
        final isIncoming = child.key == ValueKey(widget.stepIndex);
        final beginOffset = isIncoming
            ? Offset(_forward ? 0.18 : -0.18, 0)
            : Offset(_forward ? -0.18 : 0.18, 0);
        return ClipRect(
          child: SlideTransition(
            position: Tween<Offset>(begin: beginOffset, end: Offset.zero).animate(anim),
            child: child,
          ),
        );
      },
      child: KeyedSubtree(
        key: ValueKey(widget.stepIndex),
        child: widget.child,
      ),
    );
  }
}

/// Smoothly interpolates auto-height accordions instead of snapping.
class SmoothAccordion extends StatelessWidget {
  final bool expanded;
  final Widget child;
  final Duration duration;

  const SmoothAccordion({
    super.key,
    required this.expanded,
    required this.child,
    this.duration = const Duration(milliseconds: 220),
  });

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return ClipRect(
      child: AnimatedSize(
        duration: reduced ? Duration.zero : duration,
        curve: MotionTokens.enterCurve,
        alignment: Alignment.topCenter,
        child: expanded ? child : const SizedBox.shrink(),
      ),
    );
  }
}

/// Tooltip that delays only the first hover/focus, then makes subsequent tooltips snappy.
class SnappyTooltip extends StatefulWidget {
  final String message;
  final Widget child;

  const SnappyTooltip({
    super.key,
    required this.message,
    required this.child,
  });

  @override
  State<SnappyTooltip> createState() => _SnappyTooltipState();
}

class _SnappyTooltipState extends State<SnappyTooltip> {
  static DateTime? _lastTooltipShownAt;

  bool get _isWarmedUp {
    final last = _lastTooltipShownAt;
    return last != null && DateTime.now().difference(last).inSeconds < 4;
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.message,
      waitDuration: _isWarmedUp
          ? const Duration(milliseconds: 45)
          : const Duration(milliseconds: 420),
      onTriggered: () => _lastTooltipShownAt = DateTime.now(),
      child: widget.child,
    );
  }
}

/// Reserves bold text width in a Stack so toggling active/bold weight never shifts row layout.
class StableBoldText extends StatelessWidget {
  final String text;
  final TextStyle style;
  final FontWeight boldWeight;
  final int maxLines;

  const StableBoldText(
    this.text, {
    super.key,
    required this.style,
    this.boldWeight = FontWeight.w700,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    final textScaler = MediaQuery.textScalerOf(context);
    final tp = TextPainter(
      text: TextSpan(text: text, style: style.copyWith(fontWeight: boldWeight)),
      maxLines: maxLines,
      textDirection: Directionality.of(context),
      textScaler: textScaler,
    )..layout();

    return ConstrainedBox(
      constraints: BoxConstraints(minWidth: tp.width),
      child: Text(
        text,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        textHeightBehavior: TypographyTokens.trimmedHeightBehavior,
        style: style,
      ),
    );
  }
}

/// Renders an offset underline so descenders like g, y, p, q are never chopped.
class OffsetUnderlineText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final Color? underlineColor;
  final double offset;

  const OffsetUnderlineText(
    this.text, {
    super.key,
    this.style,
    this.underlineColor,
    this.offset = 2.0,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveStyle = style ?? DefaultTextStyle.of(context).style;
    final lineColor = underlineColor ?? effectiveStyle.color ?? Colors.white;
    return Container(
      padding: EdgeInsets.only(bottom: offset),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: lineColor, width: 1.2)),
      ),
      child: Text(
        text,
        textHeightBehavior: TypographyTokens.trimmedHeightBehavior,
        style: effectiveStyle,
      ),
    );
  }
}

/// Truncates filenames in the middle so extensions (e.g. .csv, .pdf) stay visible.
class MiddleEllipsisText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final int head;
  final int tail;

  const MiddleEllipsisText(
    this.text, {
    super.key,
    this.style,
    this.head = 12,
    this.tail = 8,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: text,
      child: Text(
        TypographyTokens.truncateMiddle(text, head: head, tail: tail),
        maxLines: 1,
        overflow: TextOverflow.clip,
        style: style,
      ),
    );
  }
}

/// Caps card titles with line-clamp so long titles never make cards uneven.
class ClampedCardTitle extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final int maxLines;

  const ClampedCardTitle(
    this.text, {
    super.key,
    this.style,
    this.maxLines = 2,
  });

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      textHeightBehavior: TypographyTokens.trimmedHeightBehavior,
      style: style,
    );
  }
}

/// Smoothly animates a numeric/currency metric from 0 (or previous value) to [value].
class MotionAnimatedCounter extends ConsumerWidget {
  final double value;
  final String Function(double v) formatter;
  final TextStyle? style;
  final Duration duration;

  const MotionAnimatedCounter({
    super.key,
    required this.value,
    required this.formatter,
    this.style,
    this.duration = const Duration(milliseconds: 520),
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reduced = MotionTokens.isReducedMotion(
      context,
      appPref: ref.watch(appPreferencesProvider).reduceMotion,
    );
    if (reduced) {
      return Text(formatter(value), style: style);
    }
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: value),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (_, animatedVal, _) => Text(formatter(animatedVal), style: style),
    );
  }
}

/// Smooth animated horizontal progress bar for performance pillars & expense category shares.
class MotionAnimatedBar extends ConsumerWidget {
  final double progress;
  final Color color;
  final Color? trackColor;
  final double height;
  final Duration duration;

  const MotionAnimatedBar({
    super.key,
    required this.progress,
    required this.color,
    this.trackColor,
    this.height = 8,
    this.duration = const Duration(milliseconds: 580),
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clamped = progress.clamp(0.0, 1.0);
    final reduced = MotionTokens.isReducedMotion(
      context,
      appPref: ref.watch(appPreferencesProvider).reduceMotion,
    );
    final bg = trackColor ??
        (Theme.of(context).brightness == Brightness.dark
            ? Colors.white.withValues(alpha: 0.08)
            : const Color(0xFFE2E8F0));

    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: Container(
        height: height,
        color: bg,
        alignment: Alignment.centerLeft,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: reduced ? clamped : 0.0, end: clamped),
          duration: reduced ? Duration.zero : duration,
          curve: Curves.easeOutCubic,
          builder: (_, factor, _) => FractionallySizedBox(
            widthFactor: factor,
            child: Container(
              height: height,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(height),
                gradient: LinearGradient(
                  colors: [color.withValues(alpha: 0.78), color],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Staggered fade + subtle upward slide entrance for hero sections and dashboard blocks.
class MotionFadeSlideIn extends ConsumerStatefulWidget {
  final Widget child;
  final Duration delay;
  final Duration duration;
  final Offset beginOffset;

  const MotionFadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 360),
    this.beginOffset = const Offset(0, 0.04),
  });

  @override
  ConsumerState<MotionFadeSlideIn> createState() => _MotionFadeSlideInState();
}

class _MotionFadeSlideInState extends ConsumerState<MotionFadeSlideIn> {
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    if (widget.delay == Duration.zero) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _shown = true);
      });
    } else {
      Future.delayed(widget.delay, () {
        if (mounted) setState(() => _shown = true);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MotionTokens.isReducedMotion(
      context,
      appPref: ref.watch(appPreferencesProvider).reduceMotion,
    );
    if (reduced) return widget.child;

    return AnimatedOpacity(
      opacity: _shown ? 1.0 : 0.0,
      duration: widget.duration,
      curve: Curves.easeOutCubic,
      child: AnimatedSlide(
        offset: _shown ? Offset.zero : widget.beginOffset,
        duration: widget.duration,
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}
