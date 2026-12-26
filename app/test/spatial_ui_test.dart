import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:church_manager/core/offline/local_database.dart';
import 'package:church_manager/core/providers/app_providers.dart';
import 'package:church_manager/core/router/app_router.dart';
import 'package:church_manager/core/theme/cobalt_theme.dart';
import 'package:church_manager/core/theme/design_tokens.dart';
import 'package:church_manager/features/auth/auth_screens.dart';
import 'package:church_manager/features/care/care_screens.dart';
import 'package:church_manager/features/today/today_screens.dart';
import 'package:church_manager/main.dart';
import 'package:church_manager/shared/widgets/floating_glass_nav_bar.dart';
import 'package:church_manager/shared/widgets/spatial_widgets.dart';

import 'fixtures/sample_demo_data.dart';
import 'fixtures/test_accounts.dart';
import 'fixtures/test_api_fixtures.dart';

class _FixedAuthSession extends AuthSessionNotifier {
  final AuthSessionState _initial;
  _FixedAuthSession(this._initial);
  @override
  AuthSessionState build() => _initial;
}

class _MemorySessionTokenStore implements SessionTokenStore {
  @override
  Future<String?> read() async => null;
  @override
  Future<void> write(String token) async {}
  @override
  Future<void> delete() async {}
}

