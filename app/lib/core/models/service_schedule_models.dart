class StaffMemberModel {
  final String uid;
  final String displayName;
  final String? email;
  final String? personId;
  final List<String> roles;

  const StaffMemberModel({
    required this.uid,
    required this.displayName,
    this.email,
    this.personId,
    this.roles = const [],
  });

  factory StaffMemberModel.fromJson(Map<String, dynamic> json) {
    return StaffMemberModel(
      uid: (json['uid'] ?? '') as String,
      displayName: (json['displayName'] ?? json['email'] ?? json['uid'] ?? 'Team member') as String,
      email: json['email'] as String?,
      personId: json['personId'] as String?,
      roles: ((json['roles'] as List<dynamic>?) ?? const []).cast<String>(),
    );
  }
}

class WeeklyTemplateModel {
  final String id;
  final String? branchId;
  final String activityType;
  final String title;
  final String? weekday;
  final String? localStartTime;
  final String? localClosingTime;
  final bool overnightEndsNextDay;
  final String? defaultTimezone;
  final List<int>? reportReminderDelaysMinutes;
  final int? reportDeadlineMinutes;
  final bool requiresServiceReport;

  const WeeklyTemplateModel({
    required this.id,
    this.branchId,
    required this.activityType,
    required this.title,
    this.weekday,
    this.localStartTime,
    this.localClosingTime,
    this.overnightEndsNextDay = false,
    this.defaultTimezone,
    this.reportReminderDelaysMinutes,
    this.reportDeadlineMinutes,
    this.requiresServiceReport = false,
  });

  factory WeeklyTemplateModel.fromJson(Map<String, dynamic> json) {
    return WeeklyTemplateModel(
      id: (json['id'] ?? '') as String,
      branchId: json['branchId'] as String?,
      activityType: (json['activityType'] ?? 'sunday_service') as String,
      title: (json['title'] ?? 'Service') as String,
      weekday: json['weekday'] as String?,
      localStartTime: json['localStartTime'] as String?,
      localClosingTime: json['localClosingTime'] as String?,
      overnightEndsNextDay: (json['overnightEndsNextDay'] as bool?) ?? false,
      defaultTimezone: json['defaultTimezone'] as String?,
      reportReminderDelaysMinutes: (json['reportReminderDelaysMinutes'] as List<dynamic>?)
          ?.map((e) => (e as num).toInt())
          .toList(),
      reportDeadlineMinutes: (json['reportDeadlineMinutes'] as num?)?.toInt(),
      requiresServiceReport: (json['requiresServiceReport'] as bool?) ?? false,
    );
  }
}

class ReminderStagePreview {
  final String stageKey;
  final int delayMinutes;
  final String label;
  final String triggerAtUtc;
  final String triggerAtLocal;

  const ReminderStagePreview({
    required this.stageKey,
    required this.delayMinutes,
    required this.label,
    required this.triggerAtUtc,
    required this.triggerAtLocal,
  });

  factory ReminderStagePreview.fromJson(Map<String, dynamic> json) {
    return ReminderStagePreview(
      stageKey: (json['stageKey'] ?? '') as String,
      delayMinutes: ((json['delayMinutes'] as num?) ?? 0).toInt(),
      label: (json['label'] ?? '') as String,
      triggerAtUtc: (json['triggerAtUtc'] ?? '') as String,
      triggerAtLocal: (json['triggerAtLocal'] ?? '') as String,
    );
  }
}

class ServiceSchedulePreview {
  final bool valid;
  final String? validationError;
  final String scheduleStatus;
  final String timezone;
  final String? serviceDateLocal;
  final String? closingDateLocal;
  final String? localStartTime;
  final String? localClosingTime;
  final bool overnightEndsNextDay;
  final String? startsAtUtc;
  final String? endsAtUtc;
  final String? startsAtLocal;
  final String? endsAtLocal;
  final bool canGenerateReminders;
  final String? remindersSuppressedReason;
  final List<int> delaysMinutes;
  final int deadlineMinutes;
  final String deadlineLabel;
  final String? deadlineAtUtc;
  final String? deadlineAtLocal;
  final List<ReminderStagePreview> stages;
  final bool useActualClosingForReminders;

