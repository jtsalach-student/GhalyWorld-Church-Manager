import 'package:church_manager/core/models/app_models.dart';

/// Strictly isolated sample data for public `L02` "Try Sample Workspace" preview.
/// Never mixed with live tenant records and never returned as an error fallback.
abstract final class SampleDemoData {
  static const String sampleTenantId = '00000000-0000-4000-8000-000000000001';
  static const String accraBranchId = '00000000-0000-4000-8000-000000000101';
  static const String kumasiBranchId = '00000000-0000-4000-8000-000000000102';

  static const List<StaffMemberModel> sampleStaff = [
    StaffMemberModel(
      uid: 'sample-user',
      displayName: 'Pastor Demo (Senior Pastor)',
      email: 'demo@ghalyworld.sample',
      personId: 'sample-p-3',
      roles: ['senior_pastor'],
    ),
    StaffMemberModel(
      uid: 'sample-bp-kum',
      displayName: 'Ps. Nana Boateng (Branch Pastor)',
      email: 'kumasi@ghalyworld.sample',
      roles: ['branch_pastor'],
    ),
    StaffMemberModel(
      uid: 'sample-rec-1',
      displayName: 'Hannah Owusu (Service Recorder)',
      email: 'hannah@ghalyworld.sample',
      roles: ['service_recorder'],
    ),
    StaffMemberModel(
      uid: 'sample-rec-act',
      displayName: 'David Mensah (Acting Recorder)',
      email: 'david@ghalyworld.sample',
      roles: ['service_recorder'],
    ),
    StaffMemberModel(
      uid: 'sample-att-1',
      displayName: 'Grace Appiah (Attendance Team)',
      email: 'grace@ghalyworld.sample',
      roles: ['attendance_volunteer'],
    ),
    StaffMemberModel(
      uid: 'sample-fin-1',
      displayName: 'Deacon Kwame (Finance Officer)',
      email: 'finance@ghalyworld.sample',
      roles: ['finance_officer'],
    ),
  ];

  static final TenantContextModel tenantContext = TenantContextModel(
    tenantId: sampleTenantId,
    name: 'Grace Covenant Chapel',
    slug: 'grace-covenant-chapel',
    defaultCurrency: 'GHS',
    defaultTimezone: 'Africa/Accra',
    firstTimerHoursPolicy: 48,
    requireTwoPersonFinanceApproval: true,
    subscriptionPlanCode: 'sample_preview',
    isTenantOwner: true,
    isPlatformAdmin: false,
    isSeniorPastor: true,
    primaryRole: 'senior_pastor',
    authorizedBranchIds: const [accraBranchId, kumasiBranchId],
    defaultReportReminderDelaysMinutes: const [15, 120, 300],
    defaultReportDeadlineMinutes: 360,
    useActualClosingForReminders: false,
    staffDirectory: sampleStaff,
    branches: const [
      BranchModel(
        id: accraBranchId,
        name: 'Accra Central',
        code: 'ACC',
        timezone: 'Africa/Accra',
        currency: 'GHS',
        address: 'Ring Road Central, Accra',
        isPrimary: true,
        defaultServiceRecorderUid: 'sample-rec-1',
        actingServiceRecorderUid: 'sample-rec-act',
        defaultReportReminderDelaysMinutes: [15, 120, 300],
        defaultReportDeadlineMinutes: 360,
        useActualClosingForReminders: false,
      ),
      BranchModel(
        id: kumasiBranchId,
        name: 'Kumasi Branch',
        code: 'KUM',
        timezone: 'Africa/Accra',
        currency: 'GHS',
        address: 'Ahodwo, Kumasi',
        isPrimary: false,
        defaultServiceRecorderUid: 'sample-rec-act',
        defaultReportReminderDelaysMinutes: [15, 120, 300],
        defaultReportDeadlineMinutes: 360,
        useActualClosingForReminders: false,
      ),
    ],
    weeklyTemplates: const [
      WeeklyTemplateModel(
        id: 'sample-tpl-sun',
        branchId: accraBranchId,
        activityType: 'sunday_service',
        title: 'Sunday Service',
        weekday: 'sunday',
        localStartTime: '09:00',
        localClosingTime: '12:00',
        defaultTimezone: 'Africa/Accra',
        reportReminderDelaysMinutes: [15, 120, 300],
        reportDeadlineMinutes: 360,
        requiresServiceReport: true,
      ),
      WeeklyTemplateModel(
        id: 'sample-tpl-kum',
        branchId: kumasiBranchId,
        activityType: 'sunday_service',
        title: 'Sunday Second Service',
        weekday: 'sunday',
        localStartTime: '11:30',
        localClosingTime: '14:00',
        defaultTimezone: 'Africa/Accra',
        reportReminderDelaysMinutes: [15, 120, 300],
        reportDeadlineMinutes: 360,
        requiresServiceReport: true,
      ),
    ],
    enabledModules: const {
      'child_checkin': true,
      'discipleship': true,
      'welfare': true,
      'assets': true,
      'custom_forms': true,
      'sermon_media': true,
      'live_broadcast': false,
    },
    capabilities: const {
      'isSeniorPastor': true,
      'canViewChurchWide': true,
      'canManageBranches': true,
      'canAppointLeaders': true,
      'canConfigureChurchDefaults': true,
      'canManageSupportGrants': true,
      'canViewSupportGrants': true,
      'canViewPeopleDirectory': true,
      'canManagePeopleDirectory': true,
      'canImportDuplicates': true,
      'canRegisterFirstTimer': true,
      'canViewCareQueue': true,
      'canViewConfidentialCareNotes': true,
      'canAccessRestrictedCareNotes': true,
      'canViewDecisionsHistory': true,
      'canManageActivities': true,
      'canTakeAttendance': true,
      'canManageGroups': true,
      'canCoordinateServiceReport': true,
      'canViewServiceReportFinanceStatus': true,
      'canViewOversight': true,
      'canViewOperationalReports': true,
      'canExportReports': true,
      'canAccessFinance': true,
      'canApproveFinance': true,
      'canBroadcastAllChurch': true,
      'canBroadcastBranch': true,
      'canBroadcastGroup': true,
      'canPublishSermons': true,
      'canViewSermons': true,
    },
  );

  static bool isTestTenant(String? tenantId) =>
      tenantId == null || tenantId == sampleTenantId;

  /// Builds a clean, zeroed-out Today payload for a newly set up church workspace
  /// (with no test branches, no test people, no test care cases, and 0 metrics).
  static Map<String, dynamic> buildCleanChurchTodayPayload({
    required TenantContextModel ctx,
    String? branchId,
    String? leaderName,
  }) {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final activeRole = ctx.primaryRole;
    final isOversightRole =
        activeRole == 'senior_pastor' || activeRole == 'branch_pastor';
    final currency = ctx.defaultCurrency;
    final pastorName = (leaderName != null && leaderName.trim().isNotEmpty)
        ? leaderName.trim()
        : (ctx.staffDirectory.isNotEmpty
              ? ctx.staffDirectory.first.displayName
              : 'Senior Pastor');
    final branches = ctx.branches;
    final selectedBranch = branchId != null && branchId.isNotEmpty
        ? branches.where((b) => b.id == branchId).firstOrNull
        : null;
    final scopeLabel = selectedBranch?.name ?? 'Whole Church';
    final visibleBranches = selectedBranch != null
        ? [selectedBranch]
        : branches;

    final zeroPoints = const [
      {'label': 'Wk 1', 'value': 0},
      {'label': 'Wk 2', 'value': 0},
      {'label': 'Wk 3', 'value': 0},
      {'label': 'Wk 4', 'value': 0},
    ];

    final branchComparison = [
      for (final b in visibleBranches)
        {
          'branchId': b.id,
          'branchName': b.name,
          'branchCode': b.code,
          'responsiblePastorName': pastorName,
          'attendanceCurrent': 0,
          'attendancePrevious': 0,
          'attendanceDeltaPercent': 0.0,
          'sundayAttendanceAvg': 0,
          'midweekAttendanceAvg': 0,
          'firstTimersCount': 0,
          'returnVisitsCount': 0,
          'confirmedAbsencesCount': 0,
          'followUpDueCount': 0,
          'followUpOverdueCount': 0,
          'workAssignedCount': 0,
          'workCompletedCount': 0,
          'workOverdueCount': 0,
          'reportStatus': 'Complete',
          'expectedReportsCount': 0,
          'submittedReportsCount': 0,
          'financePostedIncomeMinor': '0',
          'financePendingIncomeMinor': '0',
          'sundayOfferingsMinor': '0',
          'midweekOfferingsMinor': '0',
          'specialOfferingsMinor': '0',
          'currency': b.currency,
          'dataFreshnessUtc': nowIso,
          'statusSummary':
              'Workspace ready — no activities or follow-ups recorded yet',
        },
    ];

    return {
      'tenantName': ctx.name,
      'branchTimezone': ctx.defaultTimezone,
      'dataAsOfUtc': nowIso,
      'unreadNotificationsCount': 0,
      'canApproveFinance': ctx.can('canAccessFinance'),
      'assignedServiceTasks': const <Map<String, dynamic>>[],
      'serviceReportOversight': const <Map<String, dynamic>>[],
      'urgentCareQueue': const <Map<String, dynamic>>[],
      'upcomingActivities': const <Map<String, dynamic>>[],
      'metrics': {
        'workCompleted': {
          'metricId': 'work_completed_on_time',
          'displayName': 'Work completed on time',
          'numerator': 0,
          'denominator': 0,
          'percentage': 100.0,
          'displaySummary': 'No tasks due yet',
          'completenessStatus': 'complete',
          'incompleteReasons': const [],
          'disclosures': {'stillDue': 0, 'completedLate': 0, 'unassigned': 0},
          'dataAsOfUtc': nowIso,
          'branchTimezone': ctx.defaultTimezone,
          'drilldownRoute': '/care',
        },
        'firstTimer48h': {
          'metricId': 'first_timer_48h_compliance',
          'displayName': '48-hour first-timer follow-up',
          'numerator': 0,
          'denominator': 0,
          'percentage': 100.0,
          'displaySummary': 'No first-timer follow-ups pending',
          'completenessStatus': 'complete',
          'incompleteReasons': const [],
          'disclosures': {'visitsCompleted': 0, 'approvedVisitExceptions': 0},
          'dataAsOfUtc': nowIso,
          'branchTimezone': ctx.defaultTimezone,
          'drilldownRoute': '/care',
        },
        'uniqueAttendance': {
          'metricId': 'unique_attendance',
          'displayName': 'Unique identified attendees',
          'numerator': 0,
          'displaySummary': '0 attendees recorded yet',
          'completenessStatus': 'complete',
          'incompleteReasons': const [],
          'disclosures': {'anonymousHeadcountTotal': 0},
          'dataAsOfUtc': nowIso,
          'branchTimezone': ctx.defaultTimezone,
          'drilldownRoute': '/activities',
        },
        'financeSummary': {
          'metricId': 'finance_summary',
          'displayName': 'Posted income, spending & net movement',
          'numerator': 0,
          'displaySummary':
              'Net $currency 0.00 (Income $currency 0.00 · Expense $currency 0.00)',
          'completenessStatus': 'complete',
          'incompleteReasons': const [],
          'disclosures': {
            'byCurrency': [
              {
                'currency': currency,
                'externalIncomePostedMinor': '0',
                'externalExpensePostedMinor': '0',
                'netPostedMinor': '0',
                'draftPendingIncomeMinor': '0',
                'eliminatedInterBranchTransferMinor': '0',
              },
            ],
          },
          'dataAsOfUtc': nowIso,
          'branchTimezone': ctx.defaultTimezone,
          'drilldownRoute': '/finance',
        },
      },
      'pastoralOversight': isOversightRole
          ? {
              'overview': {
                'churchName': ctx.name,
                'scopeLabel': scopeLabel,
                'reportingPeriod': 'Last 30 days',
                'dataAsOfUtc': nowIso,
                'reportingCompleteness': {
                  'reportedCount': 0,
                  'expectedCount': 0,
                  'percent': 100.0,
                  'statusLabel': 'Complete',
                },
                'attendance': {
                  'uniqueIdentifiedAttendees': 0,
                  'repeatAttendances': 0,
                  'anonymousHeadcount': 0,
                  'previousUniqueAttendees': 0,
                  'comparableDeltaPercent': 0.0,
                },
                'attendanceSeries': {
                  'sunday_service': {
                    'label': 'Sunday Service',
                    'unitLabel': 'avg Sunday attendance',
                    'average': 0,
                    'deltaPercent': 0.0,
                    'points': zeroPoints,
                  },
                  'midweek_service': {
                    'label': 'Midweek Services',
                    'unitLabel': 'avg midweek attendance',
                    'average': 0,
                    'deltaPercent': 0.0,
                    'points': zeroPoints,
                  },
                  'special_service': {
                    'label': 'Special Services',
                    'unitLabel': 'avg special service',
                    'average': 0,
                    'deltaPercent': 0.0,
                    'points': zeroPoints,
                  },
                  'total_weekly': {
                    'label': 'Total Weekly (Sunday + Midweek)',
                    'unitLabel': 'avg combined weekly',
                    'average': 0,
                    'deltaPercent': 0.0,
                    'points': zeroPoints,
                  },
                  'prayer_meeting': {
                    'label': 'Prayer Meeting',
                    'unitLabel': 'avg prayer attendance',
                    'average': 0,
                    'deltaPercent': 0.0,
                    'points': zeroPoints,
                  },
                  'outreach': {
                    'label': 'Outreach',
                    'unitLabel': 'avg outreach attendance',
                    'average': 0,
                    'deltaPercent': 0.0,
                    'points': zeroPoints,
                  },
                  'rehearsals': {
                    'label': 'Rehearsals',
                    'unitLabel': 'avg rehearsal attendance',
                    'average': 0,
                    'deltaPercent': 0.0,
                    'points': zeroPoints,
                  },
                },
                'firstTimers': {
                  'firstTimersCount': 0,
                  'returnVisitsCount': 0,
                  'approaching48hCount': 0,
                  'overdueCount': 0,
                  'unassignedCount': 0,
                  'completedOnTimeCount': 0,
                },
                'newConverts': {
                  'totalCount': 0,
                  'foundationClassPercent': 0,
                  'baptismReadyPercent': 0,
                  'mentorAssignedPercent': 0,
                },
                'retention': {
                  'overallPercent': 0,
                  'uniqueAttendancePercent': 0,
                  'firstTimerPercent': 0,
                  'newConvertPercent': 0,
                  'regularMembersPercent': 0,
                },
                'absences': {
                  'confirmedCount': 0,
                  'excusedCount': 0,
                  'unreportedActivitiesCount': 0,
                },
                'work': {
                  'assignedCount': 0,
                  'completedOnTimeCount': 0,
                  'overdueCount': 0,
                  'blockedCount': 0,
                },
                'financeByCurrency': [
                  {
                    'currency': currency,
                    'externalIncomePostedMinor': '0',
                    'externalExpensePostedMinor': '0',
                    'draftPendingIncomeMinor': '0',
                  },
                ],
                'offeringSeries': {
                  'sunday_offerings': {
                    'label': 'Sunday Offerings',
                    'unitLabel': 'Sunday offerings in the last 4 weeks',
                    'currency': currency,
                    'totalMinor': '0',
                    'averageMinor': '0',
                    'deltaPercent': 0.0,
                    'points': zeroPoints,
                  },
                  'midweek_offerings': {
                    'label': 'Midweek Offerings',
                    'unitLabel': 'Midweek offerings in the last 4 weeks',
                    'currency': currency,
                    'totalMinor': '0',
                    'averageMinor': '0',
                    'deltaPercent': 0.0,
                    'points': zeroPoints,
                  },
                  'weekly_offerings': {
                    'label': 'Weekly Offerings',
                    'unitLabel': 'Weekly offerings in the last 4 weeks',
                    'currency': currency,
                    'totalMinor': '0',
                    'averageMinor': '0',
                    'deltaPercent': 0.0,
                    'points': zeroPoints,
                  },
                  'special_offerings': {
                    'label': 'Special Services Offerings',
                    'unitLabel':
                        'Special services offerings in the last 4 weeks',
                    'currency': currency,
                    'totalMinor': '0',
                    'averageMinor': '0',
                    'deltaPercent': 0.0,
                    'points': zeroPoints,
                  },
                  'total_offerings': {
                    'label': 'All Offerings (Total)',
                    'unitLabel':
                        'All-branches total offerings in the last 4 weeks',
                    'currency': currency,
                    'totalMinor': '0',
                    'averageMinor': '0',
                    'deltaPercent': 0.0,
                    'points': zeroPoints,
                  },
                },
              },
              'branchComparison': branchComparison,
              'membersNeedingCare': const <Map<String, dynamic>>[],
              'analyticalDiagnostics': const <Map<String, dynamic>>[],
              'workerAccountability': [
                for (final s in ctx.staffDirectory)
                  {
                    'uid': s.uid,
                    'displayName': s.displayName,
                    'roles': s.roles,
                    'scopeSummary': branches.isNotEmpty
                        ? branches.first.name
                        : 'Whole Church',
                    'assignedCount': 0,
                    'completedCount': 0,
                    'awaitingReviewCount': 0,
                    'blockedCount': 0,
                    'overdueCount': 0,
                    'latestCompletionAt': null,
                    'statusLabel': 'No assignment',
                    'outreachAndFollowUpSummary':
                        'No follow-up cases assigned yet',
                  },
              ],
              'recommendations': const <Map<String, dynamic>>[],
            }
          : null,
      'roleDashboard': {
        'actorSummary': {
          'primaryRole': activeRole,
          'allRoles': [activeRole],
          'scopeLabel': scopeLabel,
          'reportingPeriod': 'Last 30 days',
          'dataAsOfUtc': nowIso,
        },
        'primaryFocus': {
          'kind': 'scheduled',
          'title': '${ctx.name} Workspace Ready',
          'subtitle': 'Add members, schedule your first service, or invite church leaders.',
          'statusLabel': 'READY',
          'actionLabel': 'Schedule Activity',
          'deepLinkRoute': '/activities',
        },
        'needsAttention': const [],
        'totalAttentionCount': 0,
        'viewAllRoute': '/activities',
        'performance': {
          'title': 'Church-Wide Progress',
          'assignedCount': 0,
          'completedOnTimeCount': 0,
          'overdueCount': 0,
          'blockedCount': 0,
          'awaitingReviewCount': 0,
          'statusLabel': 'No assignment',
          'summaryLine': 'No tasks assigned yet.',
        },
        'suggestions': const [],
        'upcomingAndTools': const [],
      },
    };
  }

