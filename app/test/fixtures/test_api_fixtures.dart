import 'dart:convert';

import 'package:church_manager/core/models/app_models.dart';
import 'package:church_manager/core/providers/app_providers.dart';
import 'package:church_manager/core/services/api_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'sample_demo_data.dart';
import 'test_accounts.dart';

http.Response _jsonResponse(Object body) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  200,
  headers: const {'content-type': 'application/json; charset=utf-8'},
);

AuthSessionState buildTestAccountSession(TestAccountSpec account) {
  return AuthSessionState(
    isAuthenticated: true,
    uid: account.uid,
    email: account.email,
    displayName: account.displayName,
    activeTenantId: SampleDemoData.sampleTenantId,
    tenantContext: buildTenantContextForTestAccount(account),
    selectedBranchId: account.defaultBranchId,
    selectedGroupId: account.defaultGroupId,
    dailyChecklistComplete: true,
    workspaces: [
      WorkspaceMembership(
        tenantId: SampleDemoData.sampleTenantId,
        tenantName: 'Grace Covenant Chapel',
        slug: 'grace-covenant-chapel',
        defaultCurrency: 'GHS',
        defaultTimezone: 'Africa/Accra',
        isTenantOwner: account.isTenantOwner,
        roles: [account.roleCode],
      ),
    ],
  );
}

AuthSessionState buildDefaultTestSession() =>
    buildTestAccountSession(kTestAccounts.first);