  const ServiceSchedulePreview({
    required this.valid,
    this.validationError,
    required this.scheduleStatus,
    required this.timezone,
    this.serviceDateLocal,
    this.closingDateLocal,
    this.localStartTime,
    this.localClosingTime,
    this.overnightEndsNextDay = false,
    this.startsAtUtc,
    this.endsAtUtc,
    this.startsAtLocal,
    this.endsAtLocal,
    this.canGenerateReminders = false,
    this.remindersSuppressedReason,
    this.delaysMinutes = const [15, 120, 300],
    this.deadlineMinutes = 360,
    this.deadlineLabel = '6 hours after closing',
    this.deadlineAtUtc,
    this.deadlineAtLocal,
    this.stages = const [],
    this.useActualClosingForReminders = false,
  });

  factory ServiceSchedulePreview.fromJson(Map<String, dynamic> json) {
    final p = (json['preview'] as Map<String, dynamic>?) ?? json;
    return ServiceSchedulePreview(
      valid: (json['valid'] as bool?) ?? (p['valid'] as bool?) ?? true,
      validationError: (json['validationError'] ?? p['validationError']) as String?,
      scheduleStatus: (p['scheduleStatus'] ?? 'draft') as String,
      timezone: (p['timezone'] ?? 'UTC') as String,
      serviceDateLocal: p['serviceDateLocal'] as String?,
      closingDateLocal: p['closingDateLocal'] as String?,
      localStartTime: p['localStartTime'] as String?,
      localClosingTime: p['localClosingTime'] as String?,
      overnightEndsNextDay: (p['overnightEndsNextDay'] as bool?) ?? false,
      startsAtUtc: p['startsAtUtc'] as String?,
      endsAtUtc: p['endsAtUtc'] as String?,
      startsAtLocal: p['startsAtLocal'] as String?,
      endsAtLocal: p['endsAtLocal'] as String?,
      canGenerateReminders: (p['canGenerateReminders'] as bool?) ?? false,
      remindersSuppressedReason: p['remindersSuppressedReason'] as String?,
      delaysMinutes: ((p['delaysMinutes'] as List<dynamic>?) ?? const [15, 120, 300])
          .map((e) => (e as num).toInt())
          .toList(),
      deadlineMinutes: ((p['deadlineMinutes'] as num?) ?? 360).toInt(),
      deadlineLabel: (p['deadlineLabel'] ?? '') as String,
      deadlineAtUtc: p['deadlineAtUtc'] as String?,
      deadlineAtLocal: p['deadlineAtLocal'] as String?,
      stages: ((p['stages'] as List<dynamic>?) ?? const [])
          .map((e) => ReminderStagePreview.fromJson(e as Map<String, dynamic>))
          .toList(),
      useActualClosingForReminders: (p['useActualClosingForReminders'] as bool?) ?? false,
    );
  }
}

class ServiceReminderItem {
  final String id;
  final String section;
  final String stageKey;
  final String kind;
  final String? targetUid;
  final String scheduledForUtc;
  final String? dueAtUtc;
  final String status;
  final String? reasonText;
  final String? sentAt;

  const ServiceReminderItem({
    required this.id,
    required this.section,
    required this.stageKey,
    required this.kind,
    this.targetUid,
    required this.scheduledForUtc,
    this.dueAtUtc,
    required this.status,
    this.reasonText,
    this.sentAt,
  });

  factory ServiceReminderItem.fromJson(Map<String, dynamic> json) {
    return ServiceReminderItem(
      id: (json['id'] ?? '') as String,
      section: (json['section'] ?? 'ministry') as String,
      stageKey: (json['stageKey'] ?? 'stage_1') as String,
      kind: (json['kind'] ?? 'data_entry') as String,
      targetUid: json['targetUid'] as String?,
      scheduledForUtc: (json['scheduledForUtc'] ?? '') as String,
      dueAtUtc: json['dueAtUtc'] as String?,
      status: (json['status'] ?? 'pending') as String,
      reasonText: json['reasonText'] as String?,
      sentAt: json['sentAt'] as String?,
    );
  }
}