void main() {
  testWidgets(
    'StatusBadgeIconTile shows RED with count badge when pending > 0 and GREEN when done (0)',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCobaltClarityTheme(),
          home: const Scaffold(
            body: Row(
              children: [
                StatusBadgeIconTile(
                  icon: LucideIcons.phoneCall,
                  label: 'Undone Calls',
                  pendingCount: 3,
                ),
                StatusBadgeIconTile(
                  icon: LucideIcons.phoneCall,
                  label: 'Done Calls',
                  pendingCount: 0,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('3'), findsOneWidget);
      expect(find.byIcon(Icons.check), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Icon &&
              w.icon == LucideIcons.phoneCall &&
              w.color == const Color(0xFFFF3B5C),
        ),
        findsOneWidget,
      );
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Icon &&
              w.icon == LucideIcons.phoneCall &&
              w.color == DesignTokens.success,
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'TodayScreen consolidates Metrics Snapshot & Urgent 48h Follow-Up into single SpatialGlassPanel cards with gauge & bars',
    (tester) async {
      final db = AppLocalDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      await tester.binding.setSurfaceSize(const Size(1280, 840));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localDatabaseProvider.overrideWithValue(db),
            apiClientProvider.overrideWithValue(createMockApiClientForTests()),
            authSessionProvider.overrideWith(
              () => _FixedAuthSession(
                AuthSessionState(
                  isAuthenticated: true,
                  uid: 'sample-user',
                  displayName: 'Pastor Demo',
                  activeTenantId: SampleDemoData.sampleTenantId,
                  tenantContext: SampleDemoData.tenantContext,
                ),
              ),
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
      expect(find.text('Unique Attendance'), findsOneWidget);
      expect(find.text('48h Follow-Up'), findsOneWidget);
      expect(find.text('Work Completed'), findsOneWidget);
      expect(find.text('Branch Comparison'), findsOneWidget);
      expect(find.text('Responsibilities'), findsOneWidget);
      expect(find.textContaining('Kofi Mensah'), findsWidgets);
      expect(find.textContaining('Abena Osei'), findsWidgets);
    },
  );

  testWidgets(
    'wide layouts use labeled rail navigation while tablet and mobile layouts use bottom navigation',
    (tester) async {
      final db = AppLocalDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      await tester.binding.setSurfaceSize(const Size(1280, 840));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final container = ProviderContainer(
        overrides: [
          localDatabaseProvider.overrideWithValue(db),
          sessionTokenStorageProvider.overrideWithValue(
            _MemorySessionTokenStore(),
          ),
          apiClientProvider.overrideWithValue(createMockApiClientForTests()),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const ChurchManagerApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(GlassmorphismBackdrop), findsOneWidget);
      expect(find.text('Set Up a Church'), findsOneWidget);
      expect(find.text('Accept Leader Invite'), findsOneWidget);
      expect(find.text('Try Sample Workspace'), findsNothing);
      expect(find.text('Try Test Account'), findsNothing);

      container
          .read(authSessionProvider.notifier)
          .setSessionForTesting(buildDefaultTestSession());
      container.read(appRouterProvider).go('/today');
      await tester.pumpAndSettle();

      expect(find.byType(SpatialSideRail), findsOneWidget);
      expect(find.byType(SpatialBottomScopeBar), findsOneWidget);
      expect(find.byType(FloatingGlassNavBar), findsNothing);
      expect(find.byKey(const Key('nav-tab-0')), findsOneWidget);
      expect(find.byKey(const Key('nav-tab-1')), findsOneWidget);
      expect(find.byKey(const Key('nav-tab-2')), findsOneWidget);
      expect(find.byKey(const Key('nav-tab-3')), findsOneWidget);
      expect(find.byKey(const Key('nav-tab-4')), findsOneWidget);
      expect(find.byKey(const Key('rail-logout-btn')), findsOneWidget);
      expect(find.byTooltip('Today'), findsOneWidget);
      expect(find.byTooltip('People'), findsOneWidget);
      expect(find.byTooltip('Activities'), findsOneWidget);
      expect(find.byTooltip('Messages'), findsOneWidget);
      expect(find.byTooltip('More'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(SpatialSideRail),
          matching: find.byTooltip('Log out'),
        ),
        findsOneWidget,
      );
      for (final label in [
        'Today',
        'People',
        'Activities',
        'Messages',
        'More',
      ]) {
        expect(
          find.descendant(
            of: find.byType(SpatialSideRail),
            matching: find.text(label),
          ),
          findsOneWidget,
        );
      }

      await tester.tap(find.byKey(const Key('nav-tab-4')));
      await tester.pumpAndSettle();
      expect(find.text('Ministry & Operations'), findsOneWidget);
      expect(find.text('Finance & Church Administration'), findsOneWidget);

      await tester.binding.setSurfaceSize(const Size(900, 900));
      await tester.pumpAndSettle();
      expect(find.byType(SpatialSideRail), findsNothing);
      expect(find.byType(FloatingGlassNavBar), findsOneWidget);

      await tester.binding.setSurfaceSize(const Size(412, 892));
      await tester.pumpAndSettle();
      expect(find.byType(SpatialSideRail), findsNothing);
      expect(find.byType(FloatingGlassNavBar), findsOneWidget);
    },
  );

  testWidgets(
    'SignInScreen and CareQueueScreen render without overflow at 320px 2.0x textScale',
    (tester) async {
      final db = AppLocalDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('signin-320'),
          overrides: [localDatabaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: buildCobaltClarityTheme(),
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(2.0),
              ),
              child: const SignInScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(GlassmorphismBackdrop), findsOneWidget);
      expect(find.text('Sign In'), findsWidgets);

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('care-320'),
          overrides: [
            localDatabaseProvider.overrideWithValue(db),
            apiClientProvider.overrideWithValue(createMockApiClientForTests()),
            authSessionProvider.overrideWith(
              () => _FixedAuthSession(
                AuthSessionState(
                  isAuthenticated: true,
                  uid: 'sample-user',
                  activeTenantId: SampleDemoData.sampleTenantId,
                  tenantContext: SampleDemoData.tenantContext,
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: buildCobaltClarityTheme(),
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(2.0),
              ),
              child: const CareQueueScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('48h Follow-Up Calls'), findsOneWidget);
      expect(find.text('Kofi Mensah'), findsOneWidget);
    },
  );

  testWidgets(
    'All 12 role test accounts sign in cleanly and UI matches server capabilities',
    (tester) async {
      expect(kTestAccounts.length, 12);
      final db = AppLocalDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      for (final acct in kTestAccounts) {
        await tester.binding.setSurfaceSize(const Size(1280, 900));
        final container = ProviderContainer(
          overrides: [
            localDatabaseProvider.overrideWithValue(db),
            sessionTokenStorageProvider.overrideWithValue(
              _MemorySessionTokenStore(),
            ),
            apiClientProvider.overrideWithValue(createMockApiClientForTests()),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            key: ValueKey('role-login-${acct.roleCode}'),
            container: container,
            child: const ChurchManagerApp(),
          ),
        );
        await tester.pumpAndSettle();

        // Verify test account button is removed from the sign-in screen
        expect(find.byKey(const Key('test-accounts-menu-btn')), findsNothing);
        expect(find.text('Try Test Account'), findsNothing);

        container
            .read(authSessionProvider.notifier)
            .setSessionForTesting(buildTestAccountSession(acct));
        container.read(appRouterProvider).go('/today');
        await tester.pumpAndSettle();

        expect(find.text('Grace Covenant Chapel'), findsWidgets);
        expect(find.byKey(const Key('rail-logout-btn')), findsOneWidget);
        if (acct.roleCode == 'senior_pastor') {
          expect(find.text('All Branches'), findsWidgets);
          expect(find.text('Branch Comparison'), findsOneWidget);
          expect(find.text('Responsibilities'), findsOneWidget);
        } else {
          expect(find.text('All Branches'), findsNothing);
          expect(find.text('Branch Comparison'), findsNothing);
          expect(find.text('Responsibilities'), findsNothing);
        }

        // Navigate to More tab and verify UI capability visibility
        await tester.tap(find.byKey(const Key('nav-tab-4')));
        await tester.pumpAndSettle();
        if (acct.roleCode == 'senior_pastor' ||
            acct.roleCode == 'finance_officer') {
          expect(find.text('Finance & Ledger'), findsOneWidget);
        } else {
          expect(find.text('Finance & Ledger'), findsNothing);
        }
        // Support & Settings moved from More into Settings / Side Rail
        expect(find.text('Settings, Accessibility & Offline'), findsNothing);
        expect(find.text('Support & Time-Limited Grants'), findsNothing);
        expect(find.text('Support Requests'), findsNothing);

        expect(find.byKey(const Key('rail-settings-btn')), findsOneWidget);
        await tester.tap(find.byKey(const Key('rail-settings-btn')));
        await tester.pumpAndSettle();
        if (acct.roleCode == 'senior_pastor') {
          expect(find.text('Support & Time-Limited Grants'), findsOneWidget);
        } else {
          expect(find.text('Support & Time-Limited Grants'), findsNothing);
          expect(find.text('Support Requests'), findsOneWidget);
        }
        await tester.pageBack();
        await tester.pumpAndSettle();

        if (acct.roleCode == 'member') {
          await tester.tap(find.byKey(const Key('nav-tab-0')));
          await tester.pumpAndSettle();
          expect(find.text('Church Metrics Snapshot'), findsNothing);
          expect(find.text('48h Follow-Up'), findsNothing);
          expect(find.text('Finance'), findsNothing);

          await tester.tap(find.byKey(const Key('nav-tab-1')));
          await tester.pumpAndSettle();
          expect(find.text('My Profile & Personal Access'), findsOneWidget);
          expect(find.text('Church Directory'), findsNothing);
        }

        if (acct.roleCode == 'branch_pastor') {
          expect(find.text('Branches & Church Settings'), findsOneWidget);
          await tester.tap(find.text('Branches & Church Settings'));
          await tester.pumpAndSettle();
          expect(find.textContaining('Accra Central'), findsOneWidget);
          expect(find.textContaining('Kumasi Branch'), findsNothing);
          expect(find.text('Configure My Branch Settings'), findsOneWidget);
          await tester.pageBack();
          await tester.pumpAndSettle();
        }

        if (acct.roleCode == 'senior_pastor') {
          await tester.tap(find.byKey(const Key('nav-tab-1')));
          await tester.pumpAndSettle();
          expect(find.text('People'), findsWidgets);
          expect(find.text('Kofi Mensah'), findsWidgets);

          await tester.tap(find.text('Kofi Mensah').first);
          await tester.pumpAndSettle();
          expect(find.text('Promote Stage'), findsOneWidget);
          expect(find.text('Restricted Pastoral Notes'), findsOneWidget);
          Navigator.of(tester.element(find.text('Promote Stage'))).pop();
          await tester.pumpAndSettle();

          // Also verify mobile bottom nav bar -> People works as Senior Pastor
          await tester.binding.setSurfaceSize(const Size(412, 892));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('nav-tab-0')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('nav-tab-1')));
          await tester.pumpAndSettle();
          expect(find.text('Kofi Mensah'), findsWidgets);
          await tester.binding.setSurfaceSize(const Size(1280, 800));
          await tester.pumpAndSettle();

          expect(find.byKey(const Key('rail-profile-btn')), findsOneWidget);
          await tester.tap(find.byKey(const Key('rail-profile-btn')));
          await tester.pumpAndSettle();
          expect(find.textContaining('Settings'), findsWidgets);
          await tester.pageBack();
          await tester.pumpAndSettle();
        }

        await tester.tap(find.byKey(const Key('rail-logout-btn')));
        await tester.pumpAndSettle();
        expect(find.text('Set Up a Church'), findsOneWidget);
      }
      await tester.binding.setSurfaceSize(null);
    },
  );
}