  static Map<String, dynamic> buildCleanOversightData(TenantContextModel? ctx) {
    final branches = ctx?.branches ?? const <BranchModel>[];
    final staff = ctx?.staffDirectory ?? const <StaffMemberModel>[];
    return {
      'scopeMode': 'church_wide',
      'periodStart': '2026-11-01T00:00:00.000Z',
      'periodEnd': '2026-11-30T23:59:59.999Z',
      'summaryTotals': const {
        'heldActivitiesCount': 0,
        'finalizedHeldActivitiesCount': 0,
        'unfinalizedHeldActivitiesCount': 0,
        'cancelledCount': 0,
        'notHeldCount': 0,
        'expectedSlotsTotal': 0,
        'identifiedPresentTotal': 0,
        'uniqueAttendeesTotal': 0,
        'confirmedAbsentTotal': 0,
        'excusedTotal': 0,
        'unknownMarksTotal': 0,
        'guestAttendanceTotal': 0,
        'anonymousHeadcountTotal': 0,
        'confirmedAttendanceRatePercent': 0.0,
        'careTasksCompletedTotal': 0,
        'careTasksDueTotal': 0,
        'careTasksUnassignedCount': 0,
        'peopleBroughtAttendedTotal': 0,
      },
      'disclosures': const {
        'notes': <String>[],
        'hasUnfinalizedActivities': false,
        'hasCancelledOrNotHeldExcluded': false,
      },
      'activitySummaries': const [],
      'matrixColumns': const [],
      'memberMatrix': const [],
      'repeatedConfirmedAbsences': const [],
      'zeroAttendanceInPeriod': const [],
      'noAttendanceSinceJoining': const [],
      'staffResponsibility': [
        for (final s in staff)
          {
            'uid': s.uid,
            'displayName': s.displayName,
            'roles': s.roles,
            'careTasksCompletedTotal': 0,
            'careTasksDueTotal': 0,
            'careTasksOverdue': 0,
            'dutiesSummary': 'Workspace owner',
            'activitiesLedCount': 0,
            'reportSectionsSubmitted': 0,
            'reportSectionsPending': 0,
            'peopleBroughtAttendedCount': 0,
            'peopleBroughtDetails': const [],
          },
      ],
      'filterOptions': {
        'branches': [
          for (final b in branches)
            {'id': b.id, 'name': b.name, 'timezone': b.timezone},
        ],
        'groups': const [],
        'leaders': [
          for (final s in staff)
            {'uid': s.uid, 'displayName': s.displayName, 'roles': s.roles},
        ],
        'people': const [],
      },
    };
  }

  static Map<String, dynamic> buildTodayPayload({
    String? branchId,
    String? roleCode,
    String? churchName,
    String? primaryBranchName,
    String? primaryBranchCode,
    String? leaderName,
    String? currency,
  }) {
    final activeRole = roleCode ?? 'senior_pastor';
    final isOversightRole =
        activeRole == 'senior_pastor' || activeRole == 'branch_pastor';
    final effectiveBranchId = activeRole == 'branch_pastor'
        ? accraBranchId
        : branchId;
    final branchFiltered =
        effectiveBranchId != null && effectiveBranchId.isNotEmpty;
    final isKumasi = effectiveBranchId == kumasiBranchId;
    return {
      'tenantName': churchName ?? tenantContext.name,
      'branchTimezone': 'Africa/Accra',
      'dataAsOfUtc': DateTime.now().toUtc().toIso8601String(),
      'unreadNotificationsCount': 3,
      'canApproveFinance': true,
      'assignedServiceTasks': [
        {
          'activityInstanceId': 'sample-act-1',
          'title': 'Sunday First Service (12:00 Close)',
          'branchId': accraBranchId,
          'section': 'ministry',
          'sectionStatus': 'draft',
          'timezone': 'Africa/Accra',
          'reportDeadlineAt': '2026-11-15T18:00:00.000Z',
          'overdue': false,
          'deepLink': '/activities/sample-act-1/sunday-report?section=ministry',
        },
        {
          'activityInstanceId': 'sample-act-3',
          'title': 'Kumasi Second Service (14:00 Close)',
          'branchId': kumasiBranchId,
          'section': 'attendance',
          'sectionStatus': 'returned_for_correction',
          'timezone': 'Africa/Accra',
          'reportDeadlineAt': '2026-11-15T20:00:00.000Z',
          'overdue': false,
          'returnReason': 'Include overflow tent headcount',
          'correctionDueAt': '2026-11-15T17:30:00.000Z',
          'deepLink':
              '/activities/sample-act-3/sunday-report?section=attendance',
        },
      ],
      'serviceReportOversight': [
        {
          'activityInstanceId': 'sample-act-1',
          'title': 'Sunday First Service',
          'branchId': accraBranchId,
          'serviceDateLocal': '2026-11-15',
          'localStartTime': '09:00',
          'localClosingTime': '12:00',
          'timezone': 'Africa/Accra',
          'reportDeadlineAt': '2026-11-15T18:00:00.000Z',
          'overdue': false,
          'attendanceSectionStatus': 'awaiting_review',
          'ministrySectionStatus': 'draft',
          'financeSectionStatus': 'awaiting_review',
          'overallStatus': 'awaiting_review',
          'deepLink': '/activities/sample-act-1/sunday-report',
        },
        {
          'activityInstanceId': 'sample-act-3',
          'title': 'Kumasi Second Service',
          'branchId': kumasiBranchId,
          'serviceDateLocal': '2026-11-15',
          'localStartTime': '11:30',
          'localClosingTime': '14:00',
          'timezone': 'Africa/Accra',
          'reportDeadlineAt': '2026-11-15T20:00:00.000Z',
          'overdue': false,
          'attendanceSectionStatus': 'returned_for_correction',
          'ministrySectionStatus': 'complete',
          'financeSectionStatus': 'complete',
          'overallStatus': 'returned_for_correction',
          'deepLink': '/activities/sample-act-3/sunday-report',
        },
      ],
      'urgentCareQueue': [
        {
          'id': 'sample-case-1',
          'branchId': accraBranchId,
          'personId': 'sample-p-1',
          'personName': 'Kofi Mensah',
          'phoneE164': '+233241234567',
          'caseType': 'first_timer_48h',
          'firstAttendedAt': DateTime.now()
              .subtract(const Duration(hours: 49))
              .toUtc()
              .toIso8601String(),
          'deadlineAt': DateTime.now()
              .subtract(const Duration(hours: 1))
              .toUtc()
              .toIso8601String(),
          'localDeadline': 'Today, 09:15 GMT',
          'bucket': 'overdue',
          'status': 'open',
          'visitStatus': 'pending_offer',
          'ownerUid': 'sample-pastor',
        },
        {
          'id': 'sample-case-2',
          'branchId': branchFiltered && isKumasi
              ? kumasiBranchId
              : accraBranchId,
          'personId': 'sample-p-2',
          'personName': 'Abena Osei',
          'phoneE164': '+233554443322',
          'caseType': 'first_timer_48h',
          'firstAttendedAt': DateTime.now()
              .subtract(const Duration(hours: 20))
              .toUtc()
              .toIso8601String(),
          'deadlineAt': DateTime.now()
              .add(const Duration(hours: 28))
              .toUtc()
              .toIso8601String(),
          'localDeadline': 'Tomorrow, 13:00 GMT',
          'bucket': 'due_soon',
          'status': 'open',
          'visitStatus': 'planned',
          'ownerUid': 'sample-pastor',
        },
      ],
      'upcomingActivities': [
        {
          'id': 'sample-act-1',
          'branchId': accraBranchId,
          'seriesId': 'sample-series-1',
          'title': 'Sunday First Service',
          'activityType': 'sunday_service',
          'mode': 'hybrid',
          'startsAt': '2026-11-15T09:00:00.000Z',
          'endsAt': '2026-11-15T12:00:00.000Z',
          'serviceDateLocal': '2026-11-15',
          'closingDateLocal': '2026-11-15',
          'localStartTime': '09:00',
          'localClosingTime': '12:00',
          'overnightEndsNextDay': false,
          'recurrencePattern': 'weekly',
          'scheduleStatus': 'published',
          'reportDeadlineAt': '2026-11-15T18:00:00.000Z',
          'serviceRecorderUid': 'sample-rec-1',
          'actingServiceRecorderUid': 'sample-rec-act',
          'attendanceOwnerUid': 'sample-att-1',
          'financeOwnerUid': 'sample-fin-1',
          'reviewerUid': 'sample-user',
          'timezone': 'Africa/Accra',
          'organizerUid': 'sample-user',
          'status': 'scheduled',
          'requiresServiceReport': true,
          'reportOverallStatus': 'awaiting_review',
          'attendanceSectionStatus': 'awaiting_review',
          'ministrySectionStatus': 'draft',
          'financeSectionStatus': 'awaiting_review',
        },
        {
          'id': 'sample-act-3',
          'branchId': kumasiBranchId,
          'title': 'Kumasi Second Service',
          'activityType': 'sunday_service',
          'mode': 'in_person',
          'startsAt': '2026-11-15T11:30:00.000Z',
          'endsAt': '2026-11-15T14:00:00.000Z',
          'serviceDateLocal': '2026-11-15',
          'closingDateLocal': '2026-11-15',
          'localStartTime': '11:30',
          'localClosingTime': '14:00',
          'overnightEndsNextDay': false,
          'recurrencePattern': 'weekly',
          'scheduleStatus': 'published',
          'reportDeadlineAt': '2026-11-15T20:00:00.000Z',
          'serviceRecorderUid': 'sample-rec-act',
          'attendanceOwnerUid': 'sample-att-1',
          'financeOwnerUid': 'sample-fin-1',
          'reviewerUid': 'sample-bp-kum',
          'timezone': 'Africa/Accra',
          'organizerUid': 'sample-bp-kum',
          'status': 'scheduled',
          'requiresServiceReport': true,
          'reportOverallStatus': 'returned_for_correction',
          'attendanceSectionStatus': 'returned_for_correction',
          'ministrySectionStatus': 'complete',
          'financeSectionStatus': 'complete',
        },
        {
          'id': 'sample-act-2',
          'branchId': kumasiBranchId,
          'title': 'Tuesday Sanctuary Choir Rehearsal',
          'activityType': 'choir_rehearsal',
          'mode': 'in_person',
          'startsAt': '2026-11-17T18:30:00.000Z',
          'endsAt': '2026-11-17T20:30:00.000Z',
          'serviceDateLocal': '2026-11-17',
          'closingDateLocal': '2026-11-17',
          'localStartTime': '18:30',
          'localClosingTime': '20:30',
          'scheduleStatus': 'draft',
          'timezone': 'Africa/Accra',
          'organizerUid': 'sample-leader',
          'status': 'scheduled',
        },
      ],
      'metrics': {
        'workCompleted': {
          'metricId': 'work_completed_on_time',
          'displayName': 'Work completed on time',
          'numerator': isKumasi ? 14 : 38,
          'denominator': isKumasi ? 16 : 44,
          'percentage': isKumasi ? 87.5 : 86.4,
          'displaySummary': isKumasi
              ? '14 of 16 tasks completed on time — 2 still due'
              : '38 of 44 tasks completed on time — 6 still due',
          'completenessStatus': 'complete',
          'incompleteReasons': const [],
          'disclosures': {
            'stillDue': isKumasi ? 2 : 6,
            'completedLate': 2,
            'unassigned': 0,
          },
          'dataAsOfUtc': DateTime.now().toUtc().toIso8601String(),
          'branchTimezone': 'Africa/Accra',
          'drilldownRoute': '/care',
        },
        'firstTimer48h': {
          'metricId': 'first_timer_48h_compliance',
          'displayName': '48-hour first-timer follow-up',
          'numerator': 11,
          'denominator': 13,
          'percentage': 84.6,
          'displaySummary': '11 of 13 first-timers contacted within 48 hours',
          'completenessStatus': 'complete',
          'incompleteReasons': const [],
          'disclosures': {'visitsCompleted': 7, 'approvedVisitExceptions': 2},
          'dataAsOfUtc': DateTime.now().toUtc().toIso8601String(),
          'branchTimezone': 'Africa/Accra',
          'drilldownRoute': '/care',
        },
        'uniqueAttendance': {
          'metricId': 'unique_attendance',
          'displayName': 'Unique identified attendees',
          'numerator': isKumasi ? 124 : 382,
          'displaySummary': isKumasi
              ? '124 unique members/visitors attended (plus 12 anonymous headcount)'
              : '382 unique members/visitors attended (plus 26 anonymous headcount)',
          'completenessStatus': 'complete',
          'incompleteReasons': const [],
          'disclosures': {'anonymousHeadcountTotal': isKumasi ? 12 : 26},
          'dataAsOfUtc': DateTime.now().toUtc().toIso8601String(),
          'branchTimezone': 'Africa/Accra',
          'drilldownRoute': '/activities',
        },
        'financeSummary': {
          'metricId': 'finance_summary',
          'displayName': 'Posted income, spending & net movement',
          'numerator': 2845000,
          'displaySummary': 'Net GHS 28,450.00 (Income GHS 41,200.00 · Expense GHS 12,750.00)',
          'completenessStatus': 'complete',
          'incompleteReasons': const [],
          'disclosures': {
            'byCurrency': [
              {
                'currency': 'GHS',
                'externalIncomePostedMinor': '4120000',
                'externalExpensePostedMinor': '1275000',
                'netPostedMinor': '2845000',
                'draftPendingIncomeMinor': '350000',
                'eliminatedInterBranchTransferMinor': '500000',
              },
            ],
          },
          'dataAsOfUtc': DateTime.now().toUtc().toIso8601String(),
          'branchTimezone': 'Africa/Accra',
          'drilldownRoute': '/finance',
        },
      },
      'pastoralOversight': isOversightRole
          ? _buildSamplePastoralOversight(
              branchId: effectiveBranchId,
              includeFinance: activeRole == 'senior_pastor',
              churchName: churchName,
              primaryBranchName: primaryBranchName,
              primaryBranchCode: primaryBranchCode,
              leaderName: leaderName,
              currency: currency,
            )
          : null,
      'roleDashboard': _buildSampleRoleDashboard(activeRole),
    };
  }