class ServiceReportHistoryItem {
  final String id;
  final String section;
  final String action;
  final String actorUid;
  final String? previousStatus;
  final String newStatus;
  final String? reason;
  final String? dueAt;
  final String createdAt;

  const ServiceReportHistoryItem({
    required this.id,
    required this.section,
    required this.action,
    required this.actorUid,
    this.previousStatus,
    required this.newStatus,
    this.reason,
    this.dueAt,
    required this.createdAt,
  });

  factory ServiceReportHistoryItem.fromJson(Map<String, dynamic> json) {
    return ServiceReportHistoryItem(
      id: (json['id'] ?? '') as String,
      section: (json['section'] ?? 'overall') as String,
      action: (json['action'] ?? '') as String,
      actorUid: (json['actorUid'] ?? '') as String,
      previousStatus: json['previousStatus'] as String?,
      newStatus: (json['newStatus'] ?? '') as String,
      reason: json['reason'] as String?,
      dueAt: json['dueAt'] as String?,
      createdAt: (json['createdAt'] ?? '') as String,
    );
  }
}

class LinkedFirstTimerItem {
  final String careCaseId;
  final String personId;
  final String deadlineAt;
  final String status;

  const LinkedFirstTimerItem({
    required this.careCaseId,
    required this.personId,
    required this.deadlineAt,
    required this.status,
  });

  factory LinkedFirstTimerItem.fromJson(Map<String, dynamic> json) {
    return LinkedFirstTimerItem(
      careCaseId: (json['careCaseId'] ?? '') as String,
      personId: (json['personId'] ?? '') as String,
      deadlineAt: (json['deadlineAt'] ?? '') as String,
      status: (json['status'] ?? 'open') as String,
    );
  }
}

class OfferingEntrySummary {
  final String id;
  final String currency;
  final int amountMinor;
  final String description;
  final String status;

  const OfferingEntrySummary({
    required this.id,
    required this.currency,
    required this.amountMinor,
    required this.description,
    required this.status,
  });

  factory OfferingEntrySummary.fromJson(Map<String, dynamic> json) {
    final rawMinor = json['amountMinor'];
    final minor = rawMinor is num ? rawMinor.toInt() : int.tryParse('${rawMinor ?? 0}') ?? 0;
    return OfferingEntrySummary(
      id: (json['id'] ?? '') as String,
      currency: (json['currency'] ?? 'GHS') as String,
      amountMinor: minor,
      description: (json['description'] ?? 'Offering entry') as String,
      status: (json['status'] ?? 'draft') as String,
    );
  }
}

class FinanceConfidentialSummary {
  final bool restricted;
  final String status;
  final int? offeringTotalMinor;
  final String? offeringCurrency;
  final List<OfferingEntrySummary> offeringEntries;

  const FinanceConfidentialSummary({
    required this.restricted,
    required this.status,
    this.offeringTotalMinor,
    this.offeringCurrency,
    this.offeringEntries = const [],
  });

