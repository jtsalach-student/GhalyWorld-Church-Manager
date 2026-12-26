import 'dart:convert';

import 'package:church_manager/core/offline/local_database.dart';
import 'package:church_manager/core/providers/app_providers.dart';
import 'package:church_manager/core/router/app_router.dart';
import 'package:church_manager/core/services/api_client.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'fixtures/test_accounts.dart';

class _FixedAuthSession extends AuthSessionNotifier {
  final AuthSessionState initial;

  _FixedAuthSession(this.initial);

  @override
  AuthSessionState build() => initial;
}

void main() {
  testWidgets(
    'signed-in users must complete active tasks before reaching Today',
    (tester) async {
      final account = kTestAccounts.firstWhere((a) => a.roleCode == 'member');
      final context = buildTenantContextForTestAccount(account);
      final db = AppLocalDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final apiClient = ChurchApiClient(
        baseUrlOverride: 'https://test.invalid',
        getIdToken: () async => 'test-token',
        httpClient: MockClient((request) async {
          if (request.url.path == '/today') {
            return http.Response(
              jsonEncode({
                'activityChecklistRole': 'member',
                'activityChecklist': [
                  {
                    'id': 'test_daily_task',
                    'title': 'Review today’s ministry tasks',
                    'subtitle': 'Check assigned follow-ups',
                    'scheduleLabel': 'Daily',
                    'activeDays': <int>[],
                    'periodKey': '2026-12-26',
                    'completed': false,
                  },
                ],
                'upcomingActivities': <dynamic>[],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response(
            jsonEncode({'ok': true}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      final container = ProviderContainer(
        overrides: [
          localDatabaseProvider.overrideWithValue(db),
          apiClientProvider.overrideWithValue(apiClient),
          authSessionProvider.overrideWith(
            () => _FixedAuthSession(
              AuthSessionState(
                isAuthenticated: true,
                uid: account.uid,
                activeTenantId: context.tenantId,
                tenantContext: context,
              ),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      final router = container.read(appRouterProvider);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        router.routeInformationProvider.value.uri.path,
        '/daily-checklist',
      );
      expect(find.text('Your tasks for today'), findsOneWidget);

      router.go('/people');
      await tester.pumpAndSettle();
      expect(
        router.routeInformationProvider.value.uri.path,
        '/daily-checklist',
      );

      await tester.tap(find.byKey(const Key('todo-switch-test_daily_task')));
      await tester.pumpAndSettle();

      expect(
        container.read(authSessionProvider).dailyChecklistComplete,
        isTrue,
      );
      expect(router.routeInformationProvider.value.uri.path, '/today');
    },
  );
}
