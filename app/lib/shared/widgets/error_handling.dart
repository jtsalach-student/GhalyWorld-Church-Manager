import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/services/api_client.dart';
import '../../core/theme/design_tokens.dart';

enum AppErrorType {
  validation,
  network,
  permission,
  server,
}

enum AppErrorSeverity {
  inline,
  toast,
  modal,
}

class AppErrorDescriptor {
  final AppErrorType type;
  final AppErrorSeverity severity;
  final String title;
  final String message;
  final String badgeLabel;

  const AppErrorDescriptor({
    required this.type,
    required this.severity,
    required this.title,
    required this.message,
    required this.badgeLabel,
  });

  factory AppErrorDescriptor.fromError(
    Object error, {
    AppErrorType? forceType,
    AppErrorSeverity? forceSeverity,
  }) {
    if (error is ApiException) {
      if (error.isNetworkError || forceType == AppErrorType.network) {
        return AppErrorDescriptor(
          type: AppErrorType.network,
          severity: forceSeverity ?? AppErrorSeverity.inline,
          title: 'Lost connection',
          message: 'Lost connection — reconnecting in 5 seconds...',
          badgeLabel: 'Connection Lost',
        );
      }
      if (error.statusCode == 400 ||
          error.statusCode == 404 ||
          error.statusCode == 409 ||
          error.statusCode == 422 ||
          forceType == AppErrorType.validation) {
        return AppErrorDescriptor(
          type: AppErrorType.validation,
          severity: forceSeverity ?? AppErrorSeverity.inline,
          title: 'Check your details',
          message: _cleanHumanMessage(
            error.message,
            fallback: 'Some entered details need a quick fix before saving.',
          ),
          badgeLabel: 'Validation',
        );
      }
      if (error.statusCode == 401 ||
          error.statusCode == 403 ||
          forceType == AppErrorType.permission) {
        return AppErrorDescriptor(
          type: AppErrorType.permission,
          severity: forceSeverity ?? AppErrorSeverity.inline,
          title: 'Access restricted',
          message: error.statusCode == 401 && error.code != 'INVALID_CREDENTIALS'
              ? 'Your sign-in session expired. Please refresh or sign in again.'
              : _cleanHumanMessage(
                  error.message,
                  fallback: error.statusCode == 401
                      ? 'Incorrect email or password. Please check your credentials and try again.'
                      : 'You do not have permission for this action.',
                ),
          badgeLabel: 'Permission',
        );
      }
      final msgLower = error.message.toLowerCase();
      if (msgLower.contains('declined') ||
          msgLower.contains('payment') ||
          msgLower.contains('insufficient funds')) {
        return AppErrorDescriptor(
          type: forceType ?? AppErrorType.validation,
          severity: forceSeverity ?? AppErrorSeverity.inline,
          title: "Your payment didn't go through",
          message:
              "Your payment didn't go through. Your card or mobile money authorization was declined. Please check your payment details or try a different payment method.",
          badgeLabel: 'Payment Declined',
        );
      }
      return AppErrorDescriptor(
        type: AppErrorType.server,
        severity: forceSeverity ?? AppErrorSeverity.inline,
        title: "Your request didn't go through",
        message: _cleanHumanMessage(
          error.message,
          fallback:
              "Your changes weren't saved yet because our server is temporarily busy. Your details are still safe — tap Retry or try again in a moment.",
        ),
        badgeLabel: 'Server Issue',
      );
    }

    final raw = error.toString();
    final lower = raw.toLowerCase();

    if (forceType == AppErrorType.validation ||
        lower.contains('please enter') ||
        lower.contains('please fix') ||
        lower.contains('select a') ||
        lower.contains('at least') ||
        lower.contains('invalid') ||
        lower.contains('must be') ||
        lower.contains('must use') ||
        lower.contains('do not match') ||
        lower.contains('required') ||
        lower.contains('already exists')) {
      return AppErrorDescriptor(
        type: AppErrorType.validation,
        severity: forceSeverity ?? AppErrorSeverity.inline,
        title: 'Check your details',
        message: _cleanHumanMessage(
          raw,
          fallback: 'Please review the highlighted fields and try again.',
        ),
        badgeLabel: 'Validation',
      );
    }

    if (forceType == AppErrorType.permission ||
        lower.contains('permission') ||
        lower.contains('unauthorized') ||
        lower.contains('forbidden') ||
        lower.contains('wrong-password') ||
        lower.contains('invalid-credential') ||
        lower.contains('401') ||
        lower.contains('403')) {
      return AppErrorDescriptor(
        type: AppErrorType.permission,
        severity: forceSeverity ?? AppErrorSeverity.inline,
        title: 'Access restricted',
        message: _cleanHumanMessage(
          raw,
          fallback: 'Your account does not have access to complete this action.',
        ),
        badgeLabel: 'Permission',
      );
    }

    if (forceType == AppErrorType.network ||
        lower.contains('socketexception') ||
        lower.contains('clientexception') ||
        lower.contains('network') ||
        lower.contains('connection') ||
        lower.contains('timed out') ||
        lower.contains('failed host lookup') ||
        lower.contains('xmlhttprequest')) {
      return AppErrorDescriptor(
        type: AppErrorType.network,
        severity: forceSeverity ?? AppErrorSeverity.inline,
        title: 'Lost connection',
        message: 'Lost connection — reconnecting in 5 seconds...',
        badgeLabel: 'Connection Lost',
      );
    }

    if (lower.contains('declined') ||
        lower.contains('payment') ||
        lower.contains('insufficient funds')) {
      return AppErrorDescriptor(
        type: forceType ?? AppErrorType.validation,
        severity: forceSeverity ?? AppErrorSeverity.inline,
        title: "Your payment didn't go through",
        message:
            "Your payment didn't go through. Your card or mobile money authorization was declined. Please check your payment details or try a different payment method.",
        badgeLabel: 'Payment Declined',
      );
    }

    if (forceType == AppErrorType.server ||
        lower.contains('500') ||
        lower.contains('502') ||
        lower.contains('503')) {
      return AppErrorDescriptor(
        type: AppErrorType.server,
        severity: forceSeverity ?? AppErrorSeverity.inline,
        title: "Your request didn't go through",
        message: _cleanHumanMessage(
          raw,
          fallback:
              "Your changes weren't saved yet because our server is temporarily busy. Your details are still here — tap Retry or try again in a moment.",
        ),
        badgeLabel: 'Server Issue',
      );
    }

    return AppErrorDescriptor(
      type: forceType ?? AppErrorType.server,
      severity: forceSeverity ?? AppErrorSeverity.inline,
      title: "We couldn't finish that yet",
      message: _cleanHumanMessage(
        raw,
        fallback:
            "Your changes weren't saved yet because the service didn't respond as expected. Please tap Retry or Refresh to continue.",
      ),
      badgeLabel: 'Action Needed',
    );
  }

