import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/theme/design_tokens.dart';

/// Displays layout-matched skeletons only after [skeletonDelay] (150ms) so fast
/// loads never flash placeholders, and shows a non-blocking recovery bar after
/// [slowLoadThreshold] (5s).
class DelayedSkeletonWrapper extends StatefulWidget {
  final bool isLoading;
  final Widget skeleton;
  final Widget child;
  final VoidCallback? onRetry;
  final Duration skeletonDelay;
  final Duration slowLoadThreshold;

  const DelayedSkeletonWrapper({
    super.key,
    required this.isLoading,
    required this.skeleton,
    required this.child,
    this.onRetry,
    this.skeletonDelay = DesignTokens.skeletonDelay,
    this.slowLoadThreshold = DesignTokens.slowLoadThreshold,
  });

  @override
  State<DelayedSkeletonWrapper> createState() => _DelayedSkeletonWrapperState();
}

class _DelayedSkeletonWrapperState extends State<DelayedSkeletonWrapper> {
  Timer? _skeletonTimer;
  Timer? _slowTimer;
  bool _showSkeleton = false;
  bool _isSlow = false;

  @override
  void initState() {
    super.initState();
    _syncTimers();
  }

  @override
  void didUpdateWidget(covariant DelayedSkeletonWrapper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isLoading != oldWidget.isLoading) {
      _syncTimers();
    }
  }

  void _syncTimers() {
    _skeletonTimer?.cancel();
    _slowTimer?.cancel();
    if (!widget.isLoading) {
      _showSkeleton = false;
      _isSlow = false;
      return;
    }
    _showSkeleton = false;
    _isSlow = false;
    _skeletonTimer = Timer(widget.skeletonDelay, () {
      if (mounted && widget.isLoading) {
        setState(() => _showSkeleton = true);
      }
    });
    _slowTimer = Timer(widget.slowLoadThreshold, () {
      if (mounted && widget.isLoading) {
        setState(() => _isSlow = true);
      }
    });
  }

  @override
  void dispose() {
    _skeletonTimer?.cancel();
    _slowTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isLoading) {
      return widget.child;
    }
    if (!_showSkeleton) {
      return const SizedBox(key: Key('loading-pre-skeleton'), height: 48);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_isSlow)
          Container(
            key: const Key('slow-load-recovery-banner'),
            margin: const EdgeInsets.only(bottom: DesignTokens.space12),
            padding: const EdgeInsets.all(DesignTokens.space12),
            decoration: BoxDecoration(
              color: DesignTokens.warningSoft,
              borderRadius: BorderRadius.circular(DesignTokens.radiusCard),
              border: Border.all(color: DesignTokens.warning.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                const Icon(Icons.schedule, color: DesignTokens.warning, size: 20),
                const SizedBox(width: DesignTokens.space8),
                const Expanded(
                  child: Text(
                    'Still connecting to server. Slow network detected — you can retry or wait.',
                    style: TextStyle(color: DesignTokens.inkPrimary, fontSize: 13),
                  ),
                ),
                if (widget.onRetry != null)
                  TextButton(
                    onPressed: widget.onRetry,
                    child: const Text('Retry'),
                  ),
              ],
            ),
          ),
        widget.skeleton,
      ],
    );
  }
}

class SkeletonCardList extends StatelessWidget {
  final int count;
  const SkeletonCardList({super.key, this.count = 4});

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const Key('skeleton-card-list'),
      children: List.generate(
        count,
        (i) => Container(
          margin: const EdgeInsets.only(bottom: DesignTokens.space12),
          padding: const EdgeInsets.all(DesignTokens.space16),
          decoration: BoxDecoration(
            color: DesignTokens.surface,
            borderRadius: BorderRadius.circular(DesignTokens.radiusCard),
            border: Border.all(color: DesignTokens.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(height: 14, width: 160, color: DesignTokens.surfaceAlt),
              const SizedBox(height: DesignTokens.space8),
              Container(height: 12, width: double.infinity, color: DesignTokens.surfaceAlt),
              const SizedBox(height: DesignTokens.space8),
              Container(height: 12, width: 110, color: DesignTokens.surfaceAlt),
            ],
          ),
        ),
      ),
    );
  }
}
