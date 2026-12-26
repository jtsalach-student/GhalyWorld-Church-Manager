import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:church_manager/core/providers/app_providers.dart';
import 'package:church_manager/features/modules/optional_modules_screens.dart';

import 'fixtures/test_api_fixtures.dart';

class _TestAuthSessionNotifier extends AuthSessionNotifier {
  @override
  AuthSessionState build() => buildDefaultTestSession();
}

void main() {
  testWidgets('enabled optional modules do not show unsupported actions', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authSessionProvider.overrideWith(_TestAuthSessionNotifier.new),
        ],
        child: const MaterialApp(
          home: OptionalModuleWorkspaceScreen(moduleKey: 'welfare'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Not available yet'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(ElevatedButton), findsNothing);
  });
}