  static bool _containsTechnicalLeak(String text) {
    final lower = text.toLowerCase();
    const leakMarkers = [
      'sqlite',
      'postgres',
      'sql ',
      'select ',
      'insert ',
      'update ',
      'delete ',
      'gql',
      'graphql',
      'econnrefused',
      '127.0.0.1',
      'localhost:',
      'stacktrace',
      'typeerror',
      'nosuchmethod',
      'null check operator',
      'errno',
      'socketexception',
      'clientexception',
      'xmlhttprequest',
    ];
    return leakMarkers.any(lower.contains);
  }

  static String _cleanHumanMessage(String raw, {required String fallback}) {
    var cleaned = raw
        .replaceFirst(RegExp(r'^Bad state:\s*'), '')
        .replaceFirst(RegExp(r'^Exception:\s*'), '')
        .replaceFirst(RegExp(r'^\[[^\]]+\]\s*'), '')
        .trim();
    final lower = cleaned.toLowerCase();
    if (cleaned.isEmpty ||
        lower == 'an error occurred' ||
        lower == 'an error occurred.' ||
        lower.contains('something went wrong') ||
        _containsTechnicalLeak(cleaned)) {
      return fallback;
    }
    return cleaned;
  }
}

class _ErrorPalette {
  final Color accent;
  final Color border;
  final Color background;
  final IconData icon;

