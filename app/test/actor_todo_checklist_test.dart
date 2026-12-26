import 'package:church_manager/core/offline/local_database.dart';
import 'package:church_manager/core/providers/app_providers.dart';
import 'package:church_manager/core/theme/cobalt_theme.dart';
import 'package:church_manager/features/today/actor_todo_checklist_card.dart';
import 'package:church_manager/features/today/today_screens.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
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
    selectedBranchId: acc.defaultBranchId,
    selectedGroupId: acc.defaultGroupId,
  );
}

void main() {
  test('evaluateTodoActivityWindow enforces day-specific and time-specific activity windows', () {
    const sundayItem = RoleTodoItem(
      id: 'ss_sunday_duty',
      title: 'Sunday children check-in',
      subtitle: 'Sunday service window',
      scheduleLabel: 'Sun 06:30–14:30',
      activeDays: [DateTime.sunday],
      startMinutes: 390,
      endMinutes: 870,
      periodKey: '2026-11-22',
    );
    const dailyItem = RoleTodoItem(
      id: 'ss_daily_care',
      title: 'Family follow-up calls',
      subtitle: 'Anytime',
      scheduleLabel: 'Daily',
      activeDays: [],
      periodKey: '2026-11-22',
    );

    // 2026-11-22 is a Sunday; 2026-11-23 is a Monday.
    final sunday10am = DateTime(2026, 11, 22, 10, 0);
    final monday10am = DateTime(2026, 11, 23, 10, 0);
    final sunday8pm = DateTime(2026, 11, 22, 20, 0);

    expect(evaluateTodoActivityWindow(sundayItem, sunday10am).isActive, isTrue);
    expect(evaluateTodoActivityWindow(sundayItem, monday10am).isActive, isFalse);
    expect(evaluateTodoActivityWindow(sundayItem, sunday8pm).isActive, isFalse);

    expect(evaluateTodoActivityWindow(dailyItem, sunday10am).isActive, isTrue);
    expect(evaluateTodoActivityWindow(dailyItem, monday10am).isActive, isTrue);
    expect(evaluateTodoActivityWindow(dailyItem, sunday8pm).isActive, isTrue);
  });

  testWidgets('ActorTodoChecklistCard disables off-window switches and plays completion reward on toggle ON', (tester) async {
    await tester.binding.setSurfaceSize(const Size(340, 620));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final toggled = <(String, bool)>[];
    final monday10am = DateTime(2026, 11, 23, 10, 0);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: buildCobaltClarityTheme(),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: 300,
                child: ActorTodoChecklistCard(
                  key: const Key('actor-todo-checklist-card'),
                  roleCode: 'sunday_school_pastor',
                  nowOverride: monday10am,
                  onToggleOverride: (item, completed) async {
                    toggled.add((item.id, completed));
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Sunday-specific switch should be disabled on Monday
    final sundaySwitch = tester.widget<Switch>(
      find.byKey(const Key('todo-switch-ss_sunday_checkin')),
    );
    expect(sundaySwitch.onChanged, isNull);
    expect(find.text('Locked'), findsWidgets);

    // Daily switch should be enabled
    final dailySwitchFinder = find.byKey(const Key('todo-switch-ss_family_followup'));
    final dailySwitch = tester.widget<Switch>(dailySwitchFinder);
    expect(dailySwitch.onChanged, isNotNull);
    expect(dailySwitch.value, isFalse);
    expect(find.text('Mon · 0 of 4 done'), findsOneWidget);

    await tester.tap(dailySwitchFinder);
    await tester.pump(const Duration(milliseconds: 250));

    expect(toggled, [('ss_family_followup', true)]);
    expect(find.text('Mon · 1 of 4 done'), findsOneWidget);
    expect(find.byKey(const Key('todo-reward-banner')), findsOneWidget);
    expect(find.textContaining('All active tasks completed!'), findsOneWidget);

    // Drain reward auto-hide timer cleanly
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });

  testWidgets('TodayScreen hides checklist on Senior Pastor and shows 1/4-width card on Branch & Sunday School Pastors', (tester) async {
    final db = AppLocalDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    Future<void> pumpRole(String roleCode) async {
      await tester.pumpWidget(
        ProviderScope(
          key: ValueKey('scope-$roleCode'),
          overrides: [
            localDatabaseProvider.overrideWithValue(db),
            apiClientProvider.overrideWithValue(createMockApiClientForTests(roleCode: roleCode)),
            authSessionProvider.overrideWith(() => _FixedAuthSession(_sessionForRole(roleCode))),
          ],
          child: MaterialApp(
            theme: buildCobaltClarityTheme(),
            home: const TodayScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    // 1. Senior Pastor: NO checklist card
    await pumpRole('senior_pastor');
    expect(find.byKey(const Key('actor-todo-checklist-card')), findsNothing);

    // 2. Branch Pastor: 1/4-width checklist card
    await pumpRole('branch_pastor');
    final bpCardFinder = find.byKey(const Key('actor-todo-checklist-card'));
    expect(bpCardFinder, findsOneWidget);
    final bpCardW = tester.getSize(bpCardFinder).width;
    final bpRowW = tester
        .getSize(find.ancestor(of: bpCardFinder, matching: find.byType(Row)).first)
        .width;
    final bpRatio = bpCardW / bpRowW;
    expect(bpRatio, inInclusiveRange(0.20, 0.28));

    // 3. Sunday School Pastor: 1/4-width checklist card
    await pumpRole('sunday_school_pastor');
    final ssCardFinder = find.byKey(const Key('actor-todo-checklist-card'));
    expect(ssCardFinder, findsOneWidget);
    final ssCardW = tester.getSize(ssCardFinder).width;
    final ssRowW = tester
        .getSize(find.ancestor(of: ssCardFinder, matching: find.byType(Row)).first)
        .width;
    final ssRatio = ssCardW / ssRowW;
    expect(ssRatio, inInclusiveRange(0.20, 0.28));
  });
}