  static Map<String, dynamic> _buildSampleRoleDashboard(String roleCode) {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    switch (roleCode) {
      case 'branch_pastor':
        return {
          'actorSummary': {
            'primaryRole': 'branch_pastor',
            'allRoles': ['branch_pastor'],
            'scopeLabel': 'Accra Central',
            'reportingPeriod': 'Last 30 days',
            'dataAsOfUtc': nowIso,
          },
          'primaryFocus': {
            'kind': 'overdue',
            'title': '48h Follow-Up Overdue: Kofi Mensah',
            'subtitle': 'Accra Central · Owner: Pastor Kwesi Mensah',
            'statusLabel': 'OVERDUE',
            'actionLabel': 'Open Care Case',
            'deepLinkRoute': '/care/sample-case-1',
          },
          'needsAttention': [
            {
              'id': 'bp-1',
              'title': '48h Follow-Up Overdue: Kofi Mensah',
              'subtitle': 'First-timer care passed 48h deadline',
              'ownerName': 'Pastor Kwesi Mensah',
              'scopeLabel': 'Accra Central',
              'status': 'overdue',
              'actionLabel': 'Open Care',
              'deepLinkRoute': '/care/sample-case-1',
            },
            {
              'id': 'bp-2',
              'title': 'Sunday First Service Ministry Section',
              'subtitle': 'Awaiting section submission',
              'ownerName': 'Unassigned',
              'scopeLabel': 'Accra Central',
              'status': 'unassigned',
              'actionLabel': 'Review Report',
              'deepLinkRoute': '/activities/sample-act-1/sunday-report',
            },
          ],
          'totalAttentionCount': 2,
          'viewAllRoute': '/care',
          'performance': {
            'title': 'Supervised Branch Progress',
            'assignedCount': 28,
            'completedOnTimeCount': 25,
            'overdueCount': 1,
            'blockedCount': 0,
            'awaitingReviewCount': 2,
            'statusLabel': 'Overdue',
            'summaryLine': '25 of 28 branch items completed on time · 1 overdue · 2 awaiting review.',
          },
          'suggestions': [
            {
              'id': 'bp-sug-1',
              'title': 'Follow up on overdue first-timer care',
              'observation':
                  '1 overdue first-timer follow-up in Accra Central.',
              'evidence': '3 open cases in Accra Central; 1 past 48h deadline.',
              'evidenceCompleteness': 'Partial',
              'proposedAction': 'Check in with the assigned care worker and confirm call outcome.',
              'responsibleRoleOrPerson': 'Branch Pastor',
              'scripture': {
                'reference': '1 Peter 5:2-3',
                'translation': 'NIV',
                'principleLabel': 'Caring for the flock',
                'text': 'Be shepherds of God’s flock that is under your care, watching over them.',
                'applicationNote': 'App suggestion: Timely welcome calls reassure first-time visitors.',
              },
              'deepLinkRoute': '/care',
              'deepLinkLabel': 'Open Care Queue',
            },
          ],
          'upcomingAndTools': [
            {
              'title': 'Sunday First Service',
              'subtitle': '09:00 · Accra Central',
              'route': '/activities',
            },
            {
              'title': 'Accra Central Settings',
              'subtitle': 'Configure branch schedule',
              'route': '/branches/settings',
            },
          ],
        };
      case 'group_leader':
      case 'co_leader':
        final isCo = roleCode == 'co_leader';
        return {
          'actorSummary': {
            'primaryRole': roleCode,
            'allRoles': [roleCode],
            'scopeLabel': 'Sanctuary Choir',
            'reportingPeriod': 'Last 30 days',
            'dataAsOfUtc': nowIso,
            if (isCo)
              'temporaryAppointment': {
                'isActing': true,
                'expiresAt': '2026-12-15T00:00:00.000Z',
                'scopeLabel': 'Sanctuary Choir',
              },
          },
          'primaryFocus': {
            'kind': 'due_soon',
            'title': isCo
                ? 'Delegated Follow-Up: Check on absent choir member'
                : 'Review 2 Pending Group Membership Requests',
            'subtitle': 'Sanctuary Choir · Due today',
            'statusLabel': 'DUE SOON',
            'actionLabel': isCo ? 'Open Care Task' : 'Review Requests',
            'deepLinkRoute': isCo ? '/care/sample-case-2' : '/groups/requests',
          },
          'needsAttention': [
            {
              'id': 'gl-1',
              'title': '2 Pending Group Membership Requests',
              'subtitle': 'Sanctuary Choir',
              'ownerName': 'You',
              'scopeLabel': 'Sanctuary Choir',
              'status': 'awaiting_review',
              'actionLabel': 'Review',
              'deepLinkRoute': '/groups/requests',
            },
            {
              'id': 'gl-2',
              'title': 'Tuesday Choir Rehearsal Attendance',
              'subtitle': 'Capture rehearsal attendance',
              'ownerName': 'You',
              'scopeLabel': 'Sanctuary Choir',
              'status': 'due_soon',
              'actionLabel': 'Capture',
              'deepLinkRoute': '/activities/sample-act-2/attendance',
            },
          ],
          'totalAttentionCount': 2,
          'viewAllRoute': '/groups',
          'performance': {
            'title': 'My Group Responsibility & Progress',
            'assignedCount': 6,
            'completedOnTimeCount': 5,
            'overdueCount': 0,
            'blockedCount': 0,
            'awaitingReviewCount': 1,
            'statusLabel': 'Awaiting review',
            'summaryLine':
                '5 of 6 group duties completed on time · 1 awaiting review.',
          },
          'suggestions': [
            {
              'id': 'gl-sug-1',
              'title': 'Welcome pending choir applicants',
              'observation':
                  '2 membership requests are waiting in Sanctuary Choir.',
              'evidence': 'Observed in your appointed group.',
              'evidenceCompleteness': 'Complete',
              'proposedAction': 'Approve or message applicants and invite them to Tuesday rehearsal.',
              'responsibleRoleOrPerson': isCo
                  ? 'Acting Leader'
                  : 'Group Leader',
              'scripture': {
                'reference': 'Hebrews 10:24-25',
                'translation': 'NIV',
                'principleLabel': 'Encouraging fellowship',
                'text': 'Let us consider how we may spur one another on toward love and good deeds.',
                'applicationNote': 'App suggestion: Timely onboarding helps members connect quickly.',
              },
              'deepLinkRoute': '/groups/requests',
              'deepLinkLabel': 'Review Membership Requests',
            },
          ],
          'upcomingAndTools': [
            {
              'title': 'Tuesday Sanctuary Choir Rehearsal',
              'subtitle': '18:30 · Sanctuary',
              'route': '/activities/sample-act-2',
            },
            {
              'title': 'Sanctuary Choir Roster',
              'subtitle': 'Members & attendance',
              'route': '/groups',
            },
          ],
        };
      case 'church_admin':
        return {
          'actorSummary': {
            'primaryRole': 'church_admin',
            'allRoles': ['church_admin'],
            'scopeLabel': 'Operational Directory & Schedules',
            'reportingPeriod': 'Last 30 days',
            'dataAsOfUtc': nowIso,
          },
          'primaryFocus': {
            'kind': 'blocked',
            'title': 'Resolve 2 Possible Duplicate Member Records',
            'subtitle': 'Operational Directory Hygiene · Unresolved match',
            'statusLabel': 'ATTENTION',
            'actionLabel': 'Review Duplicates',
            'deepLinkRoute': '/people/duplicates',
          },
          'needsAttention': [
            {
              'id': 'adm-1',
              'title': 'Possible Duplicate Profiles',
              'subtitle': 'Directory cleanup needed before export',
              'ownerName': 'You',
              'scopeLabel': 'Church Operations',
              'status': 'due_soon',
              'actionLabel': 'Merge Review',
              'deepLinkRoute': '/people/duplicates',
            },
            {
              'id': 'adm-2',
              'title': 'CSV Member Import Readiness',
              'subtitle': 'Confirm branch codes & schedules',
              'ownerName': 'You',
              'scopeLabel': 'Church Operations',
              'status': 'scheduled',
              'actionLabel': 'Open Directory Tools',
              'deepLinkRoute': '/people/duplicates',
            },
          ],
          'totalAttentionCount': 2,
          'viewAllRoute': '/people/duplicates',
          'performance': {
            'title': 'My Operational Progress',
            'assignedCount': 5,
            'completedOnTimeCount': 4,
            'overdueCount': 0,
            'blockedCount': 0,
            'awaitingReviewCount': 0,
            'statusLabel': 'On track',
            'summaryLine': '4 of 5 operational tasks completed · 0 overdue.',
          },
          'suggestions': [
            {
              'id': 'adm-sug-1',
              'title': 'Keep directory records clean before weekly reporting',
              'observation':
                  'Duplicate records can inflate unique attendee counts.',
              'evidence': 'Operational directory scan.',
              'evidenceCompleteness': 'Complete',
              'proposedAction': 'Review potential duplicates and verify upcoming service schedules.',
              'responsibleRoleOrPerson': 'Church Administrator',
              'deepLinkRoute': '/people/duplicates',
              'deepLinkLabel': 'Open Duplicate Review',
            },
          ],
          'upcomingAndTools': [
            {
              'title': 'Directory Duplicates & Imports',
              'subtitle': 'Merge duplicates & clean records',
              'route': '/people/duplicates',
            },
            {
              'title': 'Operational Reports',
              'subtitle': 'Attendance & directory exports',
              'route': '/reports',
            },
          ],
        };
      case 'service_recorder':
        return {
          'actorSummary': {
            'primaryRole': 'service_recorder',
            'allRoles': ['service_recorder'],
            'scopeLabel': 'Assigned Branch Services',
            'reportingPeriod': 'Last 30 days',
            'dataAsOfUtc': nowIso,
          },
          'primaryFocus': {
            'kind': 'due_soon',
            'title': 'Complete Ministry Section: Sunday First Service',
            'subtitle':
                'Attendance & Finance submitted · Ministry section draft',
            'statusLabel': 'DRAFT',
            'actionLabel': 'Open Service Report',
            'deepLinkRoute':
                '/activities/sample-act-1/sunday-report?section=ministry',
          },
          'needsAttention': [
            {
              'id': 'sr-1',
              'title': 'Sunday First Service — Ministry Section',
              'subtitle': 'Draft · Deadline 18:00 GMT',
              'ownerName': 'You',
              'scopeLabel': 'Accra Central',
              'status': 'due_soon',
              'actionLabel': 'Complete Section',
              'deepLinkRoute':
                  '/activities/sample-act-1/sunday-report?section=ministry',
            },
            {
              'id': 'sr-2',
              'title': 'Kumasi Second Service — Attendance Returned',
              'subtitle': 'Include overflow tent headcount',
              'ownerName': 'Attendance Volunteer',
              'scopeLabel': 'Kumasi Branch',
              'status': 'blocked',
              'blockerReason': 'Include overflow tent headcount',
              'actionLabel': 'Inspect Report',
              'deepLinkRoute': '/activities/sample-act-3/sunday-report',
            },
          ],
          'totalAttentionCount': 2,
          'viewAllRoute': '/activities',
          'performance': {
            'title': 'My Report Coordination Progress',
            'assignedCount': 4,
            'completedOnTimeCount': 2,
            'overdueCount': 0,
            'blockedCount': 1,
            'awaitingReviewCount': 0,
            'statusLabel': 'Blocked',
            'summaryLine':
                '2 of 4 service reports complete · 1 returned for correction.',
          },
          'suggestions': [
            {
              'id': 'sr-sug-1',
              'title': 'Follow up on returned attendance section',
              'observation': 'Kumasi Second Service attendance was returned for overflow tent count.',
              'evidence': '1 section returned for correction.',
              'evidenceCompleteness': 'Partial',
              'proposedAction': 'Confirm the overflow count with the attendance volunteer and resubmit.',
              'responsibleRoleOrPerson': 'Service Recorder',
              'deepLinkRoute': '/activities/sample-act-3/sunday-report',
              'deepLinkLabel': 'Open Service Report',
            },
          ],
          'upcomingAndTools': [
            {
              'title': 'All Service Reports',
              'subtitle': 'Track section deadlines & owners',
              'route': '/activities',
            },
          ],
        };
      case 'attendance_volunteer':
        return {
          'actorSummary': {
            'primaryRole': 'attendance_volunteer',
            'allRoles': ['attendance_volunteer'],
            'scopeLabel': 'Accra Central Services',
            'reportingPeriod': 'Last 30 days',
            'dataAsOfUtc': nowIso,
          },
          'primaryFocus': {
            'kind': 'during',
            'title': 'Capture Attendance: Sunday First Service',
            'subtitle': 'Service register open · Mark attendees, first-timers & headcount',
            'statusLabel': 'ACTIVE REGISTER',
            'actionLabel': 'Open Attendance Register',
            'deepLinkRoute': '/activities/sample-act-1/attendance',
          },
          'needsAttention': [
            {
              'id': 'att-1',
              'title': 'Sunday First Service Register',
              'subtitle': 'Mark present/excused & add first-timers',
              'ownerName': 'You',
              'scopeLabel': 'Accra Central',
              'status': 'due_soon',
              'actionLabel': 'Open Register',
              'deepLinkRoute': '/activities/sample-act-1/attendance',
            },
          ],
          'totalAttentionCount': 1,
          'viewAllRoute': '/activities',
          'performance': {
            'title': 'My Attendance Capture Progress',
            'assignedCount': 4,
            'completedOnTimeCount': 3,
            'overdueCount': 0,
            'blockedCount': 0,
            'awaitingReviewCount': 0,
            'statusLabel': 'On track',
            'summaryLine':
                '3 of 4 assigned registers finalized on time · 1 active.',
          },
          'suggestions': [
            {
              'id': 'att-sug-1',
              'title': 'Register first-timers during capture',
              'observation': 'Promptly capturing first-timers starts the 48-hour follow-up clock accurately.',
              'evidence': 'Active Sunday register open.',
              'evidenceCompleteness': 'Complete',
              'proposedAction': 'Use Add First-Timer inside the register for new visitors and verify phone numbers.',
              'responsibleRoleOrPerson': 'Attendance Volunteer',
              'deepLinkRoute': '/activities/sample-act-1/attendance',
              'deepLinkLabel': 'Open Register',
            },
          ],
          'upcomingAndTools': [
            {
              'title': 'Add First-Timer',
              'subtitle': 'Quick visitor registration',
              'route': '/people/add-first-timer',
            },
          ],
        };
      case 'finance_officer':
        return {
          'actorSummary': {
            'primaryRole': 'finance_officer',
            'allRoles': ['finance_officer'],
            'scopeLabel': 'Authorized Finance Scope',
            'reportingPeriod': 'Last 30 days',
            'dataAsOfUtc': nowIso,
          },
          'primaryFocus': {
            'kind': 'awaiting_review',
            'title': '2 Pending Entries Awaiting Second-Person Approval',
            'subtitle': 'GHS 3,500.00 pending · Separation of duties enforced',
            'statusLabel': 'AWAITING APPROVAL',
            'actionLabel': 'Review Approvals',
            'deepLinkRoute': '/finance/register',
          },
          'needsAttention': [
            {
              'id': 'fin-1',
              'title': 'Approve Eligible Draft Ledger Entries',
              'subtitle': '2 entries awaiting second-person approval',
              'ownerName': 'Finance Team',
              'scopeLabel': 'Accra Central',
              'status': 'awaiting_review',
              'actionLabel': 'Approve',
              'deepLinkRoute': '/finance/register',
            },
            {
              'id': 'fin-2',
              'title': 'Monthly Bank Reconciliation',
              'subtitle': 'Commercial Bank statement check',
              'ownerName': 'You',
              'scopeLabel': 'Accra Central',
              'status': 'due_soon',
              'actionLabel': 'Reconcile',
              'deepLinkRoute': '/finance/reconcile',
            },
          ],
          'totalAttentionCount': 2,
          'viewAllRoute': '/finance',
          'performance': {
            'title': 'Finance Stewardship Progress',
            'assignedCount': 6,
            'completedOnTimeCount': 4,
            'overdueCount': 0,
            'blockedCount': 0,
            'awaitingReviewCount': 2,
            'statusLabel': 'Awaiting review',
            'summaryLine': '4 posted/reconciled · 2 entries awaiting second-person approval.',
          },
          'suggestions': [
            {
              'id': 'fin-sug-1',
              'title': 'Clear pending second-person approvals before reporting cutoff',
              'observation': '2 draft entries cannot be included in posted totals until approved.',
              'evidence': 'GHS 3,500.00 in draft/pending status.',
              'evidenceCompleteness': 'Complete',
              'proposedAction': 'Inspect vouchers in Transaction Register and approve eligible entries.',
              'responsibleRoleOrPerson': 'Finance Officer',
              'deepLinkRoute': '/finance/register',
              'deepLinkLabel': 'Open Transaction Register',
            },
          ],
          'upcomingAndTools': [
            {
              'title': 'Record Money Entry',
              'subtitle': 'Income, expense, or transfer',
              'route': '/finance/record',
            },
            {
              'title': 'Financial Reports',
              'subtitle': 'Ledger & export views',
              'route': '/reports',
            },
          ],
        };
      case 'sunday_school_pastor':
        return {
          'actorSummary': {
            'primaryRole': 'sunday_school_pastor',
            'allRoles': ['sunday_school_pastor'],
            'scopeLabel': 'Children & Sunday School Ministry',
            'reportingPeriod': 'Last 30 days',
            'dataAsOfUtc': nowIso,
          },
          'sundaySchoolSeries': {
            'average': 30,
            'latest': 36,
            'total': 90,
            'deltaPercent': 20.0,
            'shareOfAttendancePercent': 24.0,
            'points': const [
              {'label': '2026-11-01', 'value': 24},
              {'label': '2026-11-08', 'value': 30},
              {'label': '2026-11-15', 'value': 36},
            ],
          },
          'primaryFocus': {
            'kind': 'due_soon',
            'title': 'Record Sunday School Attendance (Under 12)',
            'subtitle': 'Latest Sunday recorded 36 children · Follow up with 2 visiting families',
            'statusLabel': 'ACTIVE',
            'actionLabel': 'Open Sunday School Activities',
            'deepLinkRoute': '/activities',
          },
          'needsAttention': [
            {
              'id': 'ss-1',
              'title': 'New Child Visitor Follow-Up: Junior Class',
              'subtitle': 'Welcome call with parents due within 48h',
              'ownerName': 'You',
              'scopeLabel': 'Sunday School',
              'status': 'due_soon',
              'actionLabel': 'Call Family',
              'deepLinkRoute': '/care',
            },
          ],
          'totalAttentionCount': 1,
          'viewAllRoute': '/care',
          'performance': {
            'title': 'Sunday School Progress',
            'assignedCount': 4,
            'completedOnTimeCount': 4,
            'overdueCount': 0,
            'blockedCount': 0,
            'awaitingReviewCount': 0,
            'statusLabel': 'On track',
            'summaryLine': 'Avg 30 children across 3 recorded Sunday services.',
          },
          'suggestions': [
            {
              'id': 'ss-sug-1',
              'title': 'Sunday School attendance up +20%',
              'observation':
                  'Children under 12 represent 24% of total church attendance.',
              'evidence': '36 children recorded in latest service.',
              'evidenceCompleteness': 'Complete',
              'proposedAction': 'Ensure teacher-to-class ratio matches growth.',
              'responsibleRoleOrPerson': 'Sunday School Pastor',
              'deepLinkRoute': '/groups',
              'deepLinkLabel': 'Open Classes',
            },
          ],
          'upcomingAndTools': [
            {
              'title': 'Record Sunday School Attendance',
              'subtitle': 'Weekly children headcount (<12)',
              'route': '/activities',
            },
            {
              'title': 'Children Ministry Classes',
              'subtitle': 'Manage teachers & classes',
              'route': '/groups',
            },
          ],
        };
      case 'sermon_publisher':
        return {
          'actorSummary': {
            'primaryRole': 'sermon_publisher',
            'allRoles': ['sermon_publisher'],
            'scopeLabel': 'Sermon Media & Broadcasts',
            'reportingPeriod': 'Last 30 days',
            'dataAsOfUtc': nowIso,
          },
          'primaryFocus': {
            'kind': 'due_soon',
            'title': '1 Sermon Recording Ready for Metadata & Publishing',
            'subtitle': 'Sunday First Service Audio · Add speaker & scripture references',
            'statusLabel': 'DRAFT MEDIA',
            'actionLabel': 'Open Sermon Media',
            'deepLinkRoute': '/modules/sermon-media',
          },
          'needsAttention': [
            {
              'id': 'sp-1',
              'title': 'Sunday Sermon Audio — Missing Scripture Tags',
              'subtitle': 'Complete metadata before publishing',
              'ownerName': 'You',
              'scopeLabel': 'Media Team',
              'status': 'due_soon',
              'actionLabel': 'Edit & Publish',
              'deepLinkRoute': '/modules/sermon-media',
            },
          ],
          'totalAttentionCount': 1,
          'viewAllRoute': '/modules/sermon-media',
          'performance': {
            'title': 'Publishing Progress',
            'assignedCount': 4,
            'completedOnTimeCount': 3,
            'overdueCount': 0,
            'blockedCount': 0,
            'awaitingReviewCount': 0,
            'statusLabel': 'On track',
            'summaryLine': '3 sermons published · 1 draft awaiting metadata.',
          },
          'suggestions': [
            {
              'id': 'sp-sug-1',
              'title': 'Complete sermon metadata before midweek',
              'observation':
                  '1 sermon draft is waiting for speaker and passage metadata.',
              'evidence': 'Media catalog status.',
              'evidenceCompleteness': 'Complete',
              'proposedAction': 'Open Sermon Media, verify audio playback, and publish to members.',
              'responsibleRoleOrPerson': 'Sermon Publisher',
              'deepLinkRoute': '/modules/sermon-media',
              'deepLinkLabel': 'Open Sermon Media',
            },
          ],
          'upcomingAndTools': [
            {
              'title': 'Live Broadcast Readiness',
              'subtitle': 'Livestream coordination',
              'route': '/modules/live-broadcast',
            },
          ],
        };
      case 'platform_admin':
        return {
          'actorSummary': {
            'primaryRole': 'platform_admin',
            'allRoles': ['platform_admin'],
            'scopeLabel': 'Platform Operations (Grant-Scoped)',
            'reportingPeriod': 'Last 30 days',
            'dataAsOfUtc': nowIso,
          },
          'primaryFocus': {
            'kind': 'scheduled',
            'title': 'Platform Provisioning & Authorized Support Queue',
            'subtitle': 'All core services healthy · Private church records remain isolated',
            'statusLabel': 'HEALTHY',
            'actionLabel': 'Open Platform Ops',
            'deepLinkRoute': '/platform-ops',
          },
          'needsAttention': [
            {
              'id': 'pa-1',
              'title': 'Review Authorized Support Tickets',
              'subtitle': 'Only grant-covered tickets are visible',
              'ownerName': 'Platform Ops',
              'scopeLabel': 'Platform',
              'status': 'scheduled',
              'actionLabel': 'Open Support',
              'deepLinkRoute': '/support',
            },
          ],
          'totalAttentionCount': 1,
          'viewAllRoute': '/platform-ops',
          'performance': {
            'title': 'Platform Support Progress',
            'assignedCount': 1,
            'completedOnTimeCount': 1,
            'overdueCount': 0,
            'blockedCount': 0,
            'awaitingReviewCount': 0,
            'statusLabel': 'Work completed',
            'summaryLine': '1 of 1 active support check completed within SLA.',
          },
          'suggestions': [
            {
              'id': 'pa-sug-1',
              'title': 'Verify active tenant support grants before inspecting diagnostics',
              'observation':
                  'Support access requires an active Senior Pastor grant.',
              'evidence': 'Platform telemetry.',
              'evidenceCompleteness': 'Complete',
              'proposedAction':
                  'Inspect platform health and respond to authorized tickets.',
              'responsibleRoleOrPerson': 'Platform Administrator',
              'deepLinkRoute': '/platform-ops',
              'deepLinkLabel': 'Open Platform Operations',
            },
          ],
          'upcomingAndTools': [
            {
              'title': 'Support & Access Grants',
              'subtitle': 'Authorized support requests',
              'route': '/support',
            },
          ],
        };
      case 'member':
        return {
          'actorSummary': {
            'primaryRole': 'member',
            'allRoles': ['member'],
            'scopeLabel': 'My Church Membership',
            'reportingPeriod': 'Last 30 days',
            'dataAsOfUtc': nowIso,
          },
          'primaryFocus': {
            'kind': 'member',
            'title': 'Sunday Church Service · RSVP & Join',
            'subtitle': '09:00 · Accra Central · 1 unread church announcement',
            'statusLabel': 'UPCOMING',
            'actionLabel': 'View Activity',
            'deepLinkRoute': '/activities',
          },
          'needsAttention': [
            {
              'id': 'mem-1',
              'title': 'Unread Church Announcement',
              'subtitle': 'Addressed to your branch & fellowship',
              'ownerName': 'You',
              'scopeLabel': 'Personal',
              'status': 'due_soon',
              'actionLabel': 'Read Message',
              'deepLinkRoute': '/messages',
            },
          ],
          'totalAttentionCount': 1,
          'viewAllRoute': '/messages',
          'performance': {
            'title': 'My Commitments & Duties',
            'assignedCount': 0,
            'completedOnTimeCount': 0,
            'overdueCount': 0,
            'blockedCount': 0,
            'awaitingReviewCount': 0,
            'statusLabel': 'No assignment',
            'summaryLine': 'No pending volunteer duties assigned right now.',
          },
          'suggestions': [
            {
              'id': 'mem-sug-1',
              'title': 'Stay connected with your church family',
              'observation': 'You have 1 unread announcement and upcoming Sunday fellowship.',
              'evidence': 'Your personal invitations and joined groups.',
              'evidenceCompleteness': 'Complete',
              'proposedAction': 'Read your announcements, RSVP to upcoming gatherings, and listen to published sermons.',
              'responsibleRoleOrPerson': 'Member',
              'scripture': {
                'reference': 'Hebrews 10:24-25',
                'translation': 'NIV',
                'principleLabel': 'Encouraging fellowship',
                'text': 'And let us consider how we may spur one another on toward love and good deeds, not giving up meeting together.',
                'applicationNote': 'App suggestion: Regular fellowship and sermon reflection support steady spiritual growth.',
              },
              'deepLinkRoute': '/messages',
              'deepLinkLabel': 'Open Messages',
            },
          ],
          'upcomingAndTools': [
            {
              'title': 'My Joined Groups',
              'subtitle': 'View group schedule & updates',
              'route': '/groups',
            },
            {
              'title': 'Published Sermons',
              'subtitle': 'Listen & read sermon notes',
              'route': '/modules/sermon-media',
            },
            {
              'title': 'Personal Support Request',
              'subtitle': 'Open or check your support tickets',
              'route': '/support',
            },
          ],
        };
      default:
        return {
          'actorSummary': {
            'primaryRole': 'senior_pastor',
            'allRoles': ['senior_pastor'],
            'scopeLabel': 'Whole Church',
            'reportingPeriod': 'Last 30 days',
            'dataAsOfUtc': nowIso,
          },
          'primaryFocus': {
            'kind': 'overdue',
            'title': 'Whole-Church Oversight & 48h Follow-Up Review',
            'subtitle': '1 overdue first-timer follow-up · 2 service reports incomplete',
            'statusLabel': 'OVERSIGHT',
            'actionLabel': 'Open Care Queue',
            'deepLinkRoute': '/care',
          },
          'needsAttention': const [],
          'totalAttentionCount': 0,
          'viewAllRoute': '/care',
          'performance': {
            'title': 'Church-Wide Progress',
            'assignedCount': 44,
            'completedOnTimeCount': 38,
            'overdueCount': 2,
            'blockedCount': 0,
            'awaitingReviewCount': 4,
            'statusLabel': 'Overdue',
            'summaryLine': '38 of 44 ministry items completed on time.',
          },
          'suggestions': const [],
          'upcomingAndTools': const [],
        };
    }
  }

