import 'dart:convert';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:church_manager/core/models/app_models.dart';
import 'package:church_manager/core/offline/local_database.dart';
import 'package:church_manager/core/providers/app_providers.dart';
import 'package:church_manager/core/services/api_client.dart';
import 'package:church_manager/features/activities/activities_screens.dart';
import 'package:church_manager/features/groups/groups_screens.dart';
import 'package:church_manager/features/people/people_screens.dart';
import 'package:church_manager/features/reports/oversight_screens.dart';
import 'fixtures/sample_demo_data.dart';
import 'fixtures/test_api_fixtures.dart';

class _TestAuthSessionNotifier extends AuthSessionNotifier {
  final AuthSessionState _initial;
  _TestAuthSessionNotifier(this._initial);
  @override
  AuthSessionState build() => _initial;
}

class _MockAttendanceApiClient extends ChurchApiClient {
  final List<Map<String, dynamic>> posted = [];
  bool triggerDuplicateOnNewPerson = false;
  bool mockUnauthorizedGroupAdd = true;

  _MockAttendanceApiClient() : super(getIdToken: () async => 'mock-token');

  @override
  Future<Map<String, dynamic>> getJson(
    String path, {
    String? tenantId,
    Map<String, String>? query,
  }) async {
    if (path.startsWith('/activities/') && path.endsWith('/sunday-report')) {
      return createMockApiClientForTests().getJson(path, tenantId: tenantId, query: query);
    }
    if (path.startsWith('/activities/')) {
      return SampleDemoData.buildSampleActivityDetail(path.split('/')[2]);
    }
    if (path == '/people') {
      return {
        'people': SampleDemoData.people().map((p) => {
              'id': p.id,
              'fullName': p.fullName,
              'phoneE164': p.phoneE164,
              'membershipStage': p.membershipStage,
            }).toList(),
      };
    }
    if (path.startsWith('/people/') && path.endsWith('/timeline')) {
      final pid = path.split('/')[2];
      return SampleDemoData.buildSamplePersonTimeline(pid);
    }
    if (path.startsWith('/people/')) {
      final pid = path.split('/')[2];
      final p = SampleDemoData.people().firstWhere(
        (x) => x.id == pid,
        orElse: () => SampleDemoData.people().first,
      );
      final tl = SampleDemoData.buildSamplePersonTimeline(p.id);
      return {
        'person': {
          'id': p.id,
          'fullName': p.fullName,
          'phoneE164': p.phoneE164,
          'membershipStage': p.membershipStage,
          'participationStatus': p.participationStatus,
        },
        'careCases': const [],
        'movements': const [],
        'groups': tl['groupHistory'],
      };
    }
    if (path == '/groups/membership-requests') {
      return {'requests': const []};
    }
    if (path == '/groups') {
      return {
        'groups': SampleDemoData.sampleGroups(),
      };
    }
    if (path == '/oversight/participation') {
      return SampleDemoData.buildSampleOversightData();
    }
    if (path == '/oversight/participation/export') {
      return {
        'format': 'csv',
        'fileName': 'oversight.csv',
        'mimeType': 'text/csv',
        'contentBase64': base64Encode(utf8.encode('Summary,Accra\n')),
      };
    }
    return const {};
  }

  @override
  Future<Map<String, dynamic>> postJson(
    String path, {
    String? tenantId,
    Map<String, dynamic>? body,
  }) async {
    posted.add({'path': path, 'body': body});
    if (path.endsWith('/attendees')) {
      final mode = body?['mode']?.toString();
      if (mode == 'new_person' && triggerDuplicateOnNewPerson) {
        return {
          'status': 'duplicate_review_required',
          'candidates': [
            {
              'id': 'sample-p-1',
              'fullName': 'Kofi Mensah',
              'phoneE164': '+233241234567',
              'membershipStage': 'first_timer',
            },
          ],
        };
      }
      final addToGroup = body?['addToGroup'] == true;
      return {
        'status': 'recorded',
        'person': {
          'id': body?['personId'] ?? 'new-person-1',
          'fullName': body?['fullName'] ?? 'Abena Osei',
          'phoneE164': '+233554443322',
          'membershipStage': mode == 'guest' ? 'guest' : 'regular_attendee',
        },
        'groupMembershipAction': addToGroup
            ? (mockUnauthorizedGroupAdd ? 'approval_requested' : 'added_directly')
            : 'none',
        'groupName': 'Sanctuary Choir',
      };
    }
    if (path == '/oversight/participation/export') {
      final fmt = body?['format']?.toString() ?? 'csv';
      return {
        'format': fmt,
        'fileName': 'oversight.$fmt',
        'mimeType': fmt == 'pdf' ? 'application/pdf' : 'text/csv',
        'contentBase64': base64Encode(utf8.encode('%PDF-sample')),
      };
    }
    return {'status': 'ok'};
  }
}

