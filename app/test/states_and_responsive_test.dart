import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:church_manager/core/offline/local_database.dart';
import 'package:church_manager/core/providers/app_providers.dart';
import 'package:church_manager/core/theme/cobalt_theme.dart';
import 'package:church_manager/features/today/today_screens.dart';
import 'package:church_manager/shared/widgets/common_widgets.dart';
import 'fixtures/test_api_fixtures.dart';
import 'package:church_manager/shared/widgets/skeletons.dart';

void main() {
  testWidgets('DelayedSkeletonWrapper obeys 150ms delay and 5s slow-load recovery threshold', (tester) async {
    int retries = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DelayedSkeletonWrapper(
            isLoading: true,
            skeleton: const SkeletonCardList(count: 2),
            onRetry: () => retries++,
            child: const Text('Loaded'),
          ),
        ),
      ),
    );

    // Before 150ms: no skeleton flash
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('loading-pre-skeleton')), findsOneWidget);
    expect(find.byKey(const Key('skeleton-card-list')), findsNothing);

    // After 150ms: layout-matched skeleton appears
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.byKey(const Key('skeleton-card-list')), findsOneWidget);
    expect(find.byKey(const Key('slow-load-recovery-banner')), findsNothing);

    // After 5s: recovery banner with Retry appears
    await tester.pump(const Duration(seconds: 5));
    expect(find.byKey(const Key('slow-load-recovery-banner')), findsOneWidget);
    await tester.tap(find.text('Retry'));
    expect(retries, 1);
  });

  testWidgets('AccessibleBarChart toggles cleanly between bar view and DataTable', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AccessibleBarChart(
            title: 'Weekly Metrics',
            items: [
              ChartPointItem(label: 'On-Time Care', value: 86.4, formattedValue: '86.4%'),
              ChartPointItem(label: '48h Compliance', value: 84.6, formattedValue: '84.6%'),
            ],
            valueLabel: 'Percent',
          ),
        ),
      ),
    );

    expect(find.byType(LinearProgressIndicator), findsNWidgets(2));
    expect(find.byType(DataTable), findsNothing);

    await tester.tap(find.byKey(const Key('toggle-chart-table')));
    await tester.pumpAndSettle();
    expect(find.byType(DataTable), findsOneWidget);
    expect(find.text('On-Time Care'), findsOneWidget);
  });

  testWidgets('TodayScreen renders cleanly at 320px, 768px, 1280px and 2.0x text scale without overflow (TST-11)', (tester) async {
    for (final size in const [Size(320, 640), Size(768, 1024), Size(1280, 800)]) {
      final db = AppLocalDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localDatabaseProvider.overrideWithValue(db),
            apiClientProvider.overrideWithValue(createMockApiClientForTests()),
          ],
          child: Consumer(
            builder: (context, ref, _) {
              Future.microtask(() => ref.read(authSessionProvider.notifier).setSessionForTesting(buildDefaultTestSession()));
              return MaterialApp(
                theme: buildCobaltClarityTheme(),
                home: MediaQuery(
                  data: MediaQueryData(size: size, textScaler: const TextScaler.linear(2.0)),
                  child: const TodayScreen(),
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
      await db.close();
    }
    await tester.binding.setSurfaceSize(null);
  });
}