  static Map<String, dynamic> _buildSamplePastoralOversight({
    String? branchId,
    bool includeFinance = true,
    String? churchName,
    String? primaryBranchName,
    String? primaryBranchCode,
    String? leaderName,
    String? currency,
  }) {
    final isAccra = branchId == accraBranchId;
    final isKumasi = branchId == kumasiBranchId;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final primaryName =
        (primaryBranchName != null && primaryBranchName.trim().isNotEmpty)
        ? primaryBranchName.trim()
        : 'Accra Central';
    final primaryCode =
        (primaryBranchCode != null && primaryBranchCode.trim().isNotEmpty)
        ? primaryBranchCode.trim()
        : 'ACC';
    final primaryPastor = (leaderName != null && leaderName.trim().isNotEmpty)
        ? leaderName.trim()
        : 'Pastor Kwesi Mensah';
    final effectiveCurrency = (currency != null && currency.trim().length == 3)
        ? currency.trim().toUpperCase()
        : 'GHS';
    final scopeLabel = isAccra
        ? primaryName
        : isKumasi
        ? 'Kumasi Branch'
        : 'Whole Church';

    final allBranches = [
      {
        'branchId': accraBranchId,
        'branchName': primaryName,
        'branchCode': primaryCode,
        'responsiblePastorName': primaryPastor,
        'attendanceCurrent': 248,
        'attendancePrevious': 234,
        'attendanceDeltaPercent': 6.0,
        'sundayAttendanceAvg': 214,
        'midweekAttendanceAvg': 104,
        'firstTimersCount': 14,
        'returnVisitsCount': 9,
        'confirmedAbsencesCount': 6,
        'followUpDueCount': 3,
        'followUpOverdueCount': 1,
        'workAssignedCount': 28,
        'workCompletedCount': 25,
        'workOverdueCount': 1,
        'reportStatus': 'Incomplete',
        'expectedReportsCount': 4,
        'submittedReportsCount': 3,
        'financePostedIncomeMinor': '2890000',
        'financePendingIncomeMinor': '210000',
        'sundayOfferingsMinor': '1980000',
        'midweekOfferingsMinor': '440000',
        'specialOfferingsMinor': '470000',
        'currency': effectiveCurrency,
        'dataFreshnessUtc': nowIso,
        'statusSummary': '1 overdue 48h follow-up · 1 service report awaiting ministry section',
      },
      {
        'branchId': kumasiBranchId,
        'branchName': 'Kumasi Branch',
        'branchCode': 'KUM',
        'responsiblePastorName': 'Pastor Yaw Boateng',
        'attendanceCurrent': 134,
        'attendancePrevious': 142,
        'attendanceDeltaPercent': -5.6,
        'sundayAttendanceAvg': 118,
        'midweekAttendanceAvg': 58,
        'firstTimersCount': 7,
        'returnVisitsCount': 3,
        'confirmedAbsencesCount': 4,
        'followUpDueCount': 2,
        'followUpOverdueCount': 0,
        'workAssignedCount': 16,
        'workCompletedCount': 13,
        'workOverdueCount': 1,
        'reportStatus': 'Not reported',
        'expectedReportsCount': 2,
        'submittedReportsCount': 1,
        'financePostedIncomeMinor': '1230000',
        'financePendingIncomeMinor': '140000',
        'sundayOfferingsMinor': '860000',
        'midweekOfferingsMinor': '180000',
        'specialOfferingsMinor': '190000',
        'currency': effectiveCurrency,
        'dataFreshnessUtc': nowIso,
        'statusSummary':
            'Attendance section returned for correction; 1 overdue task',
      },
    ];

    final filteredBranches = branchId != null && branchId.isNotEmpty
        ? allBranches.where((b) => b['branchId'] == branchId).toList()
        : allBranches;

    final allMembersNeedingCare = [
      {
        'personId': 'sample-p-1',
        'personName': 'Kofi Mensah',
        'phoneE164': '+233241234567',
        'groupName': 'First-Timer Care Fellowship',
        'location': 'East Legon, Accra',
        'reasonForCare': 'Overdue 48h first-timer follow-up',
        'branchId': accraBranchId,
        'branchName': primaryName,
        'category': 'overdue_followup',
        'absenceClassification': 'not_expected',
        'attendanceHistorySummary': 'First-time visitor (48h follow-up window)',
        'assignedOwnerUid': 'sample-pastor',
        'assignedOwnerName': primaryPastor,
        'lastContactAt': null,
        'nextAction': 'Complete overdue 48h welcome call or visit',
        'careCaseId': 'sample-case-1',
        'deadlineAt': DateTime.now()
            .subtract(const Duration(hours: 1))
            .toUtc()
            .toIso8601String(),
        'deepLink': '/care/sample-case-1',
      },
      {
        'personId': 'sample-p-2',
        'personName': 'Abena Osei',
        'phoneE164': '+233554443322',
        'groupName': 'Hospitality & Ushers Guild',
        'location': 'Osu, Accra',
        'reasonForCare': 'Approaching 48h first-timer deadline',
        'branchId': accraBranchId,
        'branchName': primaryName,
        'category': 'first_timer_48h',
        'absenceClassification': 'not_expected',
        'attendanceHistorySummary':
            'First-time visitor (approaching 48h deadline)',
        'assignedOwnerUid': 'sample-leader',
        'assignedOwnerName': 'Elder Ama Boateng',
        'lastContactAt': DateTime.now()
            .subtract(const Duration(hours: 10))
            .toUtc()
            .toIso8601String(),
        'nextAction': 'Confirm home visit or Sunday welcome check-in',
        'careCaseId': 'sample-case-2',
        'deadlineAt': DateTime.now()
            .add(const Duration(hours: 12))
            .toUtc()
            .toIso8601String(),
        'deepLink': '/care/sample-case-2',
      },
      {
        'personId': 'sample-p-4',
        'personName': 'Samuel Owusu',
        'phoneE164': '+233208887766',
        'groupName': 'Sanctuary Choir',
        'location': 'Adum, Kumasi',
        'reasonForCare': '2 consecutive confirmed Sunday absences',
        'branchId': kumasiBranchId,
        'branchName': 'Kumasi Branch',
        'category': 'consecutive_absence',
        'absenceClassification': 'confirmed_absence',
        'attendanceHistorySummary':
            '2 confirmed absences in finalized Sunday services',
        'assignedOwnerUid': null,
        'assignedOwnerName': 'Unassigned',
        'lastContactAt': null,
        'nextAction': 'Assign pastoral check-in call or visit',
        'careCaseId': null,
        'deadlineAt': null,
        'deepLink': '/people/sample-p-4',
      },
    ];

    final filteredCare = branchId != null && branchId.isNotEmpty
        ? allMembersNeedingCare.where((m) => m['branchId'] == branchId).toList()
        : allMembersNeedingCare;

    return {
      'overview': {
        'churchName': (churchName != null && churchName.trim().isNotEmpty)
            ? churchName.trim()
            : tenantContext.name,
        'scopeLabel': scopeLabel,
        'reportingPeriod': 'Last 30 days',
        'dataAsOfUtc': nowIso,
        'reportingCompleteness': {
          'reportedCount': isKumasi ? 1 : (isAccra ? 3 : 4),
          'expectedCount': isKumasi ? 2 : (isAccra ? 4 : 6),
          'percent': isKumasi ? 50.0 : (isAccra ? 75.0 : 66.7),
          'statusLabel': 'Partial',
        },
        'attendance': {
          'uniqueIdentifiedAttendees': isKumasi ? 134 : (isAccra ? 248 : 382),
          'repeatAttendances': isKumasi ? 48 : (isAccra ? 96 : 144),
          'anonymousHeadcount': isKumasi ? 18 : (isAccra ? 34 : 52),
          'previousUniqueAttendees': isKumasi ? 142 : (isAccra ? 234 : 376),
          'comparableDeltaPercent': isKumasi ? -5.6 : (isAccra ? 6.0 : 1.6),
        },
        'attendanceSeries': {
          'sunday_service': {
            'label': 'Sunday Service',
            'unitLabel': 'avg Sunday attendance',
            'average': isKumasi ? 118 : (isAccra ? 214 : 332),
            'deltaPercent': isKumasi ? -4.2 : (isAccra ? 8.6 : 6.4),
            'points': [
              {
                'label': 'Wk 1',
                'value': isKumasi ? 122 : (isAccra ? 198 : 320),
              },
              {
                'label': 'Wk 2',
                'value': isKumasi ? 115 : (isAccra ? 208 : 323),
              },
              {
                'label': 'Wk 3',
                'value': isKumasi ? 120 : (isAccra ? 225 : 345),
              },
              {
                'label': 'Wk 4',
                'value': isKumasi ? 117 : (isAccra ? 215 : 340),
              },
            ],
          },
          'midweek_service': {
            'label': 'Midweek Services',
            'unitLabel': 'avg midweek attendance',
            'average': isKumasi ? 58 : (isAccra ? 104 : 162),
            'deltaPercent': isKumasi ? 5.4 : (isAccra ? 11.2 : 9.5),
            'points': [
              {'label': 'Wk 1', 'value': isKumasi ? 46 : (isAccra ? 97 : 143)},
              {'label': 'Wk 2', 'value': isKumasi ? 57 : (isAccra ? 102 : 159)},
              {'label': 'Wk 3', 'value': isKumasi ? 64 : (isAccra ? 111 : 175)},
              {'label': 'Wk 4', 'value': isKumasi ? 63 : (isAccra ? 116 : 171)},
            ],
          },
          'special_service': {
            'label': 'Special Services',
            'unitLabel': 'avg special service',
            'average': isKumasi ? 92 : (isAccra ? 168 : 260),
            'deltaPercent': 11.2,
            'points': [
              {'label': 'Wk 1', 'value': isKumasi ? 84 : (isAccra ? 150 : 234)},
              {'label': 'Wk 2', 'value': isKumasi ? 90 : (isAccra ? 162 : 252)},
              {'label': 'Wk 3', 'value': isKumasi ? 98 : (isAccra ? 182 : 280)},
              {'label': 'Wk 4', 'value': isKumasi ? 96 : (isAccra ? 178 : 274)},
            ],
          },
          'total_weekly': {
            'label': 'Total Weekly (Sunday + Midweek)',
            'unitLabel': 'avg combined weekly',
            'average': isKumasi ? 176 : (isAccra ? 318 : 494),
            'deltaPercent': 7.8,
            'points': [
              {
                'label': 'Wk 1',
                'value': isKumasi ? 168 : (isAccra ? 295 : 463),
              },
              {
                'label': 'Wk 2',
                'value': isKumasi ? 172 : (isAccra ? 310 : 482),
              },
              {
                'label': 'Wk 3',
                'value': isKumasi ? 184 : (isAccra ? 336 : 520),
              },
              {
                'label': 'Wk 4',
                'value': isKumasi ? 180 : (isAccra ? 331 : 511),
              },
            ],
          },
          'prayer_meeting': {
            'label': 'Prayer Meeting',
            'unitLabel': 'avg prayer attendance',
            'average': isKumasi ? 54 : (isAccra ? 96 : 150),
            'deltaPercent': 12.5,
            'points': [
              {'label': 'Wk 1', 'value': isKumasi ? 48 : (isAccra ? 88 : 136)},
              {'label': 'Wk 2', 'value': isKumasi ? 52 : (isAccra ? 92 : 144)},
              {'label': 'Wk 3', 'value': isKumasi ? 58 : (isAccra ? 104 : 162)},
              {'label': 'Wk 4', 'value': isKumasi ? 56 : (isAccra ? 100 : 156)},
            ],
          },
          'outreach': {
            'label': 'Outreach',
            'unitLabel': 'avg outreach attendance',
            'average': isKumasi ? 28 : (isAccra ? 46 : 74),
            'deltaPercent': 15.6,
            'points': [
              {'label': 'Wk 1', 'value': isKumasi ? 24 : (isAccra ? 40 : 64)},
              {'label': 'Wk 2', 'value': isKumasi ? 26 : (isAccra ? 44 : 70)},
              {'label': 'Wk 3', 'value': isKumasi ? 32 : (isAccra ? 52 : 84)},
              {'label': 'Wk 4', 'value': isKumasi ? 30 : (isAccra ? 48 : 78)},
            ],
          },
          'rehearsals': {
            'label': 'Rehearsals',
            'unitLabel': 'avg rehearsal attendance',
            'average': isKumasi ? 22 : (isAccra ? 38 : 60),
            'deltaPercent': 5.3,
            'points': [
              {'label': 'Wk 1', 'value': isKumasi ? 21 : (isAccra ? 36 : 57)},
              {'label': 'Wk 2', 'value': isKumasi ? 22 : (isAccra ? 37 : 59)},
              {'label': 'Wk 3', 'value': isKumasi ? 24 : (isAccra ? 40 : 64)},
              {'label': 'Wk 4', 'value': isKumasi ? 22 : (isAccra ? 38 : 60)},
            ],
          },
        },
        'firstTimers': {
          'firstTimersCount': isKumasi ? 7 : (isAccra ? 14 : 21),
          'returnVisitsCount': isKumasi ? 3 : (isAccra ? 9 : 12),
          'approaching48hCount': isKumasi ? 0 : 1,
          'overdueCount': isKumasi ? 0 : 1,
          'unassignedCount': 0,
          'completedOnTimeCount': isKumasi ? 6 : (isAccra ? 11 : 17),
        },
        'newConverts': {
          'totalCount': isKumasi ? 5 : (isAccra ? 11 : 16),
          'foundationClassPercent': isKumasi ? 50 : (isAccra ? 56 : 54),
          'baptismReadyPercent': isKumasi ? 34 : (isAccra ? 30 : 31),
          'mentorAssignedPercent': isKumasi ? 16 : (isAccra ? 14 : 15),
        },
        'retention': {
          'overallPercent': isKumasi ? 85 : (isAccra ? 91 : 89),
          'uniqueAttendancePercent': isKumasi ? 88 : (isAccra ? 94 : 92),
          'firstTimerPercent': isKumasi ? 43 : (isAccra ? 64 : 57),
          'newConvertPercent': isKumasi ? 80 : (isAccra ? 86 : 84),
          'regularMembersPercent': isKumasi ? 93 : (isAccra ? 96 : 95),
        },
        'absences': {
          'confirmedCount': isKumasi ? 4 : (isAccra ? 6 : 10),
          'excusedCount': isKumasi ? 2 : (isAccra ? 5 : 7),
          'unreportedActivitiesCount': isKumasi ? 1 : (isAccra ? 1 : 2),
        },
        'work': {
          'assignedCount': isKumasi ? 16 : (isAccra ? 28 : 44),
          'completedOnTimeCount': isKumasi ? 13 : (isAccra ? 25 : 38),
          'overdueCount': isKumasi ? 1 : (isAccra ? 1 : 2),
          'blockedCount': 0,
        },
        if (includeFinance) ...{
          'financeByCurrency': [
            {
              'currency': 'GHS',
              'externalIncomePostedMinor': isKumasi
                  ? '1230000'
                  : (isAccra ? '2890000' : '4120000'),
              'externalExpensePostedMinor': isKumasi
                  ? '410000'
                  : (isAccra ? '865000' : '1275000'),
              'draftPendingIncomeMinor': isKumasi
                  ? '140000'
                  : (isAccra ? '210000' : '350000'),
            },
          ],
          'offeringSeries': {
            'sunday_offerings': {
              'label': 'Sunday Offerings',
              'unitLabel': 'Sunday offerings in the last 4 weeks',
              'currency': 'GHS',
              'totalMinor': isKumasi
                  ? '860000'
                  : (isAccra ? '1980000' : '2840000'),
              'averageMinor': isKumasi
                  ? '215000'
                  : (isAccra ? '495000' : '710000'),
              'deltaPercent': isKumasi ? 4.8 : (isAccra ? 9.4 : 8.2),
              'points': [
                {
                  'label': 'Wk 1',
                  'value': isKumasi ? 2000 : (isAccra ? 4600 : 6600),
                },
                {
                  'label': 'Wk 2',
                  'value': isKumasi ? 2250 : (isAccra ? 4900 : 7150),
                },
                {
                  'label': 'Wk 3',
                  'value': isKumasi ? 2100 : (isAccra ? 4800 : 6900),
                },
                {
                  'label': 'Wk 4',
                  'value': isKumasi ? 2250 : (isAccra ? 5500 : 7750),
                },
              ],
            },
            'midweek_offerings': {
              'label': 'Midweek Offerings',
              'unitLabel': 'Midweek offerings in the last 4 weeks',
              'currency': 'GHS',
              'totalMinor': isKumasi
                  ? '180000'
                  : (isAccra ? '440000' : '620000'),
              'averageMinor': isKumasi
                  ? '45000'
                  : (isAccra ? '110000' : '155000'),
              'deltaPercent': isKumasi ? 8.1 : (isAccra ? 13.6 : 11.8),
              'points': [
                {
                  'label': 'Wk 1',
                  'value': isKumasi ? 450 : (isAccra ? 1050 : 1500),
                },
                {
                  'label': 'Wk 2',
                  'value': isKumasi ? 400 : (isAccra ? 1200 : 1600),
                },
                {
                  'label': 'Wk 3',
                  'value': isKumasi ? 450 : (isAccra ? 1150 : 1600),
                },
                {
                  'label': 'Wk 4',
                  'value': isKumasi ? 500 : (isAccra ? 1000 : 1500),
                },
              ],
            },
            'weekly_offerings': {
              'label': 'Weekly Offerings',
              'unitLabel': 'Weekly offerings in the last 4 weeks',
              'currency': 'GHS',
              'totalMinor': isKumasi
                  ? '1040000'
                  : (isAccra ? '2420000' : '3460000'),
              'averageMinor': isKumasi
                  ? '260000'
                  : (isAccra ? '605000' : '865000'),
              'deltaPercent': isKumasi ? 6.2 : (isAccra ? 11.4 : 10.6),
              'points': [
                {
                  'label': 'Wk 1',
                  'value': isKumasi ? 2450 : (isAccra ? 5650 : 8100),
                },
                {
                  'label': 'Wk 2',
                  'value': isKumasi ? 2650 : (isAccra ? 6100 : 8750),
                },
                {
                  'label': 'Wk 3',
                  'value': isKumasi ? 2550 : (isAccra ? 5950 : 8500),
                },
                {
                  'label': 'Wk 4',
                  'value': isKumasi ? 2750 : (isAccra ? 6500 : 9250),
                },
              ],
            },
            'special_offerings': {
              'label': 'Special Services Offerings',
              'unitLabel': 'Special services offerings in the last 4 weeks',
              'currency': 'GHS',
              'totalMinor': isKumasi
                  ? '190000'
                  : (isAccra ? '470000' : '660000'),
              'averageMinor': isKumasi
                  ? '47500'
                  : (isAccra ? '117500' : '165000'),
              'deltaPercent': isKumasi ? 9.1 : (isAccra ? 16.0 : 14.3),
              'points': [
                {
                  'label': 'Wk 1',
                  'value': isKumasi ? 420 : (isAccra ? 980 : 1400),
                },
                {
                  'label': 'Wk 2',
                  'value': isKumasi ? 480 : (isAccra ? 1170 : 1650),
                },
                {
                  'label': 'Wk 3',
                  'value': isKumasi ? 460 : (isAccra ? 1140 : 1600),
                },
                {
                  'label': 'Wk 4',
                  'value': isKumasi ? 540 : (isAccra ? 1410 : 1950),
                },
              ],
            },
            'total_offerings': {
              'label': 'All Offerings (Total)',
              'unitLabel': 'All-branches total offerings in the last 4 weeks',
              'currency': 'GHS',
              'totalMinor': isKumasi
                  ? '1230000'
                  : (isAccra ? '2890000' : '4120000'),
              'averageMinor': isKumasi
                  ? '307500'
                  : (isAccra ? '722500' : '1030000'),
              'deltaPercent': isKumasi ? 6.8 : (isAccra ? 12.1 : 11.2),
              'points': [
                {
                  'label': 'Wk 1',
                  'value': isKumasi ? 2870 : (isAccra ? 6630 : 9500),
                },
                {
                  'label': 'Wk 2',
                  'value': isKumasi ? 3130 : (isAccra ? 7270 : 10400),
                },
                {
                  'label': 'Wk 3',
                  'value': isKumasi ? 3010 : (isAccra ? 7090 : 10100),
                },
                {
                  'label': 'Wk 4',
                  'value': isKumasi ? 3290 : (isAccra ? 7910 : 11200),
                },
              ],
            },
          },
        },
      },
      'branchComparison': filteredBranches,
      'membersNeedingCare': filteredCare,
      'analyticalDiagnostics': [
        if (!isAccra)
          {
            'id': 'diag-inconsistency-headcount',
            'kind': 'inconsistency',
            'categoryBadge': 'Data Inconsistency',
            'title': 'Overflow Tent Headcount vs Roster Mismatch (Kumasi 2nd Service)',
            'leaderName': 'Pastor Yaw Boateng',
            'areaScope': 'Kumasi Branch · Attendance & Service Report',
            'suggestion': 'Cross-check 12 overflow-tent attendees against usher tally and finalize 1 unknown roster mark before the 17:30 GMT correction cutoff.',
            'deepLink': '/activities/sample-act-3/sunday-report',
          }
        else
          {
            'id': 'diag-inconsistency-accra',
            'kind': 'inconsistency',
            'categoryBadge': 'Data Inconsistency',
            'title': 'Unfinalized Overflow Headcount vs Roster Check-In (Accra 1st Service)',
            'leaderName': 'Pastor Kwesi Mensah',
            'areaScope': 'Accra Central · Attendance & Service Report',
            'suggestion': 'Reconcile foyer headcount with roster check-ins and finalize attendance before the 18:00 GMT report deadline.',
            'deepLink': '/activities/sample-act-1/sunday-report',
          },
        if (!isKumasi)
          {
            'id': 'diag-unfinished-kwesi',
            'kind': 'unfinished_task',
            'categoryBadge': 'Unfinished Task',
            'title':
                '2 Incomplete Tasks (1 Overdue 48h Call · 10/12 Completed)',
            'leaderName': 'Pastor Kwesi Mensah',
            'areaScope': 'Accra Central · First-Timer Care & Ministry Section',
            'suggestion': 'Complete overdue 48h welcome call for Kofi Mensah immediately or reallocate overflow follow-up to Elder Ama Boateng (100% on-time rate).',
            'deepLink': '/care/sample-case-1',
          },
        {
          'id': 'diag-reported-ministry-gap',
          'kind': 'reported_issue',
          'categoryBadge': 'Reported Issue',
          'title': isAccra
              ? 'Sunday 1st Service Ministry Section Still in Draft'
              : 'Sunday 1st Service Ministry Section Draft & Unassigned Absence',
          'leaderName': isAccra
              ? 'Service Recorder (Accra Central)'
              : 'Service Recorder & Pastor Yaw Boateng',
          'areaScope': isAccra
              ? 'Accra Central · Service Reporting'
              : 'Accra Central & Kumasi · Service Reporting & Care',
          'suggestion': isAccra
              ? 'Submit the Sunday First Service ministry notes before 18:00 GMT to bring branch reporting completeness to 100%.'
              : 'Submit the Sunday First Service ministry notes and assign Samuel Owusu (2 confirmed absences) to a cell leader for home visitation.',
          'deepLink': '/activities/sample-act-1/sunday-report',
        },
      ],
      'workerAccountability': [
        {
          'uid': 'sample-pastor',
          'displayName': 'Pastor Kwesi Mensah',
          'roles': ['branch_pastor'],
          'scopeSummary': 'Accra Central',
          'assignedCount': 12,
          'completedCount': 10,
          'awaitingReviewCount': 1,
          'blockedCount': 0,
          'overdueCount': 1,
          'latestCompletionAt': nowIso,
          'statusLabel': 'Overdue',
          'outreachAndFollowUpSummary': '10/11 follow-up case(s) completed',
        },
        {
          'uid': 'sample-leader',
          'displayName': 'Elder Ama Boateng',
          'roles': ['group_leader'],
          'scopeSummary': 'Sanctuary Choir',
          'assignedCount': 8,
          'completedCount': 8,
          'awaitingReviewCount': 0,
          'blockedCount': 0,
          'overdueCount': 0,
          'latestCompletionAt': nowIso,
          'statusLabel': 'Work completed',
          'outreachAndFollowUpSummary': '4/4 follow-up case(s) completed',
        },
        {
          'uid': 'sample-deacon-idle',
          'displayName': 'Deacon Kwesi Appiah',
          'roles': ['co_leader'],
          'scopeSummary': 'Ushers & Protocol',
          'assignedCount': 0,
          'completedCount': 0,
          'awaitingReviewCount': 0,
          'blockedCount': 0,
          'overdueCount': 0,
          'latestCompletionAt': null,
          'statusLabel': 'No assignment',
          'outreachAndFollowUpSummary': 'No follow-up cases assigned',
        },
      ],
      'recommendations': [
        {
          'id': 'rec-overdue-48h',
          'severity': 'urgent',
          'title': 'First-timer 48-hour follow-up needs attention',
          'observedIssue': '1 overdue first-timer follow-up case (Kofi Mensah) has passed the 48-hour deadline.',
          'supportingFigures': '17 of 21 first-timers contacted within 48h (81.0%); 1 overdue, 1 approaching.',
          'reportingPeriod': 'Last 30 days',
          'evidenceCompleteness': 'Partial',
          'possibleExplanations': [
            'Possibility: Assigned care worker may have had scheduling conflicts or missed reminders.',
            'Possibility: Follow-up call was made informally without being logged in the care record.',
          ],
          'practicalNextAction':
              'Check in with Pastor Kwesi Mensah and log or reassign the call.',
          'scripture': {
            'reference': '1 Peter 5:2-3',
            'translation': 'NIV',
            'principleLabel': 'Caring for the flock',
            'text': 'Be shepherds of God’s flock that is under your care, watching over them—not because you must, but because you are willing, as God wants you to be.',
            'applicationNote': 'App suggestion: Timely, gentle contact helps new visitors feel personally welcomed rather than overlooked.',
          },
          'deepLinkRoute': '/care',
          'deepLinkLabel': 'Open Care Queue',
        },
        {
          'id': 'rec-missing-reports',
          'severity': 'attention',
          'title': 'Incomplete or unsubmitted service reports',
          'observedIssue': '2 held services do not yet have completed reports (1 awaiting ministry section, 1 returned for correction).',
          'supportingFigures': '4 of 6 expected reports completed (66.7%).',
          'reportingPeriod': 'Last 30 days',
          'evidenceCompleteness': 'Partial',
          'possibleExplanations': [
            'Possibility: Service recorders are still verifying overflow headcount figures.',
          ],
          'practicalNextAction': 'Review the returned attendance section for Kumasi Second Service and confirm recorder coverage.',
          'scripture': {
            'reference': '1 Corinthians 4:2',
            'translation': 'NIV',
            'principleLabel': 'Faithfulness in responsibility',
            'text': 'Now it is required that those who have been given a trust must prove faithful.',
            'applicationNote': 'App suggestion: Clear expectations and recorder support keep church records trustworthy without assuming fault.',
          },
          'deepLinkRoute': '/activities',
          'deepLinkLabel': 'Review Activities & Reports',
        },
      ],
    };
  }

