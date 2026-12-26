import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:church_manager/core/domain/service_schedule_helper.dart';
import 'package:church_manager/core/models/app_models.dart';
import 'package:church_manager/core/offline/local_database.dart';
import 'package:church_manager/core/providers/app_providers.dart';
import 'package:church_manager/core/router/app_router.dart';
import 'package:church_manager/core/services/api_client.dart';
import 'package:church_manager/features/activities/activities_screens.dart';
import 'package:church_manager/features/more_admin/admin_screens.dart';

import 'fixtures/sample_demo_data.dart';
import 'fixtures/test_api_fixtures.dart';

class _FixedAuthSessionNotifier extends AuthSessionNotifier {
  final AuthSessionState initialState;
  _FixedAuthSessionNotifier(this.initialState);

  @override
  AuthSessionState build() => initialState;
}

class _FakeApiClient extends ChurchApiClient {
  bool failWritesOffline = false;
  final List<Map<String, dynamic>> posted = [];
  final List<Map<String, dynamic>> patched = [];

  _FakeApiClient() : super(getIdToken: () async => 'test-token');

  Map<String, dynamic> _reportJson({bool submittedAttendance = false}) => {
    'activity': {
      'id': 'act-offline',
      'title': 'Offline Recovery Sunday Service',
      'branchId': SampleDemoData.accraBranchId,
      'timezone': 'Africa/Accra',
      'serviceDateLocal': '2026-11-15',
      'closingDateLocal': '2026-11-15',
      'localStartTime': '09:00',
      'localClosingTime': '14:00',
      'reportDeadlineAt': '2026-11-15T20:00:00.000Z',
      'scheduleStatus': 'published',
    },
    'report': {
      'activityInstanceId': 'act-offline',
      'branchId': SampleDemoData.accraBranchId,
      'attendanceSectionStatus': submittedAttendance
          ? 'awaiting_review'
          : 'draft',
      'ministrySectionStatus': 'draft',
      'financeSectionStatus': 'draft',
      'overallStatus': submittedAttendance ? 'in_progress' : 'draft',
      'confirmedZeroAttendance': false,
      'confirmedZeroFirstTimers': false,
      'confirmedZeroDecisions': false,
      'confirmedZeroOffering': false,
      'serviceNotes': 'Live server sync check',
    },
    'canonicalCounts': {
      'identifiedPresentCount': 42,
      'anonymousHeadcount': 8,
      'firstTimersCount': 2,
      'decisionsCount': 1,
      'invitationsCount': 3,
    },
    'linkedFirstTimers': const [
      {
        'careCaseId': 'case-48h',
        'personId': 'person-1',
        'deadlineAt': '2026-11-17T09:00:00.000Z',
        'status': 'open',
      },
    ],
    'financeConfidential': const {
      'restricted': true,
      'status': 'draft',
      'offeringEntries': [],
    },
    'permissions': const {
      'canEditAttendance': true,
      'canEditMinistry': true,
      'canEditFinance': false,
      'canReviewAttendanceAndMinistry': true,
      'canApproveFinance': false,
    },
    'history': const [],
    'reminders': const [],
  };

  @override
  Future<Map<String, dynamic>> getJson(
    String path, {
    String? tenantId,
    Map<String, String>? query,
  }) async {
    if (path.endsWith('/sunday-report')) {
      final hasSubmitted = posted.any(
        (p) =>
            p['path'] == path &&
            (p['body'] as Map?)?['action'] == 'submit_section',
      );
      return _reportJson(submittedAttendance: hasSubmitted);
    }
    if (path == '/activities') {
      return {
        'activities': SampleDemoData.buildTodayPayload()['upcomingActivities'],
      };
    }
    if (path == '/notifications') {
      return {
        'notifications': SampleDemoData.notifications()
            .map(
              (n) => {
                'id': n.id,
                'kind': n.kind,
                'title': n.title,
                'bodyPreview': n.bodyPreview,
                'deepLinkRoute': n.deepLinkRoute,
                'isRead': n.isRead,
                'createdAt': n.createdAt,
              },
            )
            .toList(),
      };
    }
    return const {};
  }

