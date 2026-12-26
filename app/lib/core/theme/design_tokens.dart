import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Shared app-level Cobalt Clarity design tokens.
abstract final class DesignTokens {
  static const String fontFamily = 'Inter';

  static const TextStyle tabularStyle = TextStyle(
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// Derives nested inner corner radius from outer radius minus actual inset.
  static double nestedInnerRadius(double outerRadius, double inset) {
    return math.max(0.0, outerRadius - inset);
  }

  // Core Surfaces & Ink (Spatial Dark Obsidian-Slate)
  static const Color canvas = Color(0xFF0A101D);
  static const Color surface = Color(0xFF151F31);
  static const Color surfaceAlt = Color(0xFF1E2B42);
  static const Color inkPrimary = Color(0xFFF3F7FD);
  static const Color inkSecondary = Color(0xFFC2D0E4);
  static const Color inkMuted = Color(0xFF94A3B8);
  static const Color border = Color(0xFF2B3C57);

  // Brand Primary & Interactive
  static const Color primary = Color(0xFF2563EB);
  static const Color primaryPressed = Color(0xFF93C5FD);
  static const Color highlight = Color(0xFF3B82F6);
  static const Color softSurface = Color(0xFF1A3154);

  // Signature Green Accent (matching Account Settings pill #4ADE80 + #052E16)
  static const Color accentGreen = Color(0xFF4ADE80);
  static const Color accentGreenInk = Color(0xFF052E16);
  static const Color accentGreenStrong = Color(0xFF16A34A);

  // Semantic Status
  static const Color success = Color(0xFF22C55E);
  static const Color successSoft = Color(0xFF113328);
  static const Color warning = Color(0xFFFBBF24);
  static const Color warningSoft = Color(0xFF382911);
  static const Color danger = Color(0xFFE63956);
  static const Color dangerSoft = Color(0xFF3E1623);

  // Spatial Glass Surfaces & Borders
  static const Color spatialGlassFill = Color(0xBD162135);
  static const Color spatialGlassFillStrong = Color(0xD9121B2D);
  static const Color spatialInnerTileFill = Color(0x99101828);
  static const Color spatialGlassBorder = Color(0x2EFFFFFF);
  static const Color spatialGlassBorderSoft = Color(0x1CFFFFFF);
  static const Color spatialTrack = Color(0xFF29364E);
  static const Color spatialGlowBlue = Color(0x662563EB);
  static const Color spatialGlowRed = Color(0x66FF3B5C);
  static const Color spatialGlowGreen = Color(0x6610B981);

  static const double spatialPanelRadius = 22.0;

  // Radii & Spacing
  static const double radiusPill = 999.0;
  static const double radiusCard = 14.0;
  static const double radiusInput = 10.0;
  static const double radiusChip = 8.0;

  static const double space4 = 4.0;
  static const double space8 = 8.0;
  static const double space12 = 12.0;
  static const double space16 = 16.0;
  static const double space20 = 20.0;
  static const double space24 = 24.0;

  static const double minTouchTarget = 48.0;
  static const double desktopBreakpoint = 1024.0;
  static const double maxContentWidth = 1600.0;

  // Floating Glass Bottom Navigation Constants (Appendix B §14)
  static const double navCapsuleHorizontalMargin = 16.0;
  static const double navCapsuleBottomGap = 12.0;
  static const double navCapsuleHeight = 64.0;
  static const double navCapsuleMaxWidth = 520.0;
  static const double navCapsuleRadius = 26.0;
  static const double navBlurSigma = 20.0;
  static const double navBouncePeakTranslateY = -4.0;
  static const double navBouncePeakScale = 1.08;
  static const double navBounceSettleTranslateY = 1.0;
  static const double navBounceSettleScale = 0.99;

  // Motion Durations
  static const Duration skeletonDelay = Duration(milliseconds: 150);
  static const Duration slowLoadThreshold = Duration(seconds: 5);
  static const Duration navBounceTotal = Duration(milliseconds: 260);
  static const Duration navDotTransition = Duration(milliseconds: 190);

  // Soft Ambient Shadow
  static const List<BoxShadow> softShadow = [
    BoxShadow(color: Color(0x0F16243A), blurRadius: 20, offset: Offset(0, 6)),
  ];

  // Adaptive Light / Dark Helpers
  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color ink(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? Colors.white
      : const Color(0xFF0F172A);

  static Color inkMutedFor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? inkSecondary
      : const Color(0xFF475569);

  static Color surfaceFor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? surfaceAlt
      : Colors.white;

  static Color borderFor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? border
      : const Color(0xFFCBD5E1);

  static Color glassOverlay(BuildContext context, [double alpha = 0.06]) =>
      Theme.of(context).brightness == Brightness.dark
      ? Colors.white.withValues(alpha: alpha)
      : const Color(0xFF0F172A).withValues(alpha: alpha);
}

/// Shared Motion Tokens enforcing consistent, interruptible, reduced-motion-safe timing.
abstract final class MotionTokens {
  static const Duration buttonPress = Duration(milliseconds: 100);
  static const double buttonPressScale = 0.97;

  static const Duration popoverEnter = Duration(milliseconds: 200);
  static const double popoverStartScale = 0.97;

  static const Curve springCurve = Curves.easeOutBack;
  static const ScrollPhysics carouselPhysics = BouncingScrollPhysics(
    parent: AlwaysScrollableScrollPhysics(),
  );

  static const Duration drawerEnter = Duration(milliseconds: 250);

  static const Duration listStaggerStep = Duration(milliseconds: 30);
  static const int listStaggerMaxItems = 6;

  static const Duration loginFlyIn = Duration(milliseconds: 320);
  static const Duration successPulse = Duration(milliseconds: 260);

  static const Curve enterCurve = Curves.easeOutCubic;
  static const Curve exitCurve = Curves.easeInCubic;

  static bool isReducedMotion(BuildContext context, {bool appPref = false}) {
    return appPref || MediaQuery.disableAnimationsOf(context);
  }
}

/// Shared Typography & Optical Alignment Tokens.
abstract final class TypographyTokens {
  /// Trims top/bottom descender/ascender padding so pill/badge text centers optically.
  static const TextHeightBehavior trimmedHeightBehavior = TextHeightBehavior(
    applyHeightToFirstAscent: false,
    applyHeightToLastDescent: false,
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// Sets line-height to 0 on inline sub-tags so rows keep uniform vertical rhythm.
  static TextStyle subTagStyle(TextStyle base) => base.copyWith(height: 0.0);

  /// Uses typographic small-caps for acronyms instead of loud full-size all-caps.
  static TextStyle smallCapsStyle(TextStyle base) => base.copyWith(
    fontFeatures: const [FontFeature.enable('smcp')],
    letterSpacing: 0.4,
  );

  /// Smoothly scales headline font sizes with viewport width, clamped between [min] and [max].
  static double clampFontSize(
    BuildContext context, {
    required double min,
    required double vw,
    required double max,
  }) {
    final width = MediaQuery.sizeOf(context).width;
    return (width * (vw / 100.0)).clamp(min, max);
  }

  /// Truncates filenames in the middle so file extensions remain visible.
  static String truncateMiddle(String text, {int head = 12, int tail = 8}) {
    if (text.length <= head + tail + 3) return text;
    return '${text.substring(0, head)}...${text.substring(text.length - tail)}';
  }

  /// Converts straight ASCII quotes into typographic curly quotes.
  static String toCurlyQuotes(String text) {
    var out = text;
    out = out.replaceAllMapped(
      RegExp(r'(^|[\s(\[{])"([^"]*)"'),
      (m) => '${m[1]}\u201C${m[2]}\u201D',
    );
    out = out.replaceAllMapped(
      RegExp(r"(\w)'(\w)"),
      (m) => '${m[1]}\u2019${m[2]}',
    );
    return out;
  }
}