  const _ErrorPalette({
    required this.accent,
    required this.border,
    required this.background,
    required this.icon,
  });

  static _ErrorPalette forType(AppErrorType type, {required bool dark}) {
    switch (type) {
      case AppErrorType.validation:
        return _ErrorPalette(
          accent: dark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
          border: dark ? const Color(0x88F59E0B) : const Color(0x66D97706),
          background: dark ? const Color(0x2EF59E0B) : const Color(0x1AF59E0B),
          icon: LucideIcons.alertCircle,
        );
      case AppErrorType.network:
        return _ErrorPalette(
          accent: dark ? const Color(0xFF38BDF8) : const Color(0xFF0369A1),
          border: dark ? const Color(0x8838BDF8) : const Color(0x660284C7),
          background: dark ? const Color(0x2B0284C7) : const Color(0x170284C7),
          icon: LucideIcons.wifiOff,
        );
      case AppErrorType.permission:
        return _ErrorPalette(
          accent: dark ? const Color(0xFFFB923C) : const Color(0xFFC2410C),
          border: dark ? const Color(0x88FB923C) : const Color(0x66EA580C),
          background: dark ? const Color(0x2EEA580C) : const Color(0x1AEA580C),
          icon: LucideIcons.shieldAlert,
        );
      case AppErrorType.server:
        return _ErrorPalette(
          accent: dark ? const Color(0xFFFCA5A5) : DesignTokens.danger,
          border: dark ? const Color(0x88F87171) : const Color(0x66DC2626),
          background: dark ? const Color(0x4D7F1D1D) : const Color(0x17DC2626),
          icon: LucideIcons.serverCrash,
        );
    }
  }
}

/// Inline recoverable error banner with typed visual patterns,
/// automatic 5-second reconnect countdown for network errors, and
/// guaranteed ways out (Retry, Refresh, Contact Us).
class TypedErrorBanner extends StatefulWidget {
  final Object error;
  final AppErrorType? forceType;
  final VoidCallback? onRetry;
  final VoidCallback? onRefresh;
  final bool darkSurface;
  final bool enableAutoReconnect;

  const TypedErrorBanner({
    super.key,
    required this.error,
    this.forceType,
    this.onRetry,
    this.onRefresh,
    this.darkSurface = false,
    this.enableAutoReconnect = true,
  });

  @override
  State<TypedErrorBanner> createState() => _TypedErrorBannerState();
}

class _TypedErrorBannerState extends State<TypedErrorBanner> {
  Timer? _countdownTimer;
  int _secondsRemaining = 5;

  AppErrorDescriptor get _descriptor =>
      AppErrorDescriptor.fromError(widget.error, forceType: widget.forceType);

  @override
  void initState() {
    super.initState();
    _maybeStartReconnectTimer();
  }