  @override
  Future<Map<String, dynamic>> postJson(
    String path, {
    String? tenantId,
    Map<String, dynamic>? body,
    String? idempotencyKey,
  }) async {
    if (failWritesOffline) {
      throw const ApiException(
        statusCode: 0,
        code: 'NETWORK_ERROR',
        message: 'Device offline',
        isNetworkError: true,
      );
    }
    posted.add({
      'path': path,
      'body': body,
      'idempotencyKey': idempotencyKey ?? body?['clientActionId'],
    });
    if (path.endsWith('/sunday-report')) {
      return _reportJson(submittedAttendance: true);
    }
    return {'ok': true};
  }

  @override
  Future<Map<String, dynamic>> patchJson(
    String path, {
    String? tenantId,
    Map<String, dynamic>? body,
  }) async {
    if (failWritesOffline) {
      throw const ApiException(
        statusCode: 0,
        code: 'NETWORK_ERROR',
        message: 'Device offline',
        isNetworkError: true,
      );
    }
    patched.add({'path': path, 'body': body});
    return {'ok': true};
  }
}

TenantContextModel _getSampleBaseContext(AppLocalDatabase db) {
  return SampleDemoData.tenantContext;
}

TenantContextModel _buildTenantContext(
  AppLocalDatabase db, {
  required bool isSeniorPastor,
  required String primaryRole,
  bool financeRead = false,
}) {
  final sample = _getSampleBaseContext(db);
  return TenantContextModel(
    tenantId: sample.tenantId,
    name: sample.name,
    slug: sample.slug,
    defaultCurrency: sample.defaultCurrency,
    defaultTimezone: sample.defaultTimezone,
    firstTimerHoursPolicy: sample.firstTimerHoursPolicy,
    requireTwoPersonFinanceApproval: sample.requireTwoPersonFinanceApproval,
    subscriptionPlanCode: sample.subscriptionPlanCode,
    isTenantOwner: isSeniorPastor,
    isPlatformAdmin: false,
    isSeniorPastor: isSeniorPastor,
    primaryRole: primaryRole,
    branches: sample.branches,
    authorizedBranchIds: const [SampleDemoData.accraBranchId],
    weeklyTemplates: sample.weeklyTemplates,
    staffDirectory: sample.staffDirectory,
    enabledModules: sample.enabledModules,
    capabilities: {
      ...sample.capabilities,
      'finance_read': financeRead,
      'finance_write': financeRead,
    },
    defaultReportReminderDelaysMinutes:
        sample.defaultReportReminderDelaysMinutes,
    defaultReportDeadlineMinutes: sample.defaultReportDeadlineMinutes,
    useActualClosingForReminders: sample.useActualClosingForReminders,
  );
}

