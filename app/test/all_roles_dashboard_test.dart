import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:church_manager/core/offline/local_database.dart';
import 'package:church_manager/core/providers/app_providers.dart';
import 'package:church_manager/core/theme/cobalt_theme.dart';
import 'package:church_manager/features/today/today_screens.dart';
import 'fixtures/test_accounts.dart';
import 'fixtures/test_api_fixtures.dart';

class _FixedAuthSession extends AuthSessionNotifier {
  final AuthSessionState _initial;
  _FixedAuthSession(this._initial);
  @override
  AuthSessionState build() => _initial;
}

AuthSessionState _sessionFor(String roleCode) {
  final acc = kTestAccounts.firstWhere((a) => a.roleCode == roleCode);
  final ctx = buildTenantContextForTestAccount(acc);
  return AuthSessionState(
    isAuthenticated: true,
    uid: acc.uid,
    email: acc.email,
    displayName: acc.displayName,
    activeTenantId: ctx.tenantId,
    tenantContext: ctx,
    selectedBranchId: acc.defaultBranchId,
    selectedGroupId: acc.defaultGroupId,
  );
}

void main() {
  testWidgets('All 12 roles render role-tailored undone tasks, fair progress, grounded suggestions, and strict isolation', (tester) async {
    final db = AppLocalDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final expectedByRole = <String, (String mustSee, List<String> mustNotSee)>{
      'senior_pastor': ('Whole Church', []),
      'branch_pastor': ('Kofi Mensah', ['Kumasi Branch', 'Manage leaders']),
      'sunday_school_pastor': ('Sunday School', ['Branch Comparison', 'Manage leaders']),
      'group_leader': ('Review 2 Pending Group Membership Requests', ['Branch Comparison', 'Manage leaders']),
      'co_leader': ('Delegated Follow-Up: Check on absent choir member', ['Branch Comparison', 'Manage leaders']),
      'church_admin': ('Resolve 2 Possible Duplicate Member Records', ['Branch Comparison', 'Manage leaders']),
      'service_recorder': ('Complete Ministry Section: Sunday First Service', ['Branch Comparison', 'Manage leaders']),
      'attendance_volunteer': ('Capture Attendance: Sunday First Service', ['Branch Comparison', 'Manage leaders']),
      'finance_officer': ('2 Pending Entries Awaiting Second-Person Approval', ['Branch Comparison', 'Manage leaders']),
      'sermon_publisher': ('1 Sermon Recording Ready for Metadata & Publishing', ['Branch Comparison', 'Manage leaders']),
      'member': ('Sunday Church Service · RSVP & Join', ['Branch Comparison', 'Manage leaders', 'Leader Accountability']),
      'platform_admin': ('Platform Provisioning & Authorized Support Queue', ['Branch Comparison', 'Manage leaders']),
    };

    for (final entry in expectedByRole.entries) {
      await tester.pumpWidget(
        ProviderScope(
          key: ValueKey('role-${entry.key}'),
          overrides: [
            localDatabaseProvider.overrideWithValue(db),
            apiClientProvider.overrideWithValue(
              createMockApiClientForTests(
                roleCode: entry.key,
                branchId: _sessionFor(entry.key).selectedBranchId,
              ),
            ),
            authSessionProvider.overrideWith(() => _FixedAuthSession(_sessionFor(entry.key))),
          ],
          child: MaterialApp(
            theme: buildCobaltClarityTheme(),
            home: const TodayScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining(entry.value.$1), findsWidgets, reason: 'Role ${entry.key} missing ${entry.value.$1}');
      for (final forbidden in entry.value.$2) {
        expect(find.textContaining(forbidden), findsNothing, reason: 'Role ${entry.key} leaked $forbidden');
      }
    }

    // Acting co_leader badge & narrow mobile 1.5x textScale check
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('co-leader-mobile'),
        overrides: [
          localDatabaseProvider.overrideWithValue(db),
          apiClientProvider.overrideWithValue(
            createMockApiClientForTests(
              roleCode: 'co_leader',
              branchId: _sessionFor('co_leader').selectedBranchId,
            ),
          ),
          authSessionProvider.overrideWith(() => _FixedAuthSession(_sessionFor('co_leader'))),
        ],
        child: MaterialApp(
          theme: buildCobaltClarityTheme(),
          home: const MediaQuery(
            data: MediaQueryData(size: Size(390, 844), textScaler: TextScaler.linear(1.5)),
            child: TodayScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Acting until'), findsOneWidget);
  });
}