  static List<PersonItem> people() => const [
    PersonItem(
      id: 'sample-p-1',
      primaryBranchId: accraBranchId,
      fullName: 'Kofi Mensah',
      phoneE164: '+233241234567',
      email: 'kofi@example.org',
      contactPreference: 'call',
      membershipStage: 'first_timer',
      participationStatus: 'active',
    ),
    PersonItem(
      id: 'sample-p-2',
      primaryBranchId: accraBranchId,
      fullName: 'Abena Osei',
      phoneE164: '+233554443322',
      contactPreference: 'whatsapp',
      membershipStage: 'returning_visitor',
      participationStatus: 'active',
    ),
    PersonItem(
      id: 'sample-p-3',
      primaryBranchId: accraBranchId,
      fullName: 'Elder Ama Boateng',
      phoneE164: '+233201119988',
      contactPreference: 'call',
      membershipStage: 'member',
      participationStatus: 'active',
    ),
    PersonItem(
      id: 'sample-p-4',
      primaryBranchId: kumasiBranchId,
      fullName: 'Samuel Owusu',
      phoneE164: '+233275551100',
      contactPreference: 'sms',
      membershipStage: 'member',
      participationStatus: 'active',
    ),
  ];

  static List<AppNotificationItem> notifications() => const [
    AppNotificationItem(
      id: 'sample-notif-1',
      kind: 'service_report_reminder',
      title: 'Service Report · Ministry & Notes (First reminder)',
      bodyPreview: 'Sunday First Service (12:00 closing) is ready for Service Recorder completion. First reminder at 12:15 GMT.',
      deepLinkRoute: '/activities/sample-act-1/sunday-report?section=ministry',
      isRead: false,
      createdAt: '2026-11-15T12:15:00.000Z',
      sourceEntityType: 'sunday_service_report',
      sourceEntityId: 'sample-act-1',
    ),
    AppNotificationItem(
      id: 'sample-notif-2',
      kind: 'service_report_correction_required',
      title: 'Returned for Correction · Attendance',
      bodyPreview: 'Kumasi Second Service (14:00 closing): Include overflow tent headcount.',
      deepLinkRoute:
          '/activities/sample-act-3/sunday-report?section=attendance',
      isRead: false,
      createdAt: '2026-11-15T16:05:00.000Z',
      sourceEntityType: 'sunday_service_report',
      sourceEntityId: 'sample-act-3',
    ),
    AppNotificationItem(
      id: 'sample-notif-3',
      kind: 'service_report_review_ready',
      title: 'Ready for Review · Finance',
      bodyPreview: 'Deacon Kwame submitted the finance section for Sunday First Service.',
      deepLinkRoute: '/activities/sample-act-1/sunday-report?section=review',
      isRead: true,
      createdAt: '2026-11-15T13:10:00.000Z',
      sourceEntityType: 'sunday_service_report',
      sourceEntityId: 'sample-act-1',
    ),
  ];