  @override
  void didUpdateWidget(covariant TypedErrorBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.error != widget.error ||
        oldWidget.forceType != widget.forceType) {
      _countdownTimer?.cancel();
      _maybeStartReconnectTimer();
    }
  }

  void _maybeStartReconnectTimer() {
    if (!widget.enableAutoReconnect ||
        widget.onRetry == null ||
        _descriptor.type != AppErrorType.network) {
      return;
    }
    _secondsRemaining = 5;
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsRemaining <= 1) {
        timer.cancel();
        widget.onRetry?.call();
      } else {
        setState(() => _secondsRemaining--);
      }
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = _descriptor;
    final dark =
        widget.darkSurface || Theme.of(context).brightness == Brightness.dark;
    final palette = _ErrorPalette.forType(d.type, dark: dark);
    final textColor = dark ? Colors.white : DesignTokens.ink(context);

    final effectiveMessage =
        (d.type == AppErrorType.network &&
                widget.enableAutoReconnect &&
                widget.onRetry != null)
            ? 'Lost connection — reconnecting in $_secondsRemaining seconds...'
            : d.message;

    if (d.type == AppErrorType.validation) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: palette.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: palette.border, width: 1.1),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(palette.icon, size: 16, color: palette.accent),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                effectiveMessage,
                style: TextStyle(
                  color: textColor,
                  fontSize: 13,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.border, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(palette.icon, size: 18, color: palette.accent),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: palette.accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  d.badgeLabel,
                  style: TextStyle(
                    color: palette.accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  d.title,
                  style: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            effectiveMessage,
            style: TextStyle(
              color: textColor.withValues(alpha: 0.92),
              fontSize: 13,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (widget.onRetry != null)
                OutlinedButton.icon(
                  onPressed: () {
                    _countdownTimer?.cancel();
                    widget.onRetry?.call();
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: palette.accent,
                    side: BorderSide(color: palette.border),
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(LucideIcons.rotateCw, size: 14),
                  label: Text(
                    d.type == AppErrorType.network ? 'Retry Now' : 'Retry',
                  ),
                ),
              if (widget.onRefresh != null)
                OutlinedButton.icon(
                  onPressed: widget.onRefresh,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: textColor,
                    side: BorderSide(color: palette.border),
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(LucideIcons.refreshCw, size: 14),
                  label: const Text('Refresh'),
                ),
              TextButton.icon(
                onPressed: () => showSupportContactSheet(context, d.message),
                style: TextButton.styleFrom(
                  foregroundColor: textColor.withValues(alpha: 0.85),
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(LucideIcons.lifeBuoy, size: 14),
                label: const Text('Contact Us'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Toast surface for transient errors (auto-dismissable, non-blocking).
void showTransientErrorToast(
  BuildContext context,
  Object error, {
  AppErrorType? forceType,
  VoidCallback? onRetry,
}) {
  final d = AppErrorDescriptor.fromError(error, forceType: forceType);
  final dark = Theme.of(context).brightness == Brightness.dark;
  final palette = _ErrorPalette.forType(d.type, dark: true);

  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: dark ? const Color(0xFF1E293B) : const Color(0xFF0F172A),
        duration: const Duration(seconds: 5),
        content: Row(
          children: [
            Icon(palette.icon, color: palette.accent, size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                d.message,
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
        action: onRetry != null
            ? SnackBarAction(
                label: 'Retry',
                textColor: palette.accent,
                onPressed: onRetry,
              )
            : null,
      ),
    );
}

/// Modal surface ONLY when nothing else works (critical/blocking failure).
Future<void> showCriticalErrorModal(
  BuildContext context, {
  required Object error,
  VoidCallback? onRetry,
  VoidCallback? onRefresh,
}) {
  final d = AppErrorDescriptor.fromError(
    error,
    forceSeverity: AppErrorSeverity.modal,
  );
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Row(
        children: [
          const Icon(LucideIcons.serverCrash, color: DesignTokens.danger, size: 22),
          const SizedBox(width: 10),
          Expanded(child: Text(d.title)),
        ],
      ),
      content: Text(d.message),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.of(ctx).pop();
            showSupportContactSheet(context, d.message);
          },
          child: const Text('Contact Us'),
        ),
        if (onRefresh != null)
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              onRefresh();
            },
            child: const Text('Refresh'),
          ),
        if (onRetry != null)
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              onRetry();
            },
            child: const Text('Retry'),
          )
        else
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
      ],
    ),
  );
}

Future<void> showSupportContactSheet(
  BuildContext context,
  String diagnosticSummary,
) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Row(
        children: [
          Icon(LucideIcons.lifeBuoy, size: 20, color: DesignTokens.primary),
          SizedBox(width: 8),
          Text('Contact Support'),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Need help? Reach our support team at support@ghalyworld.org and include the details below:',
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.black12,
              borderRadius: BorderRadius.circular(8),
            ),
            child: SelectableText(
              diagnosticSummary,
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
      actions: [
        TextButton.icon(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: diagnosticSummary));
            if (ctx.mounted) {
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Error details copied to clipboard')),
              );
            }
          },
          icon: const Icon(LucideIcons.copy, size: 15),
          label: const Text('Copy Details'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Done'),
        ),
      ],
    ),
  );
}