ChurchApiClient createMockApiClientForTests({
  String? roleCode,
  String? branchId,
  bool restrictFinance = false,
}) {
  return ChurchApiClient(
    baseUrlOverride: '',
    getIdToken: () async => 'test-token',
    httpClient: MockClient((req) async {
      final path = req.url.path;
      final effectiveBranch = req.url.queryParameters['branchId'] ?? branchId;
      if (path == '/today') {
        return _jsonResponse(
          SampleDemoData.buildTodayPayload(
            branchId: effectiveBranch,
            roleCode: roleCode,
          ),
        );
      }
      if (path == '/activities') {
        return _jsonResponse({
          'activities': SampleDemoData.buildTodayPayload(
            branchId: effectiveBranch,
          )['upcomingActivities'],
        });
      }
      if (path.startsWith('/activities/') && path.endsWith('/sunday-report')) {
        final actId = path.split('/')[2];
        final rep = SampleDemoData.buildSampleSundayReport(
          actId,
          restrictFinance: restrictFinance,
        );
        return _jsonResponse({
          'activity': {
            'id': rep.activityId,
            'activityType': rep.activityType,
            'title': rep.title,
            'branchId': rep.branchId,
            'timezone': rep.timezone,
            'serviceDateLocal': rep.serviceDateLocal,
            'closingDateLocal': rep.closingDateLocal,
            'localStartTime': rep.localStartTime,
            'localClosingTime': rep.localClosingTime,
            'reportDeadlineAt': rep.reportDeadlineAt,
            'scheduleStatus': rep.scheduleStatus,
            'cancelledAt': rep.cancelledAt,
            'actualStartsAt': rep.actualStartsAt,
            'actualClosingAt': rep.actualClosingAt,
          },
          'report': {
            'activityInstanceId': rep.activityId,
            'branchId': rep.branchId,
            'attendanceSectionStatus': rep.attendanceSectionStatus,
            'ministrySectionStatus': rep.ministrySectionStatus,
            'financeSectionStatus': rep.financeSectionStatus,
            'overallStatus': rep.overallStatus,
            'anonymousHeadcount': rep.anonymousHeadcount,
            'serviceNotes': rep.serviceNotes,
            'confirmedZeroAttendance': rep.confirmedZeroAttendance,
            'confirmedZeroFirstTimers': rep.confirmedZeroFirstTimers,
            'confirmedZeroDecisions': rep.confirmedZeroDecisions,
            'confirmedZeroOffering': rep.confirmedZeroOffering,
          },
          'canonicalCounts': {
            'identifiedPresentCount': rep.identifiedPresentCount,
            'anonymousHeadcount': rep.anonymousHeadcount,
            'firstTimersCount': rep.firstTimersCount,
            'decisionsCount': rep.decisionsCount,
            'invitationsCount': rep.invitationsCount,
          },
          'linkedFirstTimers': rep.linkedFirstTimers
              .map(
                (ft) => {
                  'careCaseId': ft.careCaseId,
                  'personId': ft.personId,
                  'deadlineAt': ft.deadlineAt,
                  'status': ft.status,
                },
              )
              .toList(),
          'financeConfidential': {
            'restricted': rep.financeConfidential.restricted,
            'status': rep.financeConfidential.status,
            'offeringTotalMinor': rep.financeConfidential.offeringTotalMinor,
            'offeringCurrency': rep.financeConfidential.offeringCurrency,
            'offeringEntries': rep.financeConfidential.offeringEntries
                .map(
                  (e) => {
                    'id': e.id,
                    'currency': e.currency,
                    'amountMinor': e.amountMinor,
                    'description': e.description,
                    'status': e.status,
                  },
                )
                .toList(),
          },
          'permissions': {
            'canEditAttendance': rep.permissions.canEditAttendance,
            'canEditMinistry': rep.permissions.canEditMinistry,
            'canEditFinance': rep.permissions.canEditFinance,
            'canReviewAttendanceAndMinistry':
                rep.permissions.canReviewAttendanceAndMinistry,
            'canApproveFinance': rep.permissions.canApproveFinance,
          },
          'reportPolicy': {
            'activityType': rep.reportPolicy.activityType,
            'applicableSections': rep.reportPolicy.applicableSections,
            'requireAttendance': rep.reportPolicy.requireAttendance,
            'requireMinistryNotes': rep.reportPolicy.requireMinistryNotes,
            'includeFirstTimers': rep.reportPolicy.includeFirstTimers,
            'includeDecisionsForChrist':
                rep.reportPolicy.includeDecisionsForChrist,
            'includeOfferings': rep.reportPolicy.includeOfferings,
            'includeOutreachSummary': rep.reportPolicy.includeOutreachSummary,
          },
          'reminders': rep.reminders
              .map(
                (r) => {
                  'id': r.id,
                  'section': r.section,
                  'stageKey': r.stageKey,
                  'kind': r.kind,
                  'targetUid': r.targetUid,
                  'scheduledForUtc': r.scheduledForUtc,
                  'status': r.status,
                  'sentAt': r.sentAt,
                },
              )
              .toList(),
        });
      }
      if (path.startsWith('/activities/') && path.split('/').length == 3) {
        final actId = path.split('/')[2];
        return _jsonResponse(SampleDemoData.buildSampleActivityDetail(actId));
      }
      if (path == '/people') {
        return _jsonResponse({
          'people': SampleDemoData.people()
              .map(
                (p) => {
                  'id': p.id,
                  'primaryBranchId': p.primaryBranchId,
                  'fullName': p.fullName,
                  'phoneE164': p.phoneE164,
                  'email': p.email,
                  'membershipStage': p.membershipStage,
                  'participationStatus': p.participationStatus,
                },
              )
              .toList(),
        });
      }
      if (path == '/groups') {
        return _jsonResponse({'groups': SampleDemoData.sampleGroups()});
      }
      if (path == '/care') {
        return _jsonResponse({
          'cases': SampleDemoData.buildTodayPayload(
            branchId: effectiveBranch,
          )['urgentCareQueue'],
        });
      }
      if (path == '/oversight/participation') {
        return _jsonResponse(SampleDemoData.buildSampleOversightData());
      }
      if (path == '/notifications') {
        return _jsonResponse({
          'notifications': SampleDemoData.notifications()
              .map(
                (n) => {
                  'id': n.id,
                  'title': n.title,
                  'bodyPreview': n.bodyPreview,
                  'kind': n.kind,
                  'deepLinkRoute': n.deepLinkRoute,
                  'isRead': n.isRead,
                  'createdAt': n.createdAt,
                },
              )
              .toList(),
        });
      }
      if (path == '/finance/overview') {
        return _jsonResponse({
          'currencyTotals': const [],
          'pendingApprovalCount': 0,
          'entries': const [],
          'funds': const [],
        });
      }
      if (path == '/today/todos/toggle') {
        return _jsonResponse({'ok': true});
      }
      return _jsonResponse({'ok': true});
    }),
  );
}