  static SundayServiceReportData buildSampleSundayReport(
    String activityId, {
    bool restrictFinance = false,
  }) {
    final isKumasi = activityId == 'sample-act-3';
    final isRehearsal = activityId == 'sample-act-2';
    final actType = isRehearsal ? 'choir_rehearsal' : 'sunday_service';
    return SundayServiceReportData(
      activityId: activityId,
      activityType: actType,
      title: isRehearsal
          ? 'Tuesday Sanctuary Choir Rehearsal'
          : isKumasi
          ? 'Kumasi Second Service'
          : 'Sunday First Service',
      reportPolicy: ActivityReportPolicyModel.forType(actType),
      branchId: isKumasi ? kumasiBranchId : accraBranchId,
      timezone: 'Africa/Accra',
      serviceDateLocal: '2026-11-15',
      closingDateLocal: '2026-11-15',
      localStartTime: isKumasi ? '11:30' : '09:00',
      localClosingTime: isKumasi ? '14:00' : '12:00',
      reportDeadlineAt: isKumasi
          ? '2026-11-15T20:00:00.000Z'
          : '2026-11-15T18:00:00.000Z',
      scheduleStatus: 'published',
      serviceRecorderUid: isKumasi ? 'sample-rec-act' : 'sample-rec-1',
      actingServiceRecorderUid: 'sample-rec-act',
      attendanceOwnerUid: 'sample-att-1',
      financeOwnerUid: 'sample-fin-1',
      reviewerUid: isKumasi ? 'sample-bp-kum' : 'sample-user',
      attendanceSectionStatus: isKumasi
          ? 'returned_for_correction'
          : 'awaiting_review',
      ministrySectionStatus: isKumasi ? 'complete' : 'draft',
      financeSectionStatus: isKumasi ? 'complete' : 'awaiting_review',
      overallStatus: isKumasi ? 'returned_for_correction' : 'awaiting_review',
      serviceNotes: 'Strong youth turnout; communion served.',
      returnReason: isKumasi ? 'Include overflow tent headcount' : null,
      returnedSection: isKumasi ? 'attendance' : null,
      correctionDueAt: isKumasi ? '2026-11-15T17:30:00.000Z' : null,
      identifiedPresentCount: isKumasi ? 148 : 312,
      anonymousHeadcount: isKumasi ? 18 : 26,
      firstTimersCount: isKumasi ? 4 : 7,
      decisionsCount: isKumasi ? 2 : 3,
      invitationsCount: isKumasi ? 3 : 5,
      linkedFirstTimers: const [
        LinkedFirstTimerItem(
          careCaseId: 'sample-case-1',
          personId: 'sample-p-1',
          deadlineAt: '2026-11-17T09:00:00.000Z',
          status: 'open',
        ),
      ],
      financeConfidential: FinanceConfidentialSummary(
        restricted: restrictFinance,
        status: isKumasi ? 'complete' : 'awaiting_review',
        offeringTotalMinor: restrictFinance
            ? null
            : (isKumasi ? 415000 : 1280000),
        offeringCurrency: restrictFinance ? null : 'GHS',
        offeringEntries: restrictFinance
            ? const []
            : [
                OfferingEntrySummary(
                  id: 'sample-je-1',
                  currency: 'GHS',
                  amountMinor: isKumasi ? 415000 : 1280000,
                  description: isKumasi
                      ? 'Second Service Tithes & Offering'
                      : 'First Service Offering Box',
                  status: 'submitted',
                ),
              ],
      ),
      permissions: SundayReportPermissions(
        canEditAttendance: true,
        canEditMinistry: true,
        canEditFinance: !restrictFinance,
        canReviewAttendanceAndMinistry: true,
        canApproveFinance: !restrictFinance,
      ),
      history: const [
        ServiceReportHistoryItem(
          id: 'hist-1',
          section: 'attendance',
          action: 'submit_section',
          actorUid: 'sample-att-1',
          previousStatus: 'draft',
          newStatus: 'awaiting_review',
          createdAt: '2026-11-15T12:12:00.000Z',
        ),
        ServiceReportHistoryItem(
          id: 'hist-2',
          section: 'finance',
          action: 'submit_section',
          actorUid: 'sample-fin-1',
          previousStatus: 'draft',
          newStatus: 'awaiting_review',
          createdAt: '2026-11-15T13:10:00.000Z',
        ),
      ],
      reminders: [
        ServiceReminderItem(
          id: 'rem-1',
          section: 'attendance',
          stageKey: 'stage_1',
          kind: 'data_entry',
          targetUid: 'sample-att-1',
          scheduledForUtc: isKumasi
              ? '2026-11-15T14:15:00.000Z'
              : '2026-11-15T12:15:00.000Z',
          status: 'cancelled',
          reasonText: 'Stopped when attendance section submitted',
        ),
        ServiceReminderItem(
          id: 'rem-2',
          section: 'ministry',
          stageKey: 'stage_1',
          kind: 'data_entry',
          targetUid: 'sample-rec-1',
          scheduledForUtc: isKumasi
              ? '2026-11-15T14:15:00.000Z'
              : '2026-11-15T12:15:00.000Z',
          status: isKumasi ? 'cancelled' : 'sent',
          sentAt: isKumasi ? null : '2026-11-15T12:15:02.000Z',
        ),
        ServiceReminderItem(
          id: 'rem-3',
          section: 'ministry',
          stageKey: 'stage_2',
          kind: 'data_entry',
          targetUid: 'sample-rec-1',
          scheduledForUtc: isKumasi
              ? '2026-11-15T16:00:00.000Z'
              : '2026-11-15T14:00:00.000Z',
          status: isKumasi ? 'cancelled' : 'pending',
        ),
      ],
    );
  }

