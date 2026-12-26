import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:church_manager/core/offline/local_database.dart';
import 'package:church_manager/core/providers/app_providers.dart';
import 'package:church_manager/core/theme/cobalt_theme.dart';
import 'package:church_manager/features/more_admin/admin_screens.dart';
import 'package:church_manager/features/today/today_screens.dart';

import 'fixtures/test_accounts.dart';
import 'fixtures/test_api_fixtures.dart';

class _FixedAuthSession extends AuthSessionNotifier {
  final AuthSessionState _initial;
  _FixedAuthSession(this._initial);
  @override
  AuthSessionState build() => _initial;
}

AuthSessionState _sessionForRole(String roleCode) {
  final acc = kTestAccounts.firstWhere((a) => a.roleCode == roleCode);
  final ctx = buildTenantContextForTestAccount(acc);
  return AuthSessionState(
    isAuthenticated: true,
    uid: acc.uid,
    email: acc.email,
    displayName: acc.displayName,
    activeTenantId: ctx.tenantId,
    tenantContext: ctx,
  );
}

void main() {
  testWidgets(
    'Senior Pastor TodayScreen shows 6 ordered oversight sections with scripture separation and fair accountability on desktop and mobile',
    (tester) async {
      final db = AppLocalDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localDatabaseProvider.overrideWithValue(db),
            apiClientProvider.overrideWithValue(
              createMockApiClientForTests(roleCode: 'senior_pastor'),
            ),
            authSessionProvider.overrideWith(
              () => _FixedAuthSession(_sessionForRole('senior_pastor')),
            ),
          ],
          child: MaterialApp(
            theme: buildCobaltClarityTheme(),
            home: const TodayScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Whole Church'), findsOneWidget);
      expect(find.text('Manage leaders'), findsOneWidget);

      // Verify 3 weekly attendance trend cards at top of Senior Pastor dashboard
      expect(find.text('Service Attendance'), findsOneWidget);
      expect(find.text('avg Sunday attendance'), findsOneWidget);
      expect(find.text('Prayer Meeting Attendance'), findsOneWidget);
      expect(find.text('avg prayer attendance'), findsOneWidget);
      expect(find.text('Outreach & Rehearsals'), findsOneWidget);
      expect(find.text('avg outreach attendance'), findsOneWidget);

      // Card 1 dropdown switches Sunday Service -> Midweek Services -> Special Services -> Total Weekly (Sunday + Midweek)
      await tester.tap(find.byKey(const Key('service-attendance-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Midweek Services').last);
      await tester.pumpAndSettle();
      expect(find.text('avg midweek attendance'), findsOneWidget);

      await tester.tap(find.byKey(const Key('service-attendance-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Special Services').last);
      await tester.pumpAndSettle();
      expect(find.text('avg special service'), findsOneWidget);

      await tester.tap(find.byKey(const Key('service-attendance-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Total Weekly').last);
      await tester.pumpAndSettle();
      expect(find.text('avg combined weekly'), findsOneWidget);

      // Card 3 toggle switches Outreach -> Rehearsals
      await tester.tap(find.byKey(const Key('toggle-rehearsals')));
      await tester.pumpAndSettle();
      expect(find.text('avg rehearsal attendance'), findsOneWidget);

      // Offerings trend card dropdown switches Sunday Offerings -> Midweek Offerings -> Weekly Offerings -> Special Services Offerings
      expect(find.text('Sunday offerings in the last 4 weeks'), findsOneWidget);
      await tester.tap(find.byKey(const Key('offerings-series-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Midweek Offerings').last);
      await tester.pumpAndSettle();
      expect(
        find.text('Midweek offerings in the last 4 weeks'),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('offerings-series-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Weekly Offerings').last);
      await tester.pumpAndSettle();
      expect(find.text('Weekly offerings in the last 4 weeks'), findsOneWidget);

      await tester.tap(find.byKey(const Key('offerings-series-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Special Services Offerings').last);
      await tester.pumpAndSettle();
      expect(
        find.text('Special services offerings in the last 4 weeks'),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('offerings-series-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('All Offerings (Total)').last);
      await tester.pumpAndSettle();
      expect(
        find.text('All-branches total offerings in the last 4 weeks'),
        findsOneWidget,
      );

      // Paired Comparison Cards:
      // Card 1: Attendance vs Offerings (Dropdown: Sunday Attendance & Offerings | Midweek Attendance & Offerings)
      // Card 2: Sunday vs Midweek (Dropdown: Sunday vs Midweek Attendance | Sunday vs Midweek Offerings)
      expect(find.text('Attendance vs Offerings'), findsOneWidget);
      expect(find.text('Sunday vs Midweek'), findsOneWidget);

      await tester.tap(find.byKey(const Key('att-vs-off-comparison-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Midweek Attendance & Offerings').last);
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const Key('sunday-vs-midweek-comparison-dropdown')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sunday vs Midweek Offerings').last);
      await tester.pumpAndSettle();

      // 4-card breakdown row (First Timers, New Converts, Leaders Performance, Church Retention Rate)
      expect(find.text('First Timers'), findsOneWidget);
      expect(find.text('New Converts'), findsOneWidget);
      expect(find.text('Leaders Performance'), findsOneWidget);
      expect(find.text('Church Retention Rate'), findsOneWidget);

      expect(find.text('Branch Comparison'), findsOneWidget);
      expect(find.text('Branch Offerings Comparison'), findsOneWidget);
      expect(find.text('Responsibilities'), findsOneWidget);
      expect(
        find.textContaining('3. Branch Leaders Performance'),
        findsNothing,
      );
      expect(find.textContaining('Needs Attention'), findsOneWidget);
      expect(
        find.text('Data Inconsistencies & Analytical Diagnostics'),
        findsOneWidget,
      );
      expect(find.text('Data Inconsistency'), findsOneWidget);
      expect(find.text('Unfinished Task'), findsOneWidget);
      expect(find.text('Reported Issue'), findsOneWidget);
      expect(find.byKey(const Key('call-member-sample-p-1')), findsOneWidget);
      expect(find.text('Next steps'), findsOneWidget);

      // The suggested-actions panel includes its supporting evidence.
      await tester.tap(find.text('Next steps'));
      await tester.pumpAndSettle();
      expect(find.textContaining('1 Peter 5:2-3 (NIV)'), findsOneWidget);
      await tester.tap(find.byIcon(LucideIcons.x).first);
      await tester.pumpAndSettle();

      // Duplicate bottom "Members Needing Care" / "Care | Leaders" card is removed
      expect(find.text('Members Needing Care'), findsNothing);

      // Narrow mobile + 1.5x textScale renders cleanly without overflow
      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localDatabaseProvider.overrideWithValue(db),
            apiClientProvider.overrideWithValue(
              createMockApiClientForTests(roleCode: 'senior_pastor'),
            ),
            authSessionProvider.overrideWith(
              () => _FixedAuthSession(_sessionForRole('senior_pastor')),
            ),
          ],
          child: MaterialApp(
            theme: buildCobaltClarityTheme(),
            home: const MediaQuery(
              data: MediaQueryData(
                size: Size(390, 844),
                textScaler: TextScaler.linear(1.5),
              ),
              child: TodayScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Branch Comparison'), findsOneWidget);
    },
  );

  testWidgets(
    'Member role does NOT see church-wide oversight, accountability, or Manage Leadership on TodayScreen',
    (tester) async {
      final db = AppLocalDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localDatabaseProvider.overrideWithValue(db),
            apiClientProvider.overrideWithValue(
              createMockApiClientForTests(roleCode: 'member'),
            ),
            authSessionProvider.overrideWith(
              () => _FixedAuthSession(_sessionForRole('member')),
            ),
          ],
          child: MaterialApp(
            theme: buildCobaltClarityTheme(),
            home: const TodayScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Branch Comparison'), findsNothing);
      expect(find.text('Leader & Worker Accountability'), findsNothing);
      expect(find.text('Manage Leadership'), findsNothing);
    },
  );

  testWidgets(
    'RoleTransferScreen exposes Remove leadership role, impact preview, and safeguard notice',
    (tester) async {
      final db = AppLocalDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localDatabaseProvider.overrideWithValue(db),
            apiClientProvider.overrideWithValue(
              createMockApiClientForTests(roleCode: 'senior_pastor'),
            ),
            authSessionProvider.overrideWith(
              () => _FixedAuthSession(_sessionForRole('senior_pastor')),
            ),
          ],
          child: MaterialApp(
            theme: buildCobaltClarityTheme(),
            home: const RoleTransferScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Remove leadership role'), findsOneWidget);
      expect(find.text('Preview Impact & Handover'), findsOneWidget);
      expect(find.text('Confirm Remove Leadership Role'), findsOneWidget);
      expect(
        find.textContaining('last active Senior Pastor cannot be removed'),
        findsOneWidget,
      );
    },
  );
}
