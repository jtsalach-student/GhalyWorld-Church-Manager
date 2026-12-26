import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:church_manager/shared/widgets/floating_glass_nav_bar.dart';

void main() {
  Widget wrapNav({
    required int currentIndex,
    required ValueChanged<int> onSelectIndex,
    ValueChanged<int>? onReselectCurrentTab,
    bool? reduceMotion,
    bool? reduceVisualEffects,
    bool? hide,
    double bottomInset = 0,
  }) {
    return ProviderScope(
      child: MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(
            size: const Size(390, 844),
            viewInsets: EdgeInsets.only(bottom: bottomInset),
          ),
          child: Scaffold(
            resizeToAvoidBottomInset: false,
            body: Align(
              alignment: Alignment.bottomCenter,
              child: FloatingGlassNavBar(
                currentIndex: currentIndex,
                onSelectIndex: onSelectIndex,
                onReselectCurrentTab: onReselectCurrentTab,
                overrideReduceMotion: reduceMotion,
                overrideReduceVisualEffects: reduceVisualEffects,
                overrideHide: hide,
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('FloatingGlassNavBar enforces 5 fixed labels and 260ms single icon bounce peak & settle', (tester) async {
    int selected = 0;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) => wrapNav(
          currentIndex: selected,
          reduceMotion: false,
          reduceVisualEffects: false,
          onSelectIndex: (idx) => setState(() => selected = idx),
        ),
      ),
    );

    for (final label in ['Today', 'People', 'Activities', 'Messages', 'More']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.byKey(const Key('nav-blur-filter')), findsOneWidget);

    // Switch inactive tab 0 -> tab 1 ("People")
    await tester.tap(find.byKey(const Key('nav-tab-1')));
    await tester.pump();

    // Advance 90ms (peak overshoot ~ -4.0px translateY and ~ 1.08 scale)
    await tester.pump(const Duration(milliseconds: 90));
    final peakTransform = tester.widget<Transform>(find.byKey(const Key('nav-icon-transform-1'))).transform;
    final peakTy = peakTransform.getTranslation().y;
    final peakScale = peakTransform.getColumn(0).x;
    expect(peakTy, lessThan(-2.5));
    expect(peakScale, greaterThan(1.04));

    // Inactive tab 0 must not bounce
    final inactiveTransform = tester.widget<Transform>(find.byKey(const Key('nav-icon-transform-0'))).transform;
    expect(inactiveTransform.getTranslation().y, closeTo(0.0, 0.001));
    expect(inactiveTransform.getColumn(0).x, closeTo(1.0, 0.001));

    // Settle after 260ms
    await tester.pump(const Duration(milliseconds: 200));
    final settledTransform = tester.widget<Transform>(find.byKey(const Key('nav-icon-transform-1'))).transform;
    expect(settledTransform.getTranslation().y, closeTo(0.0, 0.01));
    expect(settledTransform.getColumn(0).x, closeTo(1.0, 0.01));
  });

  testWidgets('Same-tab re-tap fires reselect without bounce and respects reduceMotion / reduceEffects / keyboard hide', (tester) async {
    int reselectCount = 0;
    await tester.pumpWidget(
      wrapNav(
        currentIndex: 2,
        reduceMotion: false,
        reduceVisualEffects: false,
        onSelectIndex: (_) {},
        onReselectCurrentTab: (_) => reselectCount++,
      ),
    );

    await tester.tap(find.byKey(const Key('nav-tab-2')));
    await tester.pump(const Duration(milliseconds: 90));
    expect(reselectCount, 1);
    final t = tester.widget<Transform>(find.byKey(const Key('nav-icon-transform-2'))).transform;
    expect(t.getTranslation().y, closeTo(0.0, 0.001));

    // Reduced transparency swaps BackdropFilter for opaque surface
    await tester.pumpWidget(
      wrapNav(
        currentIndex: 0,
        reduceMotion: true,
        reduceVisualEffects: true,
        onSelectIndex: (_) {},
      ),
    );
    expect(find.byKey(const Key('nav-blur-filter')), findsNothing);
    expect(find.byKey(const Key('nav-opaque-surface')), findsOneWidget);

    // Keyboard open hides FloatingGlassNavBar cleanly
    await tester.pumpWidget(
      wrapNav(
        currentIndex: 0,
        bottomInset: 280,
        onSelectIndex: (_) {},
      ),
    );
    expect(find.byKey(const Key('floating-nav-hidden')), findsOneWidget);
  });
}