  static List<Map<String, dynamic>> sampleGroups() => const [
    {
      'id': 'sample-grp-choir',
      'branchId': accraBranchId,
      'branchIds': [accraBranchId],
      'scopeType': 'branch',
      'name': 'Sanctuary Choir',
      'category': 'choir',
      'purpose': 'Sunday & midweek worship ministration',
      'status': 'active',
      'normalScheduleSummary': 'Tuesdays & Fridays 18:30',
      'normalLocation': 'Main Sanctuary Loft',
      'allowLeaderMemberMgmt': true,
      'allowLeaderCoLeaderAppointment': false,
      'memberCount': 3,
      'leaderUids': ['sample-user'],
      'coLeaderUids': [],
    },
    {
      'id': 'sample-grp-ushers',
      'branchId': accraBranchId,
      'branchIds': [accraBranchId, kumasiBranchId],
      'scopeType': 'multi_branch',
      'name': 'Hospitality & Ushers Guild',
      'category': 'ushers',
      'purpose': 'Welcoming members, seating & first-timer desk',
      'status': 'active',
      'normalScheduleSummary': 'Sundays 07:30',
      'normalLocation': 'Foyer Reception',
      'allowLeaderMemberMgmt': true,
      'allowLeaderCoLeaderAppointment': true,
      'memberCount': 2,
      'leaderUids': ['sample-bp-kum'],
      'coLeaderUids': ['sample-rec-1'],
    },
  ];

  static Map<String, dynamic> buildSampleActivityDetail(String activityId) {
    final isRehearsal = activityId == 'sample-act-2';
    final actType = isRehearsal ? 'choir_rehearsal' : 'sunday_service';
    final title = isRehearsal
        ? 'Tuesday Sanctuary Choir Rehearsal'
        : activityId == 'sample-act-3'
        ? 'Kumasi Second Service'
        : 'Sunday First Service';
    return {
      'activity': {
        'id': activityId,
        'branchId': isRehearsal || activityId == 'sample-act-3'
            ? kumasiBranchId
            : accraBranchId,
        'groupId': isRehearsal ? 'sample-grp-choir' : null,
        'participatingGroupIds': isRehearsal
            ? ['sample-grp-choir']
            : ['sample-grp-choir', 'sample-grp-ushers'],
        'title': title,
        'activityType': actType,
        'purpose': isRehearsal
            ? 'Praise & worship vocal rehearsal'
            : 'Corporate Sunday celebration service',
        'venueOrRoom': isRehearsal ? 'Main Sanctuary Loft' : 'Main Auditorium',
        'mode': 'hybrid',
        'startsAt': isRehearsal
            ? '2026-11-17T18:30:00.000Z'
            : '2026-11-15T09:00:00.000Z',
        'endsAt': isRehearsal
            ? '2026-11-17T20:30:00.000Z'
            : '2026-11-15T12:00:00.000Z',
        'serviceDateLocal': isRehearsal ? '2026-11-17' : '2026-11-15',
        'closingDateLocal': isRehearsal ? '2026-11-17' : '2026-11-15',
        'localStartTime': isRehearsal ? '18:30' : '09:00',
        'localClosingTime': isRehearsal ? '20:30' : '12:00',
        'timezone': 'Africa/Accra',
        'organizerUid': 'sample-user',
        'status': 'scheduled',
        'scheduleStatus': 'published',
        'seriesId': isRehearsal ? null : 'sample-series-1',
        'recurrencePattern': isRehearsal ? 'none' : 'weekly',
        'anonymousHeadcount': isRehearsal ? 0 : 12,
      },
      'participatingGroups': isRehearsal ? [sampleGroups()[0]] : sampleGroups(),
      'expectedRoster': const [
        {
          'id': 'er-1',
          'personId': 'sample-p-1',
          'expectedRole': 'member',
          'person': {
            'id': 'sample-p-1',
            'fullName': 'Kofi Mensah',
            'phoneE164': '+233241234567',
            'membershipStage': 'first_timer',
          },
        },
        {
          'id': 'er-2',
          'personId': 'sample-p-2',
          'expectedRole': 'member',
          'person': {
            'id': 'sample-p-2',
            'fullName': 'Abena Osei',
            'phoneE164': '+233554443322',
            'membershipStage': 'regular_attendee',
          },
        },
        {
          'id': 'er-3',
          'personId': 'sample-p-3',
          'expectedRole': 'leader',
          'person': {
            'id': 'sample-p-3',
            'fullName': 'Elder Ama Boateng',
            'phoneE164': '+233201119988',
            'membershipStage': 'member',
          },
        },
      ],
      'roster': const [
        {
          'id': 'att-1',
          'personId': 'sample-p-3',
          'status': 'present',
          'attendeeType': 'member',
          'followUpAgreed': false,
          'checkInSource': 'manual',
          'person': {
            'id': 'sample-p-3',
            'fullName': 'Elder Ama Boateng',
            'phoneE164': '+233201119988',
            'membershipStage': 'member',
          },
        },
        {
          'id': 'att-2',
          'personId': 'sample-p-2',
          'status': 'unknown',
          'attendeeType': 'member',
          'followUpAgreed': false,
          'checkInSource': 'manual',
          'person': {
            'id': 'sample-p-2',
            'fullName': 'Abena Osei',
            'phoneE164': '+233554443322',
            'membershipStage': 'regular_attendee',
          },
        },
      ],
      'outreachLogs': const [],
      'onlineAttendanceSummary': const {
        'totalIntervals': 2,
        'distinctMatchedPeople': 1,
        'totalDurationSeconds': 2400,
      },
      'reportPolicy': {
        'activityType': actType,
        'applicableSections': isRehearsal
            ? ['attendance', 'ministry']
            : ['attendance', 'ministry', 'finance'],
        'requireAttendance': true,
        'requireMinistryNotes': true,
        'includeFirstTimers': !isRehearsal,
        'includeDecisionsForChrist': !isRehearsal,
        'includeOfferings': !isRehearsal,
        'includeOutreachSummary': false,
      },
      'reminders': const [],
    };
  }