  factory FinanceConfidentialSummary.fromJson(Map<String, dynamic> json) {
    final rawTotal = json['offeringTotalMinor'];
    return FinanceConfidentialSummary(
      restricted: (json['restricted'] as bool?) ?? true,
      status: (json['status'] ?? 'draft') as String,
      offeringTotalMinor: rawTotal == null
          ? null
          : (rawTotal is num ? rawTotal.toInt() : int.tryParse('$rawTotal')),
      offeringCurrency: json['offeringCurrency'] as String?,
      offeringEntries: ((json['offeringEntries'] as List<dynamic>?) ?? const [])
          .map((e) => OfferingEntrySummary.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class SundayReportPermissions {
  final bool canEditAttendance;
  final bool canEditMinistry;
  final bool canEditFinance;
  final bool canReviewAttendanceAndMinistry;
  final bool canApproveFinance;

  const SundayReportPermissions({
    this.canEditAttendance = false,
    this.canEditMinistry = false,
    this.canEditFinance = false,
    this.canReviewAttendanceAndMinistry = false,
    this.canApproveFinance = false,
  });

  factory SundayReportPermissions.fromJson(Map<String, dynamic> json) {
    return SundayReportPermissions(
      canEditAttendance: (json['canEditAttendance'] as bool?) ?? false,
      canEditMinistry: (json['canEditMinistry'] as bool?) ?? false,
      canEditFinance: (json['canEditFinance'] as bool?) ?? false,
      canReviewAttendanceAndMinistry: (json['canReviewAttendanceAndMinistry'] as bool?) ?? false,
      canApproveFinance: (json['canApproveFinance'] as bool?) ?? false,
    );
  }
}

class ActivityReportPolicyModel {
  final String activityType;
  final List<String> applicableSections;
  final bool requireAttendance;
  final bool requireMinistryNotes;
  final bool includeFirstTimers;
  final bool includeDecisionsForChrist;
  final bool includeOfferings;
  final bool includeOutreachSummary;

  const ActivityReportPolicyModel({
    required this.activityType,
    this.applicableSections = const ['attendance', 'ministry'],
    this.requireAttendance = true,
    this.requireMinistryNotes = true,
    this.includeFirstTimers = false,
    this.includeDecisionsForChrist = false,
    this.includeOfferings = false,
    this.includeOutreachSummary = false,
  });

  factory ActivityReportPolicyModel.forType(String activityType) {
    final norm = activityType.trim().toLowerCase();
    if (norm == 'sunday_service' || norm == 'midweek_service') {
      return ActivityReportPolicyModel(
        activityType: norm,
        applicableSections: const ['attendance', 'ministry', 'finance'],
        requireAttendance: true,
        requireMinistryNotes: true,
        includeFirstTimers: true,
        includeDecisionsForChrist: true,
        includeOfferings: true,
        includeOutreachSummary: false,
      );
    }
    if (norm == 'outreach') {
      return const ActivityReportPolicyModel(
        activityType: 'outreach',
        applicableSections: ['attendance', 'ministry'],
        includeFirstTimers: true,
        includeDecisionsForChrist: true,
        includeOfferings: false,
        includeOutreachSummary: true,
      );
    }
    if (norm == 'bible_study') {
      return const ActivityReportPolicyModel(
        activityType: 'bible_study',
        applicableSections: ['attendance', 'ministry'],
        includeFirstTimers: true,
        includeDecisionsForChrist: true,
      );
    }
    if (norm == 'morning_prayer' || norm == 'evening_prayer') {
      return ActivityReportPolicyModel(
        activityType: norm,
        applicableSections: const ['attendance', 'ministry'],
        includeFirstTimers: true,
      );
    }
    if (norm == 'rehearsal' ||
        norm == 'choir_rehearsal' ||
        norm == 'leadership_meeting' ||
        norm == 'training' ||
        norm == 'member_care_calls' ||
        norm == 'member_visits') {
      return ActivityReportPolicyModel(
        activityType: norm,
        applicableSections: const ['attendance', 'ministry'],
      );
    }
    return ActivityReportPolicyModel(
      activityType: norm.isEmpty ? 'custom_meeting' : norm,
      applicableSections: const ['attendance', 'ministry'],
      includeFirstTimers: true,
    );
  }

  factory ActivityReportPolicyModel.fromJson(
    Map<String, dynamic>? json, {
    String fallbackActivityType = 'sunday_service',
  }) {
    if (json == null || json.isEmpty) {
      return ActivityReportPolicyModel.forType(fallbackActivityType);
    }
    return ActivityReportPolicyModel(
      activityType: (json['activityType'] ?? fallbackActivityType) as String,
      applicableSections: ((json['applicableSections'] as List<dynamic>?) ?? const ['attendance', 'ministry'])
          .map((e) => e.toString())
          .toList(),
      requireAttendance: (json['requireAttendance'] as bool?) ?? true,
      requireMinistryNotes: (json['requireMinistryNotes'] as bool?) ?? true,
      includeFirstTimers: (json['includeFirstTimers'] as bool?) ?? false,
      includeDecisionsForChrist: (json['includeDecisionsForChrist'] as bool?) ?? false,
      includeOfferings: (json['includeOfferings'] as bool?) ?? false,
      includeOutreachSummary: (json['includeOutreachSummary'] as bool?) ?? false,
    );
  }
}

class SundayServiceReportData {
  final String activityId;
  final String activityType;
  final String title;
  final String branchId;
  final String timezone;
  final String? serviceDateLocal;
  final String? closingDateLocal;
  final String? localStartTime;
  final String? localClosingTime;
  final String? reportDeadlineAt;
  final String scheduleStatus;
  final String? cancelledAt;
  final String? actualStartsAt;
  final String? actualClosingAt;
  final String? serviceRecorderUid;
  final String? actingServiceRecorderUid;
  final String? attendanceOwnerUid;
  final String? financeOwnerUid;
  final String? reviewerUid;

  final String attendanceSectionStatus;
  final String ministrySectionStatus;
  final String financeSectionStatus;
  final String overallStatus;
  final bool confirmedZeroAttendance;
  final bool confirmedZeroFirstTimers;
  final bool confirmedZeroDecisions;
  final bool confirmedZeroOffering;
  final String? serviceNotes;
  final String? returnReason;
  final String? returnedSection;
  final String? correctionDueAt;
  final String? offeringJournalEntryId;

  final int identifiedPresentCount;
  final int anonymousHeadcount;
  final int firstTimersCount;
  final int decisionsCount;
  final int invitationsCount;

  final List<LinkedFirstTimerItem> linkedFirstTimers;
  final FinanceConfidentialSummary financeConfidential;
  final SundayReportPermissions permissions;
  final ActivityReportPolicyModel reportPolicy;
  final List<ServiceReportHistoryItem> history;
  final List<ServiceReminderItem> reminders;

  const SundayServiceReportData({
    required this.activityId,
    this.activityType = 'sunday_service',
    required this.title,
    required this.branchId,
    required this.timezone,
    this.serviceDateLocal,
    this.closingDateLocal,
    this.localStartTime,
    this.localClosingTime,
    this.reportDeadlineAt,
    this.scheduleStatus = 'published',
    this.cancelledAt,
    this.actualStartsAt,
    this.actualClosingAt,
    this.serviceRecorderUid,
    this.actingServiceRecorderUid,
    this.attendanceOwnerUid,
    this.financeOwnerUid,
    this.reviewerUid,
    this.attendanceSectionStatus = 'draft',
    this.ministrySectionStatus = 'draft',
    this.financeSectionStatus = 'draft',
    this.overallStatus = 'draft',
    this.confirmedZeroAttendance = false,
    this.confirmedZeroFirstTimers = false,
    this.confirmedZeroDecisions = false,
    this.confirmedZeroOffering = false,
    this.serviceNotes,
    this.returnReason,
    this.returnedSection,
    this.correctionDueAt,
    this.offeringJournalEntryId,
    this.identifiedPresentCount = 0,
    this.anonymousHeadcount = 0,
    this.firstTimersCount = 0,
    this.decisionsCount = 0,
    this.invitationsCount = 0,
    this.linkedFirstTimers = const [],
    required this.financeConfidential,
    required this.permissions,
    this.reportPolicy = const ActivityReportPolicyModel(
      activityType: 'sunday_service',
      applicableSections: ['attendance', 'ministry', 'finance'],
      includeFirstTimers: true,
      includeDecisionsForChrist: true,
      includeOfferings: true,
    ),
    this.history = const [],
    this.reminders = const [],
  });

  factory SundayServiceReportData.fromJson(Map<String, dynamic> json) {
    final act = (json['activity'] as Map<String, dynamic>?) ?? const {};
    final rep = (json['report'] as Map<String, dynamic>?) ?? const {};
    final counts = (json['canonicalCounts'] as Map<String, dynamic>?) ?? const {};
    final fin = (json['financeConfidential'] as Map<String, dynamic>?) ?? const {};
    final perm = (json['permissions'] as Map<String, dynamic>?) ?? const {};
    final actType = (act['activityType'] ?? 'sunday_service') as String;

    return SundayServiceReportData(
      activityId: (act['id'] ?? rep['activityInstanceId'] ?? '') as String,
      activityType: actType,
      title: (act['title'] ?? 'Service') as String,
      branchId: (act['branchId'] ?? rep['branchId'] ?? '') as String,
      timezone: (act['timezone'] ?? 'UTC') as String,
      serviceDateLocal: act['serviceDateLocal'] as String?,
      closingDateLocal: act['closingDateLocal'] as String?,
      localStartTime: act['localStartTime'] as String?,
      localClosingTime: act['localClosingTime'] as String?,
      reportDeadlineAt: act['reportDeadlineAt'] as String?,
      scheduleStatus: (act['scheduleStatus'] ?? 'published') as String,
      cancelledAt: act['cancelledAt'] as String?,
      actualStartsAt: act['actualStartsAt'] as String?,
      actualClosingAt: act['actualClosingAt'] as String?,
      serviceRecorderUid: act['serviceRecorderUid'] as String?,
      actingServiceRecorderUid: act['actingServiceRecorderUid'] as String?,
      attendanceOwnerUid: act['attendanceOwnerUid'] as String?,
      financeOwnerUid: act['financeOwnerUid'] as String?,
      reviewerUid: act['reviewerUid'] as String?,
      attendanceSectionStatus: (rep['attendanceSectionStatus'] ?? 'draft') as String,
      ministrySectionStatus: (rep['ministrySectionStatus'] ?? 'draft') as String,
      financeSectionStatus: (rep['financeSectionStatus'] ?? 'draft') as String,
      overallStatus: (rep['overallStatus'] ?? 'draft') as String,
      confirmedZeroAttendance: (rep['confirmedZeroAttendance'] as bool?) ?? false,
      confirmedZeroFirstTimers: (rep['confirmedZeroFirstTimers'] as bool?) ?? false,
      confirmedZeroDecisions: (rep['confirmedZeroDecisions'] as bool?) ?? false,
      confirmedZeroOffering: (rep['confirmedZeroOffering'] as bool?) ?? false,
      serviceNotes: rep['serviceNotes'] as String?,
      returnReason: rep['returnReason'] as String?,
      returnedSection: rep['returnedSection'] as String?,
      correctionDueAt: rep['correctionDueAt'] as String?,
      offeringJournalEntryId: rep['offeringJournalEntryId'] as String?,
      identifiedPresentCount: ((counts['identifiedPresentCount'] as num?) ?? 0).toInt(),
      anonymousHeadcount: ((counts['anonymousHeadcount'] as num?) ?? 0).toInt(),
      firstTimersCount: ((counts['firstTimersCount'] as num?) ?? 0).toInt(),
      decisionsCount: ((counts['decisionsCount'] as num?) ?? 0).toInt(),
      invitationsCount: ((counts['invitationsCount'] as num?) ?? 0).toInt(),
      linkedFirstTimers: ((json['linkedFirstTimers'] as List<dynamic>?) ?? const [])
          .map((e) => LinkedFirstTimerItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      financeConfidential: FinanceConfidentialSummary.fromJson(fin),
      permissions: SundayReportPermissions.fromJson(perm),
      reportPolicy: ActivityReportPolicyModel.fromJson(
        json['reportPolicy'] as Map<String, dynamic>?,
        fallbackActivityType: actType,
      ),
      history: ((json['history'] as List<dynamic>?) ?? const [])
          .map((e) => ServiceReportHistoryItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      reminders: ((json['reminders'] as List<dynamic>?) ?? const [])
          .map((e) => ServiceReminderItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class AssignedServiceTask {
  final String activityInstanceId;
  final String title;
  final String branchId;
  final String section;
  final String sectionStatus;
  final String timezone;
  final String? reportDeadlineAt;
  final bool overdue;
  final String? returnReason;
  final String? correctionDueAt;
  final String deepLink;

  const AssignedServiceTask({
    required this.activityInstanceId,
    required this.title,
    required this.branchId,
    required this.section,
    required this.sectionStatus,
    required this.timezone,
    this.reportDeadlineAt,
    this.overdue = false,
    this.returnReason,
    this.correctionDueAt,
    required this.deepLink,
  });

  factory AssignedServiceTask.fromJson(Map<String, dynamic> json) {
    return AssignedServiceTask(
      activityInstanceId: (json['activityInstanceId'] ?? '') as String,
      title: (json['title'] ?? 'Service') as String,
      branchId: (json['branchId'] ?? '') as String,
      section: (json['section'] ?? 'ministry') as String,
      sectionStatus: (json['sectionStatus'] ?? 'draft') as String,
      timezone: (json['timezone'] ?? 'UTC') as String,
      reportDeadlineAt: json['reportDeadlineAt'] as String?,
      overdue: (json['overdue'] as bool?) ?? false,
      returnReason: json['returnReason'] as String?,
      correctionDueAt: json['correctionDueAt'] as String?,
      deepLink: (json['deepLink'] ?? '') as String,
    );
  }
}

class ServiceReportOversightItem {
  final String activityInstanceId;
  final String title;
  final String branchId;
  final String? serviceDateLocal;
  final String? localStartTime;
  final String? localClosingTime;
  final String timezone;
  final String? reportDeadlineAt;
  final bool overdue;
  final String attendanceSectionStatus;
  final String ministrySectionStatus;
  final String financeSectionStatus;
  final String overallStatus;
  final String deepLink;

  const ServiceReportOversightItem({
    required this.activityInstanceId,
    required this.title,
    required this.branchId,
    this.serviceDateLocal,
    this.localStartTime,
    this.localClosingTime,
    required this.timezone,
    this.reportDeadlineAt,
    this.overdue = false,
    required this.attendanceSectionStatus,
    required this.ministrySectionStatus,
    required this.financeSectionStatus,
    required this.overallStatus,
    required this.deepLink,
  });

  factory ServiceReportOversightItem.fromJson(Map<String, dynamic> json) {
    return ServiceReportOversightItem(
      activityInstanceId: (json['activityInstanceId'] ?? '') as String,
      title: (json['title'] ?? 'Service') as String,
      branchId: (json['branchId'] ?? '') as String,
      serviceDateLocal: json['serviceDateLocal'] as String?,
      localStartTime: json['localStartTime'] as String?,
      localClosingTime: json['localClosingTime'] as String?,
      timezone: (json['timezone'] ?? 'UTC') as String,
      reportDeadlineAt: json['reportDeadlineAt'] as String?,
      overdue: (json['overdue'] as bool?) ?? false,
      attendanceSectionStatus: (json['attendanceSectionStatus'] ?? 'draft') as String,
      ministrySectionStatus: (json['ministrySectionStatus'] ?? 'draft') as String,
      financeSectionStatus: (json['financeSectionStatus'] ?? 'draft') as String,
      overallStatus: (json['overallStatus'] ?? 'draft') as String,
      deepLink: (json['deepLink'] ?? '') as String,
    );
  }
}

class AppNotificationItem {
  final String id;
  final String kind;
  final String title;
  final String bodyPreview;
  final String deepLinkRoute;
  final bool isRead;
  final String createdAt;
  final String? sourceEntityType;
  final String? sourceEntityId;

  const AppNotificationItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.bodyPreview,
    required this.deepLinkRoute,
    this.isRead = false,
    required this.createdAt,
    this.sourceEntityType,
    this.sourceEntityId,
  });

  factory AppNotificationItem.fromJson(Map<String, dynamic> json) {
    return AppNotificationItem(
      id: (json['id'] ?? '') as String,
      kind: (json['kind'] ?? 'info') as String,
      title: (json['title'] ?? 'Notification') as String,
      bodyPreview: (json['bodyPreview'] ?? '') as String,
      deepLinkRoute: (json['deepLinkRoute'] ?? '/today') as String,
      isRead: (json['isRead'] as bool?) ?? false,
      createdAt: (json['createdAt'] ?? '') as String,
      sourceEntityType: json['sourceEntityType'] as String?,
      sourceEntityId: json['sourceEntityId'] as String?,
    );
  }
}