void main() {
  group('ServiceScheduleHelper domain logic', () {
    test('calculates local reminder times from 12:00 Accra vs 14:00 New_York with DST', () {
      final accra12 = ServiceScheduleHelper.computePreview(
        timezone: 'Africa/Accra',
        serviceDate: '2026-11-15',
        startTime: '09:00',
        closingTime: '12:00',
        scheduleStatus: 'published',
      );
      expect(accra12.valid, isTrue);
      expect(accra12.canGenerateReminders, isTrue);
      expect(accra12.stages.length, 3);
      expect(accra12.stages[0].triggerAtLocal, contains('12:15'));
      expect(accra12.stages[1].triggerAtLocal, contains('14:00'));
      expect(accra12.stages[2].triggerAtLocal, contains('17:00'));
      expect(accra12.deadlineAtLocal, contains('18:00'));
      expect(accra12.stages[0].triggerAtUtc, '2026-11-15T12:15:00.000Z');

      final nyWinter = ServiceScheduleHelper.computePreview(
        timezone: 'America/New_York',
        serviceDate: '2026-11-15',
        startTime: '11:00',
        closingTime: '14:00',
        scheduleStatus: 'published',
      );
      expect(nyWinter.valid, isTrue);
      expect(nyWinter.stages[0].triggerAtLocal, contains('14:15'));
      // EST in Nov is UTC-5 -> 14:15 local == 19:15 UTC
      expect(nyWinter.stages[0].triggerAtUtc, '2026-11-15T19:15:00.000Z');

      final nySummer = ServiceScheduleHelper.computePreview(
        timezone: 'America/New_York',
        serviceDate: '2026-07-12',
        startTime: '11:00',
        closingTime: '14:00',
        scheduleStatus: 'published',
      );
      expect(nySummer.valid, isTrue);
      expect(nySummer.stages[0].triggerAtLocal, contains('14:15'));
      // EDT in July is UTC-4 -> 14:15 local == 18:15 UTC
      expect(nySummer.stages[0].triggerAtUtc, '2026-07-12T18:15:00.000Z');
    });

    test('validates overnight dates, rejects closing <= start, and suppresses draft reminders', () {
      final invalidOrder = ServiceScheduleHelper.computePreview(
        timezone: 'Africa/Accra',
        serviceDate: '2026-11-15',
        startTime: '14:00',
        closingTime: '12:00',
        scheduleStatus: 'published',
      );
      expect(invalidOrder.valid, isFalse);
      expect(invalidOrder.validationError, contains('after starting time'));

      final missingNextDay = ServiceScheduleHelper.computePreview(
        timezone: 'Africa/Accra',
        serviceDate: '2026-11-15',
        closingDate: '2026-11-15',
        startTime: '22:00',
        closingTime: '02:00',
        overnightEndsNextDay: true,
        scheduleStatus: 'published',
      );
      expect(missingNextDay.valid, isFalse);
      expect(missingNextDay.validationError, contains('next closing date'));

      final validOvernight = ServiceScheduleHelper.computePreview(
        timezone: 'Africa/Accra',
        serviceDate: '2026-11-15',
        closingDate: '2026-11-16',
        startTime: '22:00',
        closingTime: '02:00',
        overnightEndsNextDay: true,
        scheduleStatus: 'published',
      );
      expect(validOvernight.valid, isTrue);
      expect(validOvernight.stages[0].triggerAtUtc, '2026-11-16T02:15:00.000Z');
      expect(validOvernight.deadlineAtUtc, '2026-11-16T08:00:00.000Z');

      final draftNoTimes = ServiceScheduleHelper.computePreview(
        timezone: 'Europe/London',
        serviceDate: '2026-11-22',
        scheduleStatus: 'draft',
      );
      expect(draftNoTimes.valid, isTrue);
      expect(draftNoTimes.canGenerateReminders, isFalse);
    });
  });

  group('Service scheduling, recorder & report screens', () {
    testWidgets(
      'CreateActivityScreen leaves start/closing blank initially, validates overnight, and asks scope on recurring edit',
      (tester) async {
        final db = AppLocalDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final baseCtx = _getSampleBaseContext(db);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              localDatabaseProvider.overrideWithValue(db),
              apiClientProvider.overrideWithValue(
                createMockApiClientForTests(),
              ),
              authSessionProvider.overrideWith(
                () => _FixedAuthSessionNotifier(
                  AuthSessionState(
                    isAuthenticated: true,
                    uid: 'sample-user',
                    activeTenantId: baseCtx.tenantId,
                    selectedBranchId: SampleDemoData.kumasiBranchId,
                    tenantContext: baseCtx,
                  ),
                ),
              ),
            ],
            child: const MaterialApp(home: CreateActivityScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // Verify start/closing times are NOT pre-populated with 09:00 or 12:00
        final startField = tester.widget<TextField>(
          find.widgetWithText(TextField, 'Start Time (HH:MM)'),
        );
        final closingField = tester.widget<TextField>(
          find.widgetWithText(TextField, 'Closing Time (HH:MM)'),
        );
        expect(startField.controller?.text, isEmpty);
        expect(closingField.controller?.text, isEmpty);

        // Fill title & invalid closing before start -> validation error prevents save
        await tester.enterText(
          find.widgetWithText(TextField, 'Service / Activity Name *'),
          'New Harvest Service',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Start Time (HH:MM)'),
          '14:00',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Closing Time (HH:MM)'),
          '12:00',
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.textContaining('after starting time'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.textContaining('after starting time'), findsOneWidget);

        // Toggle overnight -> preview shows valid next-day reminder time (e.g. 02:00 closing -> 02:15)
        await tester.scrollUntilVisible(
          find.text('Overnight service (closes on next date)'),
          -200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.drag(find.byType(Scrollable).first, const Offset(0, 140));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Overnight service (closes on next date)'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.widgetWithText(TextField, 'Start Time (HH:MM)'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Start Time (HH:MM)'),
          '22:00',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Closing Time (HH:MM)'),
          '02:00',
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.textContaining('02:15'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.textContaining('02:15'), findsWidgets);

        // Now test recurring edit dialog ('single' vs 'this_and_future')
        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey('edit-recurring'),
            overrides: [
              localDatabaseProvider.overrideWithValue(db),
              apiClientProvider.overrideWithValue(
                createMockApiClientForTests(),
              ),
              authSessionProvider.overrideWith(
                () => _FixedAuthSessionNotifier(
                  AuthSessionState(
                    isAuthenticated: true,
                    uid: 'sample-user',
                    activeTenantId: baseCtx.tenantId,
                    selectedBranchId: SampleDemoData.accraBranchId,
                    tenantContext: baseCtx,
                  ),
                ),
              ),
            ],
            child: const MaterialApp(
              home: CreateActivityScreen(editActivityId: 'sample-act-1'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('Save Schedule Changes'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -100));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save Schedule Changes'));
        await tester.pumpAndSettle();

        expect(find.text('Apply Recurring Schedule Change'), findsOneWidget);
        expect(find.text('This occurrence only'), findsOneWidget);
        expect(find.text('This & future occurrences'), findsOneWidget);
      },
    );

    testWidgets(
      'BranchSettingsScreen restricts church-wide defaults to Senior Pastor while allowing Branch Pastor override',
      (tester) async {
        final db = AppLocalDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final seniorCtx = _buildTenantContext(
          db,
          isSeniorPastor: true,
          primaryRole: 'senior_pastor',
          financeRead: true,
        );
        final branchCtx = _buildTenantContext(
          db,
          isSeniorPastor: false,
          primaryRole: 'branch_pastor',
          financeRead: false,
        );

        // Senior Pastor view
        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey('senior-bs'),
            overrides: [
              localDatabaseProvider.overrideWithValue(db),
              apiClientProvider.overrideWithValue(
                createMockApiClientForTests(),
              ),
              authSessionProvider.overrideWith(
                () => _FixedAuthSessionNotifier(
                  AuthSessionState(
                    isAuthenticated: true,
                    uid: 'sample-user',
                    activeTenantId: seniorCtx.tenantId,
                    selectedBranchId: SampleDemoData.kumasiBranchId,
                    tenantContext: seniorCtx,
                  ),
                ),
              ),
            ],
            child: const MaterialApp(home: BranchSettingsScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Church-Wide Report Reminder Defaults'),
          findsOneWidget,
        );
        final seniorSaveChurchBtn = tester.widget<ElevatedButton>(
          find.widgetWithText(ElevatedButton, 'Save Church-Wide Defaults'),
        );
        expect(seniorSaveChurchBtn.onPressed, isNotNull);
        await tester.scrollUntilVisible(
          find.text('Service Recorder / Church Secretary'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          find.text('Service Recorder / Church Secretary'),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(
          find.text('Branch Service Times & Reminder Override'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          find.text('Branch Service Times & Reminder Override'),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(
          find.textContaining('14:15'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        // Kumasi defaults to 14:00 closing -> preview shows 14:15
        expect(find.textContaining('14:15'), findsWidgets);

        // Branch Pastor (non-senior) view
        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey('branch-bs'),
            overrides: [
              localDatabaseProvider.overrideWithValue(db),
              apiClientProvider.overrideWithValue(
                createMockApiClientForTests(),
              ),
              authSessionProvider.overrideWith(
                () => _FixedAuthSessionNotifier(
                  AuthSessionState(
                    isAuthenticated: true,
                    uid: 'sample-bp-kum',
                    activeTenantId: branchCtx.tenantId,
                    selectedBranchId: SampleDemoData.kumasiBranchId,
                    tenantContext: branchCtx,
                  ),
                ),
              ),
            ],
            child: const MaterialApp(home: BranchSettingsScreen()),
          ),
        );
        await tester.pumpAndSettle();

        final bpSaveChurchBtn = tester.widget<ElevatedButton>(
          find.widgetWithText(ElevatedButton, 'Save Church-Wide Defaults'),
        );
        expect(bpSaveChurchBtn.onPressed, isNull);
        await tester.scrollUntilVisible(
          find.widgetWithText(ElevatedButton, 'Appoint Service Recorder'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        final bpAppointRecorderBtn = tester.widget<ElevatedButton>(
          find.widgetWithText(ElevatedButton, 'Appoint Service Recorder'),
        );
        expect(bpAppointRecorderBtn.onPressed, isNull);
        await tester.scrollUntilVisible(
          find.widgetWithText(ElevatedButton, 'Save Branch Schedule Settings'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        final bpSaveBranchBtn = tester.widget<ElevatedButton>(
          find.widgetWithText(ElevatedButton, 'Save Branch Schedule Settings'),
        );
        expect(bpSaveBranchBtn.onPressed, isNotNull);
      },
    );

    testWidgets(
      'SundayReportAndVolunteersScreen enforces financial confidentiality vs finance role and offline pending-sync -> syncNow flow',
      (tester) async {
        final db = AppLocalDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final fakeApi = _FakeApiClient();

        final recCtx = _buildTenantContext(
          db,
          isSeniorPastor: false,
          primaryRole: 'service_recorder',
          financeRead: false,
        );
        final finCtx = _buildTenantContext(
          db,
          isSeniorPastor: false,
          primaryRole: 'finance_officer',
          financeRead: true,
        );
        final attCtx = _buildTenantContext(
          db,
          isSeniorPastor: false,
          primaryRole: 'attendance_volunteer',
        );

        // 1. Non-finance recorder in Sample Mode sees restricted finance masking
        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey('rec-rep'),
            overrides: [
              localDatabaseProvider.overrideWithValue(db),
              apiClientProvider.overrideWithValue(
                createMockApiClientForTests(restrictFinance: true),
              ),
              authSessionProvider.overrideWith(
                () => _FixedAuthSessionNotifier(
                  AuthSessionState(
                    isAuthenticated: true,
                    uid: 'sample-rec-1',
                    activeTenantId: recCtx.tenantId,
                    selectedBranchId: SampleDemoData.accraBranchId,
                    tenantContext: recCtx,
                  ),
                ),
              ),
            ],
            child: const MaterialApp(
              home: SundayReportAndVolunteersScreen(
                activityId: 'sample-act-1',
                initialSection: 'ministry',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Draft saving keeps attendance reminders active'),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(
          find.textContaining('48h Deadline:'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.textContaining('48h Deadline:'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.textContaining('Confirmed zero first-timers'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          find.textContaining('Confirmed zero first-timers'),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(
          find.textContaining('Confidential financial details hidden'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          find.textContaining('Confidential financial details hidden'),
          findsOneWidget,
        );
        expect(find.textContaining('12800'), findsNothing);

        // 2. Finance Officer / Senior Pastor sees exact offering amounts
        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey('fin-rep'),
            overrides: [
              localDatabaseProvider.overrideWithValue(db),
              apiClientProvider.overrideWithValue(
                createMockApiClientForTests(),
              ),
              authSessionProvider.overrideWith(
                () => _FixedAuthSessionNotifier(
                  AuthSessionState(
                    isAuthenticated: true,
                    uid: 'sample-fin-1',
                    activeTenantId: finCtx.tenantId,
                    selectedBranchId: SampleDemoData.accraBranchId,
                    tenantContext: finCtx,
                  ),
                ),
              ),
            ],
            child: const MaterialApp(
              home: SundayReportAndVolunteersScreen(activityId: 'sample-act-1'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('3. Offerings & Finance'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -150));
        await tester.pumpAndSettle();
        expect(find.textContaining('GHS 12800.00'), findsWidgets);

        // 3. Offline submission queues in Drift outbox, displays Pending Sync banner, then clears on syncNow()
        fakeApi.failWritesOffline = true;
        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey('off-rep'),
            overrides: [
              localDatabaseProvider.overrideWithValue(db),
              apiClientProvider.overrideWithValue(fakeApi),
              authSessionProvider.overrideWith(
                () => _FixedAuthSessionNotifier(
                  AuthSessionState(
                    isAuthenticated: true,
                    uid: 'user-att-1',
                    activeTenantId: attCtx.tenantId,
                    selectedBranchId: SampleDemoData.accraBranchId,
                    tenantContext: attCtx,
                  ),
                ),
              ),
            ],
            child: const MaterialApp(
              home: SundayReportAndVolunteersScreen(activityId: 'act-offline'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('Submit Attendance'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Submit Attendance'));
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.textContaining('Pending sync (1 offline action(s))'),
          -200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          find.textContaining('Pending sync (1 offline action(s))'),
          findsOneWidget,
        );
        expect(fakeApi.posted, isEmpty);

        // Reconnect & Sync Now
        fakeApi.failWritesOffline = false;
        await tester.scrollUntilVisible(
          find.text('Sync Now'),
          -150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.drag(find.byType(Scrollable).first, const Offset(0, 100));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Sync Now'));
        await tester.pumpAndSettle();

        expect(fakeApi.posted.length, 1);
        expect(
          fakeApi.posted.first['path'],
          '/activities/act-offline/sunday-report',
        );
        expect(fakeApi.posted.first['idempotencyKey'], isNotEmpty);
        expect(find.textContaining('Pending sync'), findsNothing);
      },
    );

    testWidgets(
      'NotificationsScreen reminder tap deep-links into exact /activities/:id/sunday-report?section=ministry and handles 320px 2x textScale + reduceMotion',
      (tester) async {
        final db = AppLocalDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final container = ProviderContainer(
          overrides: [
            localDatabaseProvider.overrideWithValue(db),
            apiClientProvider.overrideWithValue(createMockApiClientForTests()),
          ],
        );
        addTearDown(container.dispose);

        container
            .read(authSessionProvider.notifier)
            .setSessionForTesting(buildDefaultTestSession());
        container.read(appPreferencesProvider.notifier).setReduceMotion(true);

        await tester.binding.setSurfaceSize(const Size(320, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final router = container.read(appRouterProvider);
        router.go('/notifications');

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(2.0),
                disableAnimations: true,
              ),
              child: MaterialApp.router(routerConfig: router),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final ministryRem = find.textContaining('Ministry & Notes');
        await tester.scrollUntilVisible(
          ministryRem.first,
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -120));
        await tester.pumpAndSettle();
        expect(ministryRem, findsWidgets);
        await tester.tap(ministryRem.first);
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('2. Ministry, First-Timers & Decisions'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          find.text('2. Ministry, First-Timers & Decisions'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