TenantContextModel _buildRoleContext(
  AppLocalDatabase db, {
  required String primaryRole,
  bool financeRead = false,
}) {
  final sample = SampleDemoData.tenantContext;
  return TenantContextModel(
    tenantId: sample.tenantId,
    name: sample.name,
    slug: sample.slug,
    defaultCurrency: sample.defaultCurrency,
    defaultTimezone: sample.defaultTimezone,
    firstTimerHoursPolicy: sample.firstTimerHoursPolicy,
    requireTwoPersonFinanceApproval: sample.requireTwoPersonFinanceApproval,
    subscriptionPlanCode: sample.subscriptionPlanCode,
    isTenantOwner: primaryRole == 'senior_pastor',
    isPlatformAdmin: false,
    isSeniorPastor: primaryRole == 'senior_pastor',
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
    defaultReportReminderDelaysMinutes: sample.defaultReportReminderDelaysMinutes,
    defaultReportDeadlineMinutes: sample.defaultReportDeadlineMinutes,
    useActualClosingForReminders: sample.useActualClosingForReminders,
  );
}

void main() {
  group('Unified All-Activity, Searchable Attendance & Tailored Report Policy', () {
    testWidgets('CreateActivityScreen exposes all activity types, multi-group chips, quiet hours & rehearsal policy', (tester) async {
      final db = AppLocalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final pastorCtx = _buildRoleContext(db, primaryRole: 'senior_pastor', financeRead: true);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localDatabaseProvider.overrideWithValue(db),
            apiClientProvider.overrideWithValue(_MockAttendanceApiClient()),
            authSessionProvider.overrideWith(() => _TestAuthSessionNotifier(
                  AuthSessionState(
                    isAuthenticated: true,
                    uid: 'sample-pastor',
                    activeTenantId: pastorCtx.tenantId,
                    selectedBranchId: SampleDemoData.accraBranchId,
                    tenantContext: pastorCtx,
                  ),
                )),
          ],
          child: const MaterialApp(home: CreateActivityScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Verify multi-group participation FilterChips render
      await tester.scrollUntilVisible(
        find.text('Sanctuary Choir'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Sanctuary Choir'), findsOneWidget);
      expect(find.text('Hospitality & Ushers Guild'), findsOneWidget);

      // Select Choir Rehearsal type & verify Treasurer field is omitted while Quiet-Hours policy shows
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('type-sunday_service')),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const ValueKey('type-sunday_service')));
      await tester.pumpAndSettle();
      expect(find.text('Choir Rehearsal'), findsWidgets);
      await tester.tap(find.text('Choir Rehearsal').last);
      await tester.pumpAndSettle();

      expect(find.text('Treasurer / Finance Officer'), findsNothing);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('lep-respect_quiet_hours')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byKey(const ValueKey('lep-respect_quiet_hours')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SundayReportAndVolunteersScreen tailors sections for choir_rehearsal vs sunday_service', (tester) async {
      final db = AppLocalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final pastorCtx = _buildRoleContext(db, primaryRole: 'senior_pastor', financeRead: true);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localDatabaseProvider.overrideWithValue(db),
            apiClientProvider.overrideWithValue(createMockApiClientForTests(restrictFinance: true)),
            authSessionProvider.overrideWith(() => _TestAuthSessionNotifier(
                  AuthSessionState(
                    isAuthenticated: true,
                    uid: 'sample-pastor',
                    activeTenantId: pastorCtx.tenantId,
                    selectedBranchId: SampleDemoData.kumasiBranchId,
                    tenantContext: pastorCtx,
                  ),
                )),
          ],
          child: const MaterialApp(
            home: SundayReportAndVolunteersScreen(activityId: 'sample-act-2'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Rehearsal must omit 3. Offerings & Finance and Decisions for Christ
      expect(find.textContaining('3. Offerings & Finance'), findsNothing);
      expect(find.textContaining('Decisions for Christ'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('2. Activity Summary & Notes'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('2. Activity Summary & Notes'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('AttendanceRegisterScreen searchable multi-select & Add Attendee duplicate + approval flow', (tester) async {
      final db = AppLocalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final mockApi = _MockAttendanceApiClient();
      final attCtx = _buildRoleContext(db, primaryRole: 'attendance_volunteer');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localDatabaseProvider.overrideWithValue(db),
            apiClientProvider.overrideWithValue(mockApi),
            authSessionProvider.overrideWith(() => _TestAuthSessionNotifier(
                  AuthSessionState(
                    isAuthenticated: true,
                    uid: 'att-user-1',
                    activeTenantId: attCtx.tenantId,
                    selectedBranchId: SampleDemoData.accraBranchId,
                    tenantContext: attCtx,
                  ),
                )),
          ],
          child: const MaterialApp(
            home: AttendanceRegisterScreen(activityId: 'sample-act-2'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Open searchable multi-select dropdown and search for Abena
      await tester.tap(find.byKey(const Key('attendance-multiselect-trigger')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('multiselect-search-field')), findsOneWidget);
      await tester.enterText(find.byKey(const Key('multiselect-search-field')), 'Abena');
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: find.byType(AlertDialog), matching: find.text('Abena Osei')),
        findsOneWidget,
      );
      await tester.tap(find.text('Select filtered (1)'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Present').last);
      await tester.pumpAndSettle();

      // 2. Open Add Attendee sheet -> test New Person duplicate check
      mockApi.triggerDuplicateOnNewPerson = true;
      await tester.tap(find.byKey(const Key('add-attendee-btn')));
      await tester.pumpAndSettle();
      expect(find.text('Add Attendee'), findsWidgets);

      await tester.tap(find.text('New Person'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'Full Name *'), 'Kofi Mensah');
      await tester.enterText(find.widgetWithText(TextField, 'Phone Number (optional)'), '0241234567');
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Save & Mark Present'),
        150,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Save & Mark Present'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Possible existing member match found'), findsOneWidget);

      // 3. Switch to Existing Member + toggle Add to group and mark present -> immediate attendance + pending approval notice
      mockApi.triggerDuplicateOnNewPerson = false;
      await tester.drag(find.byType(Scrollable).last, const Offset(0, 300));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Existing Member'));
      await tester.pumpAndSettle();
      final listTiles = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(ListTile),
      );
      if (listTiles.evaluate().isNotEmpty) {
        await tester.tap(listTiles.first);
        await tester.pumpAndSettle();
      }
      await tester.scrollUntilVisible(
        find.text('Add to group and mark present'),
        150,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Add to group and mark present'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Add to Group & Mark Present'),
        150,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Add to Group & Mark Present'));
      await tester.pumpAndSettle();

      expect(mockApi.posted.any((c) => c['path'] == '/activities/sample-act-2/attendees'), isTrue);
      expect(find.textContaining('approval request was sent'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Participation Oversight, Person Timeline & Responsive 320px/2x Text Scale', () {
    testWidgets('ParticipationOversightScreen renders tabs, disclosure, breakdown & exports cleanly at 375px and 320px 2x', (tester) async {
      final db = AppLocalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final pastorCtx = _buildRoleContext(db, primaryRole: 'senior_pastor', financeRead: true);

      await tester.binding.setSurfaceSize(const Size(320, 680));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localDatabaseProvider.overrideWithValue(db),
            apiClientProvider.overrideWithValue(_MockAttendanceApiClient()),
            authSessionProvider.overrideWith(() => _TestAuthSessionNotifier(
                  AuthSessionState(
                    isAuthenticated: true,
                    uid: 'sample-pastor',
                    activeTenantId: pastorCtx.tenantId,
                    tenantContext: pastorCtx,
                  ),
                )),
          ],
          child: const MediaQuery(
            data: MediaQueryData(
              size: Size(320, 680),
              textScaler: TextScaler.linear(2.0),
              disableAnimations: true,
            ),
            child: MaterialApp(home: ParticipationOversightScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Church-Wide Oversight'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Export PDF'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Export PDF'), findsOneWidget);
      expect(find.text('Export XLSX'), findsOneWidget);
      expect(find.text('Export CSV'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Activities'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Activities'), findsOneWidget);
      expect(find.text('Member Matrix'), findsOneWidget);
      expect(find.text('Absences'), findsOneWidget);
      expect(find.text('Leaders & Staff'), findsOneWidget);

      // Verify tab navigation works without overflow at 320px 2.0x text scale
      await tester.ensureVisible(find.text('Member Matrix'));
      await tester.tap(find.text('Member Matrix'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Absences'));
      await tester.tap(find.text('Absences'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Leaders & Staff'));
      await tester.tap(find.text('Leaders & Staff'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.textContaining('Brought Attended:'),
        200,
        scrollable: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ).last,
      );
      expect(find.textContaining('Brought Attended:'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('PersonDetailScreen and GroupMembershipRequestsScreen render cleanly on mobile', (tester) async {
      final db = AppLocalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final pastorCtx = _buildRoleContext(db, primaryRole: 'senior_pastor', financeRead: true);

      await tester.binding.setSurfaceSize(const Size(375, 812));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('person-timeline'),
          overrides: [
            localDatabaseProvider.overrideWithValue(db),
            apiClientProvider.overrideWithValue(_MockAttendanceApiClient()),
            authSessionProvider.overrideWith(() => _TestAuthSessionNotifier(
                  AuthSessionState(
                    isAuthenticated: true,
                    uid: 'sample-pastor',
                    activeTenantId: pastorCtx.tenantId,
                    tenantContext: pastorCtx,
                  ),
                )),
          ],
          child: const MaterialApp(home: PersonDetailScreen(personId: 'sample-p-1')),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Kofi Mensah'), findsWidgets);
      await tester.scrollUntilVisible(
        find.textContaining('Group Membership History'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('Group Membership History'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('Mobile Participation Timeline'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('Mobile Participation Timeline'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('group-reqs'),
          overrides: [
            localDatabaseProvider.overrideWithValue(db),
            apiClientProvider.overrideWithValue(_MockAttendanceApiClient()),
            authSessionProvider.overrideWith(() => _TestAuthSessionNotifier(
                  AuthSessionState(
                    isAuthenticated: true,
                    uid: 'sample-pastor',
                    activeTenantId: pastorCtx.tenantId,
                    tenantContext: pastorCtx,
                  ),
                )),
          ],
          child: const MaterialApp(home: GroupMembershipRequestsScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Group Membership Requests'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
