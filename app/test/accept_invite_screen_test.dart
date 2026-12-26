import 'dart:convert';

import 'package:church_manager/core/providers/app_providers.dart';
import 'package:church_manager/core/services/api_client.dart';
import 'package:church_manager/core/theme/cobalt_theme.dart';
import 'package:church_manager/features/auth/auth_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _MemorySessionTokenStore implements SessionTokenStore {
  String? token;

  @override
  Future<String?> read() async => token;

  @override
  Future<void> write(String value) async {
    token = value;
  }

  @override
  Future<void> delete() async {
    token = null;
  }
}

void main() {
  testWidgets(
    'Unauthenticated leader previews INV-Z79398RM, creates password, joins workspace, and routes to /today',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      Map<String, dynamic>? capturedAcceptBody;
      String? capturedAuthHeader;

      final mockHttp = MockClient((req) async {
        final path = req.url.path;
        if (req.method == 'GET' && path == '/invitations/preview') {
          expect(req.url.queryParameters['token'], 'INV-Z79398RM');
          return http.Response(
            jsonEncode({
              'ok': true,
              'inviteToken': 'INV-Z79398RM',
              'churchName': 'The Tsalach Church',
              'branchName': 'Dayspring Center',
              'branchId': 'branch-dayspring',
              'roleCode': 'sunday_school_pastor',
              'roleLabel': 'Sunday School Pastor',
              'email': 'kovegrace06@gmail.com',
              'accountExists': false,
            }),
            200,
          );
        }

        if (req.method == 'POST' && path == '/invitations/accept') {
          capturedAcceptBody = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'ok': true,
              'tenantId': 'tenant-tsalach',
              'branchId': 'branch-dayspring',
              'roleCode': 'sunday_school_pastor',
              'token': 'neon-jwt-grace',
              'user': {
                'uid': 'user-grace-1',
                'email': 'kovegrace06@gmail.com',
                'displayName': 'Grace Kove',
              },
            }),
            200,
          );
        }

        if (req.method == 'GET' && path == '/workspaces') {
          capturedAuthHeader = req.headers['authorization'];
          return http.Response(
            jsonEncode({
              'workspaces': [
                {
                  'tenantId': 'tenant-tsalach',
                  'tenantName': 'The Tsalach Church',
                  'slug': 'the-tsalach-church',
                  'defaultCurrency': 'GHS',
                  'defaultTimezone': 'Africa/Accra',
                  'isTenantOwner': false,
                  'roles': ['sunday_school_pastor'],
                },
              ],
            }),
            200,
          );
        }

        if (req.method == 'GET' && path == '/tenant/context') {
          return http.Response(
            jsonEncode({
              'tenant': {
                'id': 'tenant-tsalach',
                'name': 'The Tsalach Church',
                'slug': 'the-tsalach-church',
                'defaultCurrency': 'GHS',
                'defaultTimezone': 'Africa/Accra',
                'firstTimerHoursPolicy': 48,
                'requireTwoPersonFinanceApproval': true,
                'subscriptionPlanCode': 'standard',
                'firstLoginSetupCompleted': true,
              },
              'isTenantOwner': false,
              'isPlatformAdmin': false,
              'isSeniorPastor': false,
              'primaryRole': 'sunday_school_pastor',
              'branches': [
                {
                  'id': 'branch-dayspring',
                  'name': 'Dayspring Center',
                  'code': 'DSC',
                  'timezone': 'Africa/Accra',
                  'currency': 'GHS',
                  'isPrimary': false,
                },
              ],
              'authorizedBranchIds': ['branch-dayspring'],
              'weeklyTemplates': [],
              'staffDirectory': [],
              'enabledModules': [],
              'capabilities': {
                'canTakeAttendance': true,
                'canViewCareQueue': true,
              },
            }),
            200,
          );
        }

        return http.Response(
          jsonEncode({
            'error': {'code': 'NOT_FOUND', 'message': 'Unexpected path $path'},
          }),
          404,
        );
      });

      late ProviderContainer container;
      final router = GoRouter(
        initialLocation: '/accept-invite',
        routes: [
          GoRoute(
            path: '/accept-invite',
            builder: (_, _) => const AcceptInviteScreen(),
          ),
          GoRoute(
            path: '/today',
            builder: (_, _) => const Scaffold(
              body: Center(child: Text('TODAY_DASHBOARD_READY')),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);

      late AuthSessionNotifier notifierRef;
      final apiClient = ChurchApiClient(
        httpClient: mockHttp,
        baseUrlOverride: 'https://api.example.test',
        getIdToken: () async => notifierRef.state.neonAuthToken,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionTokenStorageProvider.overrideWithValue(
              _MemorySessionTokenStore(),
            ),
            apiClientProvider.overrideWith((ref) {
              notifierRef = ref.read(authSessionProvider.notifier);
              container = ref.container;
              return apiClient;
            }),
          ],
          child: MaterialApp.router(
            theme: buildCobaltClarityTheme(),
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Enter invitation token & verify preview
      await tester.enterText(
        find.byKey(const Key('accept-invite-token-field')),
        'INV-Z79398RM',
      );
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      expect(find.textContaining('The Tsalach Church'), findsOneWidget);
      expect(find.textContaining('Dayspring Center'), findsOneWidget);
      expect(find.text('Sunday School Pastor'), findsOneWidget);
      expect(find.text('Invited: kovegrace06@gmail.com'), findsOneWidget);

      final emailField = tester.widget<TextField>(
        find.byKey(const Key('accept-invite-email-field')),
      );
      expect(emailField.controller?.text, 'kovegrace06@gmail.com');

      // Enter display name & create password
      await tester.enterText(
        find.byKey(const Key('accept-invite-name-field')),
        'Grace Kove',
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('accept-invite-password-field')),
          matching: find.byType(TextField),
        ),
        'GracePass2026!',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('accept-invite-submit-btn')));
      await tester.pumpAndSettle();

      expect(capturedAcceptBody, isNotNull);
      expect(capturedAcceptBody!['inviteToken'], 'INV-Z79398RM');
      expect(capturedAcceptBody!['displayName'], 'Grace Kove');
      expect(capturedAcceptBody!['email'], 'kovegrace06@gmail.com');
      expect(capturedAcceptBody!['password'], 'GracePass2026!');
      expect(capturedAcceptBody!['mode'], 'auto');

      expect(capturedAuthHeader, 'Bearer neon-jwt-grace');

      final session = container.read(authSessionProvider);
      expect(session.isAuthenticated, isTrue);
      expect(session.activeTenantId, 'tenant-tsalach');
      expect(session.selectedBranchId, 'branch-dayspring');
      expect(session.tenantContext?.primaryRole, 'sunday_school_pastor');
      expect(find.text('TODAY_DASHBOARD_READY'), findsOneWidget);
    },
  );

  testWidgets(
    'AcceptInviteScreen renders friendly TypedErrorBanner without raw ApiException text on 404/401',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      var modeToReturn = 404;
      final mockHttp = MockClient((req) async {
        if (req.url.path == '/invitations/preview') {
          return http.Response(
            jsonEncode({
              'error': {
                'code': 'NOT_FOUND',
                'message': 'Invitation token was not found. Please check the code shared by your church.',
              },
            }),
            404,
          );
        }
        if (req.url.path == '/invitations/accept') {
          if (modeToReturn == 404) {
            return http.Response(
              jsonEncode({
                'error': {
                  'code': 'NOT_FOUND',
                  'message': 'Invitation token is invalid. Please double-check the code shared by your church.',
                },
              }),
              404,
            );
          }
          return http.Response(
            jsonEncode({
              'error': {
                'code': 'INVALID_CREDENTIALS',
                'message': 'Incorrect password for kovegrace06@gmail.com. Please check your password and try again.',
              },
            }),
            401,
          );
        }
        return http.Response('{}', 200);
      });

      final apiClient = ChurchApiClient(
        httpClient: mockHttp,
        baseUrlOverride: 'https://api.example.test',
        getIdToken: () async => null,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [apiClientProvider.overrideWithValue(apiClient)],
          child: MaterialApp(
            theme: buildCobaltClarityTheme(),
            home: const AcceptInviteScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('accept-invite-token-field')),
        'INV-NOTREAL',
      );
      await tester.enterText(
        find.byKey(const Key('accept-invite-name-field')),
        'Grace Kove',
      );
      await tester.enterText(
        find.byKey(const Key('accept-invite-email-field')),
        'kovegrace06@gmail.com',
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('accept-invite-password-field')),
          matching: find.byType(TextField),
        ),
        'GracePass2026!',
      );
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('accept-invite-submit-btn')));
      await tester.pumpAndSettle();

      expect(find.textContaining('ApiException('), findsNothing);
      expect(
        find.textContaining('Invitation token is invalid'),
        findsOneWidget,
      );

      // Switch to existing-account mode & verify 401 INVALID_CREDENTIALS shows clean message (not session-expired)
      modeToReturn = 401;
      await tester.tap(find.byKey(const Key('accept-invite-mode-toggle')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('accept-invite-submit-btn')));
      await tester.pumpAndSettle();

      expect(find.textContaining('ApiException('), findsNothing);
      expect(
        find.textContaining('Incorrect password for kovegrace06@gmail.com'),
        findsOneWidget,
      );
      expect(find.textContaining('session expired'), findsNothing);
    },
  );
}
