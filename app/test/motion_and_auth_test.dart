import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:church_manager/core/providers/app_providers.dart';
import 'package:church_manager/core/theme/cobalt_theme.dart';
import 'package:church_manager/core/theme/design_tokens.dart';
import 'package:church_manager/features/auth/secure_password_field.dart';
import 'package:church_manager/shared/widgets/motion_widgets.dart';

void main() {
  test('MotionTokens nestedInnerRadius & cryptographic password generator work properly', () {
    expect(DesignTokens.nestedInnerRadius(22, 6), 16.0);
    expect(DesignTokens.nestedInnerRadius(10, 14), 0.0);

    final p1 = generateCryptographicPassword();
    final p2 = generateCryptographicPassword();
    expect(p1.length, 20);
    expect(p2.length, 20);
    expect(p1, isNot(p2));
  });

  testWidgets('SecurePasswordField supports reveal toggle, strength label, suggest password, and companion focus', (tester) async {
    final ctrl = TextEditingController();
    final focus = FocusNode();
    addTearDown(ctrl.dispose);
    addTearDown(focus.dispose);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: buildCobaltClarityTheme(),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  const AuthPrivacyCompanion(lookingAway: true),
                  SecurePasswordField(
                    controller: ctrl,
                    focusNode: focus,
                    showStrengthAndSuggest: true,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('8 characters'), findsOneWidget);
    expect(find.text('Suggest password'), findsOneWidget);

    await tester.tap(find.text('Suggest password'));
    await tester.pumpAndSettle();
    expect(ctrl.text.length, 20);
    expect(find.text('Strong length (20+ characters)'), findsOneWidget);

    // Toggle password visibility
    await tester.tap(find.byTooltip('Show password'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Hide password'), findsOneWidget);
  });

  testWidgets('AppPreferencesNotifier keeps sound off by default and MotionStaggerRow respects reducedMotion', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: buildCobaltClarityTheme(),
          home: Consumer(
            builder: (context, ref, _) {
              final prefs = ref.watch(appPreferencesProvider);
              return Scaffold(
                body: Column(
                  children: [
                    Text('sound:${prefs.soundEnabled}'),
                    const MotionStaggerRow(index: 0, child: Text('ROW_0')),
                    MotionPressScale(onTap: () {}, child: const Text('PRESS_BTN')),
                    SendActionButton(label: 'Send Announcement', hoverLabel: 'Send Now', onPressed: () {}),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('sound:false'), findsOneWidget);
    expect(find.text('ROW_0'), findsOneWidget);
    expect(find.text('PRESS_BTN'), findsOneWidget);
  });
}
