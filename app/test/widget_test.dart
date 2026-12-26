import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:church_manager/core/offline/local_database.dart';
import 'package:church_manager/core/providers/app_providers.dart';
import 'package:church_manager/main.dart';
import 'package:drift/native.dart';
import 'package:church_manager/core/services/api_client.dart';

class _MemorySessionTokenStore implements SessionTokenStore {
  @override
  Future<String?> read() async => null;
  @override
  Future<void> write(String token) async {}
  @override
  Future<void> delete() async {}
}

class _OfflineApiClient extends ChurchApiClient {
  _OfflineApiClient() : super(getIdToken: () async => null);

  @override
  Future<Map<String, dynamic>> postJson(
    String path, {
    String? tenantId,
    Map<String, dynamic>? body,
  }) async {
    throw const ApiException(
      statusCode: 0,
      code: 'NETWORK_UNREACHABLE',
      message: 'Test network unavailable.',
      isNetworkError: true,
    );
  }
}

void main() {
  testWidgets(
    'App boots to centered Login Page without test accounts and sets up a clean church workspace',
    (tester) async {
      final db = AppLocalDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localDatabaseProvider.overrideWithValue(db),
            sessionTokenStorageProvider.overrideWithValue(
              _MemorySessionTokenStore(),
            ),
            apiClientProvider.overrideWithValue(_OfflineApiClient()),
          ],
          child: const ChurchManagerApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('GhalyWorld Church Manager'), findsOneWidget);
      expect(find.text('Set Up a Church'), findsOneWidget);
      expect(find.text('Accept Leader Invite'), findsOneWidget);
      expect(find.text('Need an account? Register'), findsNothing);
      expect(find.text('Try Sample Workspace'), findsNothing);
      expect(find.text('Try Test Account'), findsNothing);
      expect(find.byKey(const Key('test-accounts-menu-btn')), findsNothing);

      // Open Set Up a Church wizard & step through Stage 1 -> Next -> Stage 2 -> Next -> Stage 3
      await tester.tap(find.text('Set Up a Church'));
      await tester.pumpAndSettle();

      // Stage 1: Senior Pastor Account & Security
      await tester.enterText(
        find.widgetWithText(TextField, 'Senior Pastor Full Name *'),
        'Joshua Kwesi Tsalach klevor',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Leader Email Address *'),
        'joshua@tsalach.org',
      );
      await tester.enterText(
        find.widgetWithText(
          TextField,
          'Leader Phone Number * (e.g. +233240000000)',
        ),
        '+233241234567',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Account Password *'),
        'TsalachChurch@2026!',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Confirm Password *'),
        'TsalachChurch@2026!',
      );
      await tester.ensureVisible(find.text('Next'));
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      // Stage 2: Church & Primary Branch Details
      await tester.enterText(
        find.widgetWithText(TextField, 'Church Name *'),
        'The Tsalach Church',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Primary Branch Name *'),
        'Dayspring Center',
      );
      await tester.ensureVisible(find.text('Next'));
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      // Stage 3: Subscription Plan & secure Paystack checkout
      await tester.ensureVisible(find.text('Standard Ministry'));
      await tester.tap(find.text('Standard Ministry'));
      await tester.pumpAndSettle();

      // Verify plan details and reassuring payment copy are rendered.
      expect(
        find.textContaining('Payment is processed on Paystack'),
        findsOneWidget,
      );
      expect(
        find.textContaining('never asks for or stores card'),
        findsOneWidget,
      );

      final payBtn = find.text(
        'Continue to secure Paystack checkout · GHS 250.00/mo',
      );
      await tester.ensureVisible(payBtn);
      await tester.tap(payBtn);
      await tester.pumpAndSettle();

      expect(find.text('Lost connection'), findsOneWidget);
      expect(find.text('Today'), findsNothing);
      expect(await db.findLocalAccountByEmail('joshua@tsalach.org'), isNull);
      expect(await db.listLocalWorkspacesForUser('local-user'), isEmpty);
    },
  );
}