  static Map<String, dynamic> buildSampleOversightData() => {
    'scopeMode': 'church_wide',
    'periodStart': '2026-11-01T00:00:00.000Z',
    'periodEnd': '2026-11-30T23:59:59.999Z',
    'summaryTotals': const {
      'heldActivitiesCount': 3,
      'finalizedHeldActivitiesCount': 2,
      'unfinalizedHeldActivitiesCount': 1,
      'cancelledCount': 0,
      'notHeldCount': 1,
      'expectedSlotsTotal': 11,
      'identifiedPresentTotal': 7,
      'uniqueAttendeesTotal': 4,
      'confirmedAbsentTotal': 2,
      'excusedTotal': 1,
      'unknownMarksTotal': 1,
      'guestAttendanceTotal': 1,
      'anonymousHeadcountTotal': 14,
      'confirmedAttendanceRatePercent': 70.0,
      'careTasksCompletedTotal': 5,
      'careTasksDueTotal': 6,
      'careTasksUnassignedCount': 0,
      'peopleBroughtAttendedTotal': 2,
    },
    'disclosures': const {
      'notes': [
        '1 activity was marked cancelled or not held and is excluded from absence/attendance denominators.',
        '1 held activity has unfinalized attendance or pending unknown marks.',
      ],
      'hasUnfinalizedActivities': true,
      'hasCancelledOrNotHeldExcluded': true,
    },
    'activitySummaries': const [
      {
        'activityId': 'sample-act-1',
        'branchId': accraBranchId,
        'branchName': 'Accra Central',
        'title': 'Sunday First Service',
        'activityType': 'sunday_service',
        'venueOrRoom': 'Main Auditorium',
        'mode': 'hybrid',
        'startsAt': '2026-11-15T09:00:00.000Z',
        'serviceDateLocal': '2026-11-15',
        'groupNames': ['Sanctuary Choir', 'Hospitality & Ushers Guild'],
        'organizerName': 'Pastor Demo (Senior Pastor)',
        'status': 'completed',
        'isCancelledOrNotHeld': false,
        'attendanceFinalized': true,
        'expectedCount': 4,
        'presentCount': 3,
        'absentCount': 1,
        'excusedCount': 0,
        'unknownCount': 0,
        'guestCount': 1,
        'anonymousHeadcount': 12,
        'reportOverallStatus': 'awaiting_review',
      },
      {
        'activityId': 'sample-act-2',
        'branchId': kumasiBranchId,
        'branchName': 'Kumasi Branch',
        'title': 'Tuesday Sanctuary Choir Rehearsal',
        'activityType': 'choir_rehearsal',
        'venueOrRoom': 'Main Sanctuary Loft',
        'mode': 'in_person',
        'startsAt': '2026-11-17T18:30:00.000Z',
        'serviceDateLocal': '2026-11-17',
        'groupNames': ['Sanctuary Choir'],
        'organizerName': 'Elder Ama Boateng',
        'status': 'scheduled',
        'isCancelledOrNotHeld': false,
        'attendanceFinalized': false,
        'expectedCount': 3,
        'presentCount': 2,
        'absentCount': 0,
        'excusedCount': 0,
        'unknownCount': 1,
        'guestCount': 0,
        'anonymousHeadcount': 0,
        'reportOverallStatus': 'draft',
      },
      {
        'activityId': 'sample-act-notheld',
        'branchId': accraBranchId,
        'branchName': 'Accra Central',
        'title': 'Public Holiday Prayer Vigil',
        'activityType': 'evening_prayer',
        'mode': 'in_person',
        'startsAt': '2026-11-19T19:00:00.000Z',
        'serviceDateLocal': '2026-11-19',
        'groupNames': [],
        'organizerName': 'Pastor Demo (Senior Pastor)',
        'status': 'not_held',
        'isCancelledOrNotHeld': true,
        'cancellationOrNotHeldReason':
            'Deferred due to national fellowship convocation',
        'attendanceFinalized': false,
        'expectedCount': 4,
        'presentCount': 0,
        'absentCount': 0,
        'excusedCount': 0,
        'unknownCount': 0,
        'guestCount': 0,
        'anonymousHeadcount': 0,
        'reportOverallStatus': 'not_applicable',
      },
    ],
    'matrixColumns': const [
      {
        'activityId': 'sample-act-1',
        'title': 'Sunday First Service',
        'dateLocal': '2026-11-15',
        'activityType': 'sunday_service',
        'attendanceFinalized': true,
      },
      {
        'activityId': 'sample-act-2',
        'title': 'Tuesday Sanctuary Choir Rehearsal',
        'dateLocal': '2026-11-17',
        'activityType': 'choir_rehearsal',
        'attendanceFinalized': false,
      },
    ],
    'memberMatrix': const [
      {
        'personId': 'sample-p-3',
        'fullName': 'Elder Ama Boateng',
        'membershipStage': 'member',
        'branchName': 'Accra Central',
        'groupNames': ['Sanctuary Choir'],
        'expectedHeldCount': 2,
        'presentCount': 2,
        'absentCount': 0,
        'excusedCount': 0,
        'unknownCount': 0,
        'attendanceRatePercent': 100.0,
        'cells': [
          {
            'activityId': 'sample-act-1',
            'activityTitle': 'Sunday First Service',
            'dateLocal': '2026-11-15',
            'activityType': 'sunday_service',
            'status': 'present',
          },
          {
            'activityId': 'sample-act-2',
            'activityTitle': 'Tuesday Sanctuary Choir Rehearsal',
            'dateLocal': '2026-11-17',
            'activityType': 'choir_rehearsal',
            'status': 'present',
          },
        ],
      },
      {
        'personId': 'sample-p-2',
        'fullName': 'Abena Osei',
        'membershipStage': 'regular_attendee',
        'branchName': 'Kumasi Branch',
        'groupNames': ['Hospitality & Ushers Guild'],
        'expectedHeldCount': 2,
        'presentCount': 0,
        'absentCount': 2,
        'excusedCount': 0,
        'unknownCount': 0,
        'attendanceRatePercent': 0.0,
        'cells': [
          {
            'activityId': 'sample-act-1',
            'activityTitle': 'Sunday First Service',
            'dateLocal': '2026-11-15',
            'activityType': 'sunday_service',
            'status': 'absent',
            'absenceReason': 'Family travel',
          },
          {
            'activityId': 'sample-act-2',
            'activityTitle': 'Tuesday Sanctuary Choir Rehearsal',
            'dateLocal': '2026-11-17',
            'activityType': 'choir_rehearsal',
            'status': 'absent',
            'absenceReason': 'Work shift',
          },
        ],
      },
    ],
    'repeatedConfirmedAbsences': const [
      {
        'personId': 'sample-p-2',
        'fullName': 'Abena Osei',
        'phoneE164': '+233554443322',
        'branchName': 'Kumasi Branch',
        'groupNames': ['Hospitality & Ushers Guild'],
        'confirmedAbsentCount': 2,
        'presentCount': 0,
        'expectedHeldCount': 2,
        'unknownCount': 0,
        'missedActivities': [
          {
            'activityId': 'sample-act-1',
            'title': 'Sunday First Service',
            'dateLocal': '2026-11-15',
            'reason': 'Family travel',
          },
          {
            'activityId': 'sample-act-2',
            'title': 'Tuesday Sanctuary Choir Rehearsal',
            'dateLocal': '2026-11-17',
            'reason': 'Work shift',
          },
        ],
        'disclosureNote':
            '2 confirmed absences (excludes unrecorded unknown marks).',
      },
    ],
    'zeroAttendanceInPeriod': const [
      {
        'personId': 'sample-p-2',
        'fullName': 'Abena Osei',
        'phoneE164': '+233554443322',
        'branchName': 'Kumasi Branch',
        'groupNames': ['Hospitality & Ushers Guild'],
        'confirmedAbsentCount': 2,
        'presentCount': 0,
        'expectedHeldCount': 2,
        'unknownCount': 0,
        'missedActivities': [],
        'disclosureNote': '0 confirmed present in selected period.',
      },
    ],
    'noAttendanceSinceJoining': const [
      {
        'personId': 'sample-p-4',
        'fullName': 'Samuel Owusu',
        'groupId': 'sample-grp-choir',
        'groupName': 'Sanctuary Choir',
        'joinedAt': '2026-11-05T09:00:00.000Z',
        'heldGroupActivitiesSinceJoin': 2,
        'unknownCount': 1,
      },
    ],
    'staffResponsibility': const [
      {
        'uid': 'sample-user',
        'displayName': 'Pastor Demo (Senior Pastor)',
        'roles': ['senior_pastor'],
        'careTasksCompletedTotal': 4,
        'careTasksDueTotal': 4,
        'careTasksOverdue': 0,
        'dutiesSummary': 'Oversees 2 services & 1 ministry group',
        'activitiesLedCount': 2,
        'reportSectionsSubmitted': 3,
        'reportSectionsPending': 0,
        'peopleBroughtAttendedCount': 2,
        'peopleBroughtDetails': [
          {
            'inviteePersonId': 'sample-p-1',
            'inviteeName': 'Kofi Mensah',
            'activityId': 'sample-act-1',
            'activityTitle': 'Sunday First Service',
            'dateLocal': '2026-11-15',
            'attendeeType': 'first_timer',
          },
        ],
      },
    ],
    'filterOptions': const {
      'branches': [
        {
          'id': accraBranchId,
          'name': 'Accra Central',
          'timezone': 'Africa/Accra',
        },
        {
          'id': kumasiBranchId,
          'name': 'Kumasi Branch',
          'timezone': 'Africa/Accra',
        },
      ],
      'groups': [
        {
          'id': 'sample-grp-choir',
          'branchId': accraBranchId,
          'name': 'Sanctuary Choir',
          'category': 'choir',
        },
        {
          'id': 'sample-grp-ushers',
          'branchId': accraBranchId,
          'name': 'Hospitality & Ushers Guild',
          'category': 'ushers',
        },
      ],
      'leaders': [
        {
          'uid': 'sample-user',
          'displayName': 'Pastor Demo (Senior Pastor)',
          'roles': ['senior_pastor'],
        },
      ],
      'people': [
        {
          'id': 'sample-p-1',
          'fullName': 'Kofi Mensah',
          'membershipStage': 'first_timer',
        },
        {
          'id': 'sample-p-2',
          'fullName': 'Abena Osei',
          'membershipStage': 'regular_attendee',
        },
        {
          'id': 'sample-p-3',
          'fullName': 'Elder Ama Boateng',
          'membershipStage': 'member',
        },
        {
          'id': 'sample-p-4',
          'fullName': 'Samuel Owusu',
          'membershipStage': 'member',
        },
      ],
    },
  };

  static Map<String, dynamic> buildSamplePersonTimeline(String personId) {
    final p = people().firstWhere(
      (x) => x.id == personId,
      orElse: () => people().first,
    );
    return {
      'person': {
        'id': p.id,
        'fullName': p.fullName,
        'branchName': p.primaryBranchId == kumasiBranchId
            ? 'Kumasi Branch'
            : 'Accra Central',
        'membershipStage': p.membershipStage,
        'participationStatus': p.participationStatus,
      },
      'summary': const {
        'heldRelevantActivitiesCount': 3,
        'excludedCancelledOrNotHeld': 1,
        'presentCount': 2,
        'absentCount': 1,
        'excusedCount': 0,
        'unknownCount': 0,
        'confirmedTotalCount': 3,
        'attendanceRatePercent': 67,
        'activeGroupsCount': 1,
        'pastGroupsCount': 0,
        'peopleInvitedCount': 1,
      },
      'groupHistory': const [
        {
          'membershipId': 'gm-1',
          'groupId': 'sample-grp-choir',
          'groupName': 'Sanctuary Choir',
          'category': 'choir',
          'role': 'member',
          'joinedAt': '2026-10-10T09:00:00.000Z',
          'leftAt': null,
          'isActive': true,
        },
      ],
      'invitedPeople': const [
        {'personId': 'sample-p-1', 'fullName': 'Kofi Mensah'},
      ],
      'timeline': const [
        {
          'id': 'tl-1',
          'kind': 'attendance',
          'timestamp': '2026-11-15T09:00:00.000Z',
          'title': 'Sunday First Service',
          'subtitle': 'sunday service',
          'badge': 'present',
        },
        {
          'id': 'tl-2',
          'kind': 'attendance',
          'timestamp': '2026-11-17T18:30:00.000Z',
          'title': 'Tuesday Sanctuary Choir Rehearsal',
          'subtitle': 'choir rehearsal - Family travel',
          'badge': 'absent',
        },
        {
          'id': 'tl-3',
          'kind': 'group_join',
          'timestamp': '2026-10-10T09:00:00.000Z',
          'title': 'Joined Sanctuary Choir',
          'subtitle': 'Role: member',
          'badge': 'joined',
        },
      ],
    };
  }
}
