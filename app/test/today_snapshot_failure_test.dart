import 'package:church_manager/core/offline/local_database.dart';
import 'package:church_manager/core/providers/app_providers.dart';
import 'package:church_manager/features/today/today_screens.dart';
import 'package:church_manager/shared/widgets/common_widgets.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/test_api_fixtures.dart';

class _FixedAuthSession extends AuthSessionNotifier {
  @override
  AuthSessionState build() => buildDefaultTestSession();
}

class _FailingSnapshotDatabase extends AppLocalDatabase {
  _FailingSnapshotDatabase() : super(NativeDatabase.memory());

  @override
  Future<void> putSnapshot({
    required String cacheKey,
    required String tenantId,
    required String userUid,
    required Map<String, dynamic> payload,
  }) async {
    throw StateError('Snapshot cache unavailable');
  }
}

void main() {
  testWidgets('live dashboard remains available when snapshot caching fails', (
    tester,
  ) async {
    final database = _FailingSnapshotDatabase();
    addTearDown(database.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localDatabaseProvider.overrideWithValue(database),
          apiClientProvider.overrideWithValue(createMockApiClientForTests()),
          authSessionProvider.overrideWith(_FixedAuthSession.new),
        ],
        child: const MaterialApp(home: TodayScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ErrorRetryView), findsNothing);
    expect(find.text('Grace Covenant Chapel'), findsWidgets);
  });
}
