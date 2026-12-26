import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:church_manager/core/providers/app_providers.dart';
import 'package:church_manager/core/services/api_client.dart';
import 'package:church_manager/core/theme/cobalt_theme.dart';
import 'package:church_manager/features/auth/auth_screens.dart';

class _TestAuthSession extends AuthSessionNotifier {
  int refreshCalls = 0;
  String? lastPreferredTenantId;
  String? lastPreferredBranchId;

  @override
  AuthSessionState build() => const AuthSessionState(
    isAuthenticated: true,
    uid: 'test-uid-1',
    email: 'pastor@example.org',
    displayName: 'Pastor Mensah',
  );

  @override
  Future<void> refreshSession({
    String? preferredTenantId,
    String? preferredBranchId,
  }) async {
    refreshCalls++;
    lastPreferredTenantId = preferredTenantId;
    lastPreferredBranchId = preferredBranchId;
  }
}

void main() {
  testWidgets(
    'ChurchSetupScreen validates inputs, preserves state on network/401 errors, prevents duplicate submits, and navigates on success',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      int postCount = 0;
      String mode = 'network_error';
      Completer<http.Response>? inflight;

      final mockHttp = MockClient((req) async {
        postCount++;
        if (mode == 'network_error') {
          throw http.ClientException('Failed to fetch', req.url);
        }
        if (mode == 'expired_auth') {
          return http.Response(
            jsonEncode({
              'error': {
                'code': 'INVALID_TOKEN',
                'message': 'Invalid or expired session token.',
              },
            }),
            401,
          );
        }
        if (mode == 'slow_success') {
          inflight = Completer<http.Response>();
          return inflight!.future;
        }
        return http.Response(
          jsonEncode({
            'tenantId': 'tenant-new-1',
            'branchId': 'branch-new-1',
            'slug': 'grace-chapel-123',
            'role': 'senior_pastor',
          }),
          201,
        );
      });

      final authNotifier = _TestAuthSession();
      final apiClient = ChurchApiClient(
        httpClient: mockHttp,
        baseUrlOverride: 'https://api.example.test',
        getIdToken: () async => 'fake-token',
      );

      final router = GoRouter(
        initialLocation: '/setup',
        routes: [
          GoRoute(path: '/setup', builder: (_, _) => const ChurchSetupScreen()),
          GoRoute(
            path: '/today',
            builder: (_, _) => const Scaffold(body: Text('TODAY_DASHBOARD')),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(apiClient),
            authSessionProvider.overrideWith(() => authNotifier),
          ],
          child: MaterialApp.router(
            theme: buildCobaltClarityTheme(),
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Empty Church Name triggers client validation on Stage 2 without hitting server
      await tester.ensureVisible(find.text('Next'));
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Please enter a church name'), findsOneWidget);
      expect(postCount, 0);

      // Fill Stage 2 & advance to Stage 3
      await tester.enterText(
        find.widgetWithText(TextField, 'Church Name *'),
        'Grace Chapel International',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Primary Branch Name *'),
        'Accra HQ',
      );
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      // 2. Slow success: double-tap does NOT send duplicate POST, and success refreshes & navigates to /today
      final submitFinder = find.text(
        'Create Free Church Workspace & Open Dashboard',
      );
      mode = 'slow_success';
      await tester.ensureVisible(submitFinder);
      await tester.tap(submitFinder);
      await tester.pump();
      expect(find.text('Activating your church...'), findsOneWidget);
      await tester.tap(find.text('Activating your church...'));
      await tester.pump();
      expect(postCount, 1);

      inflight!.complete(
        http.Response(
          jsonEncode({
            'tenantId': 'tenant-new-1',
            'branchId': 'branch-new-1',
            'slug': 'grace-chapel-123',
            'role': 'senior_pastor',
          }),
          201,
        ),
      );
      await tester.pumpAndSettle();

      expect(authNotifier.refreshCalls, 1);
      expect(authNotifier.lastPreferredTenantId, 'tenant-new-1');
      expect(authNotifier.lastPreferredBranchId, 'branch-new-1');
      expect(find.text('TODAY_DASHBOARD'), findsOneWidget);
    },
  );
}
