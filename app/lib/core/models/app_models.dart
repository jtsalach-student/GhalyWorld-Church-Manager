import 'service_schedule_models.dart';
export 'service_schedule_models.dart';

class WorkspaceMembership {
  final String tenantId;
  final String tenantName;
  final String slug;
  final String defaultCurrency;
  final String defaultTimezone;
  final bool isTenantOwner;
  final List<String> roles;

  const WorkspaceMembership({
    required this.tenantId,
    required this.tenantName,
    required this.slug,
    required this.defaultCurrency,
    required this.defaultTimezone,
    required this.isTenantOwner,
    required this.roles,
  });

  factory WorkspaceMembership.fromJson(Map<String, dynamic> json) {
    final tenant = json['tenant'] as Map<String, dynamic>? ?? json;
    return WorkspaceMembership(
      tenantId: (json['tenantId'] ?? tenant['id'] ?? '') as String,
      tenantName: (tenant['name'] ?? json['tenantName'] ?? 'Church') as String,
      slug: (tenant['slug'] ?? '') as String,
      defaultCurrency: (tenant['defaultCurrency'] ?? 'GHS') as String,
      defaultTimezone: (tenant['defaultTimezone'] ?? 'Africa/Accra') as String,
      isTenantOwner: json['isTenantOwner'] == true,
      roles: (json['roles'] as List<dynamic>? ?? const []).map((e) => e.toString()).toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'tenantId': tenantId,
      'tenantName': tenantName,
      'slug': slug,
      'defaultCurrency': defaultCurrency,
      'defaultTimezone': defaultTimezone,
      'isTenantOwner': isTenantOwner,
      'roles': roles,
    };
  }
}

class BranchModel {
  final String id;
  final String name;
  final String code;
  final String timezone;
  final String currency;
  final String? address;
  final bool isPrimary;
  final String? defaultServiceRecorderUid;
  final String? actingServiceRecorderUid;
  final List<int>? defaultReportReminderDelaysMinutes;
  final int? defaultReportDeadlineMinutes;
  final bool? useActualClosingForReminders;

  const BranchModel({
    required this.id,
    required this.name,
    required this.code,
    required this.timezone,
    required this.currency,
    this.address,
    this.isPrimary = false,
    this.defaultServiceRecorderUid,
    this.actingServiceRecorderUid,
    this.defaultReportReminderDelaysMinutes,
    this.defaultReportDeadlineMinutes,
    this.useActualClosingForReminders,
  });

  factory BranchModel.fromJson(Map<String, dynamic> json) {
    return BranchModel(
      id: json['id'] as String,
      name: (json['name'] ?? '') as String,
      code: (json['code'] ?? '') as String,
      timezone: (json['timezone'] ?? 'Africa/Accra') as String,
      currency: (json['currency'] ?? 'GHS') as String,
      address: json['address'] as String?,
      isPrimary: json['isPrimary'] == true,
      defaultServiceRecorderUid: json['defaultServiceRecorderUid'] as String?,
      actingServiceRecorderUid: json['actingServiceRecorderUid'] as String?,
      defaultReportReminderDelaysMinutes:
          (json['defaultReportReminderDelaysMinutes'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList(),
      defaultReportDeadlineMinutes:
          (json['defaultReportDeadlineMinutes'] as num?)?.toInt(),
      useActualClosingForReminders: json['useActualClosingForReminders'] as bool?,
    );
  }
}

class TenantContextModel {
  final String tenantId;
  final String name;
  final String slug;
  final String defaultCurrency;
  final String defaultTimezone;
  final int firstTimerHoursPolicy;
  final bool requireTwoPersonFinanceApproval;
  final String subscriptionPlanCode;
  final bool isTenantOwner;
  final bool isPlatformAdmin;
  final bool isSeniorPastor;
  final String primaryRole;
  final List<BranchModel> branches;
  final List<String> authorizedBranchIds;
  final List<WeeklyTemplateModel> weeklyTemplates;
  final List<StaffMemberModel> staffDirectory;
  final Map<String, bool> enabledModules;
  final Map<String, bool> capabilities;
  final List<int> defaultReportReminderDelaysMinutes;
  final int defaultReportDeadlineMinutes;
  final bool useActualClosingForReminders;
  final bool firstLoginSetupCompleted;

  const TenantContextModel({
    required this.tenantId,
    required this.name,
    required this.slug,
    required this.defaultCurrency,
    required this.defaultTimezone,
    required this.firstTimerHoursPolicy,
    required this.requireTwoPersonFinanceApproval,
    required this.subscriptionPlanCode,
    required this.isTenantOwner,
    required this.isPlatformAdmin,
    this.isSeniorPastor = false,
    required this.primaryRole,
    required this.branches,
    this.authorizedBranchIds = const [],
    this.weeklyTemplates = const [],
    this.staffDirectory = const [],
    required this.enabledModules,
    required this.capabilities,
    this.defaultReportReminderDelaysMinutes = const [15, 120, 300],
    this.defaultReportDeadlineMinutes = 360,
    this.useActualClosingForReminders = false,
    this.firstLoginSetupCompleted = true,
  });

  bool can(String capability) => capabilities[capability] == true;
  bool moduleEnabled(String key) => enabledModules[key] == true;
  bool get canConfigureChurchDefaults =>
      isSeniorPastor || isTenantOwner || primaryRole == 'senior_pastor';

  List<int> effectiveDelaysForBranch(String? branchId) {
    if (branchId != null) {
      for (final b in branches) {
        if (b.id == branchId && b.defaultReportReminderDelaysMinutes != null && b.defaultReportReminderDelaysMinutes!.isNotEmpty) {
          return b.defaultReportReminderDelaysMinutes!;
        }
      }
    }
    return defaultReportReminderDelaysMinutes;
  }

  int effectiveDeadlineForBranch(String? branchId) {
    if (branchId != null) {
      for (final b in branches) {
        if (b.id == branchId && b.defaultReportDeadlineMinutes != null) {
          return b.defaultReportDeadlineMinutes!;
        }
      }
    }
    return defaultReportDeadlineMinutes;
  }

  bool effectiveUseActualClosingForBranch(String? branchId) {
    if (branchId != null) {
      for (final b in branches) {
        if (b.id == branchId && b.useActualClosingForReminders != null) {
          return b.useActualClosingForReminders!;
        }
      }
    }
    return useActualClosingForReminders;
  }

  factory TenantContextModel.fromJson(Map<String, dynamic> json) {
    final t = json['tenant'] as Map<String, dynamic>? ?? json;
    final branchesJson = json['branches'] as List<dynamic>? ?? const [];
    final templatesJson = json['weeklyTemplates'] as List<dynamic>? ?? const [];
    final staffJson = json['staffDirectory'] as List<dynamic>? ?? const [];
    final authBranchesJson = json['authorizedBranchIds'] as List<dynamic>? ?? const [];
    final rawMods = json['enabledModules'];
    final modsMap = <String, bool>{};
    if (rawMods is List) {
      for (final m in rawMods) {
        if (m is Map<String, dynamic>) {
          modsMap[(m['moduleKey'] ?? '') as String] = m['isEnabled'] == true;
        }
      }
    } else if (rawMods is Map) {
      rawMods.forEach((k, v) {
        modsMap[k.toString()] = v == true;
      });
    }
    final capsRaw = json['capabilities'] as Map<String, dynamic>? ?? {};
    final capsMap = capsRaw.map((k, v) => MapEntry(k, v == true));
    final parsedDelays = (t['defaultReportReminderDelaysMinutes'] as List<dynamic>?)
            ?.map((e) => (e as num).toInt())
            .toList() ??
        const [15, 120, 300];
    return TenantContextModel(
      tenantId: (t['id'] ?? '') as String,
      name: (t['name'] ?? 'Church') as String,
      slug: (t['slug'] ?? '') as String,
      defaultCurrency: (t['defaultCurrency'] ?? 'GHS') as String,
      defaultTimezone: (t['defaultTimezone'] ?? 'Africa/Accra') as String,
      firstTimerHoursPolicy: (t['firstTimerHoursPolicy'] as num?)?.toInt() ?? 48,
      requireTwoPersonFinanceApproval: t['requireTwoPersonFinanceApproval'] != false,
      subscriptionPlanCode: (t['subscriptionPlanCode'] ?? 'pilot') as String,
      isTenantOwner: json['isTenantOwner'] == true,
      isPlatformAdmin: json['isPlatformAdmin'] == true,
      isSeniorPastor: json['isSeniorPastor'] == true || json['primaryRole'] == 'senior_pastor',
      primaryRole: (json['primaryRole'] ?? 'member') as String,
      branches: branchesJson.map((e) => BranchModel.fromJson(e as Map<String, dynamic>)).toList(),
      authorizedBranchIds: authBranchesJson.cast<String>(),
      weeklyTemplates: templatesJson
          .map((e) => WeeklyTemplateModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      staffDirectory: staffJson
          .map((e) => StaffMemberModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      enabledModules: modsMap,
      capabilities: capsMap,
      defaultReportReminderDelaysMinutes: parsedDelays,
      defaultReportDeadlineMinutes:
          (t['defaultReportDeadlineMinutes'] as num?)?.toInt() ?? 360,
      useActualClosingForReminders: t['useActualClosingForReminders'] == true,
      firstLoginSetupCompleted: t['firstLoginSetupCompleted'] != false,
    );
  }
}

class MetricPayload {
  final String metricId;
  final String displayName;
  final int numerator;
  final int? denominator;
  final double? percentage;
  final String displaySummary;
  final String completenessStatus;
  final List<String> incompleteReasons;
  final Map<String, dynamic> disclosures;
  final String dataAsOfUtc;
  final String branchTimezone;
  final String drilldownRoute;

  const MetricPayload({
    required this.metricId,
    required this.displayName,
    required this.numerator,
    this.denominator,
    this.percentage,
    required this.displaySummary,
    required this.completenessStatus,
    required this.incompleteReasons,
    required this.disclosures,
    required this.dataAsOfUtc,
    required this.branchTimezone,
    required this.drilldownRoute,
  });

  factory MetricPayload.fromJson(Map<String, dynamic> json) {
    return MetricPayload(
      metricId: (json['metricId'] ?? '') as String,
      displayName: (json['displayName'] ?? '') as String,
      numerator: (json['numerator'] as num?)?.toInt() ?? 0,
      denominator: (json['denominator'] as num?)?.toInt(),
      percentage: (json['percentage'] as num?)?.toDouble(),
      displaySummary: (json['displaySummary'] ?? '') as String,
      completenessStatus: (json['completenessStatus'] ?? 'complete') as String,
      incompleteReasons: (json['incompleteReasons'] as List<dynamic>? ?? const []).map((e) => e.toString()).toList(),
      disclosures: (json['disclosures'] as Map<String, dynamic>? ?? const {}),
      dataAsOfUtc: (json['dataAsOfUtc'] ?? '') as String,
      branchTimezone: (json['branchTimezone'] ?? 'Africa/Accra') as String,
      drilldownRoute: (json['drilldownRoute'] ?? '/reports') as String,
    );
  }
}

class CareCaseItem {
  final String id;
  final String branchId;
  final String personId;
  final String personName;
  final String? phoneE164;
  final String caseType;
  final String firstAttendedAt;
  final String deadlineAt;
  final String localDeadline;
  final String bucket;
  final String status;
  final String visitStatus;
  final String? visitExceptionReason;
  final String? ownerUid;

  const CareCaseItem({
    required this.id,
    required this.branchId,
    required this.personId,
    required this.personName,
    this.phoneE164,
    required this.caseType,
    required this.firstAttendedAt,
    required this.deadlineAt,
    required this.localDeadline,
    required this.bucket,
    required this.status,
    required this.visitStatus,
    this.visitExceptionReason,
    this.ownerUid,
  });

  factory CareCaseItem.fromJson(Map<String, dynamic> json) {
    return CareCaseItem(
      id: json['id'] as String,
      branchId: (json['branchId'] ?? '') as String,
      personId: (json['personId'] ?? '') as String,
      personName: (json['personName'] ?? 'Person') as String,
      phoneE164: json['phoneE164'] as String?,
      caseType: (json['caseType'] ?? 'first_timer_48h') as String,
      firstAttendedAt: (json['firstAttendedAt'] ?? '') as String,
      deadlineAt: (json['deadlineAt'] ?? '') as String,
      localDeadline: (json['localDeadline'] ?? '') as String,
      bucket: (json['bucket'] ?? 'due') as String,
      status: (json['status'] ?? 'open') as String,
      visitStatus: (json['visitStatus'] ?? 'pending_offer') as String,
      visitExceptionReason: json['visitExceptionReason'] as String?,
      ownerUid: json['ownerUid'] as String?,
    );
  }
}

class PersonItem {
  final String id;
  final String primaryBranchId;
  final String fullName;
  final String? preferredName;
  final String? phoneE164;
  final String? email;
  final String contactPreference;
  final String membershipStage;
  final String participationStatus;
  final bool infoNeededFlag;
  final String? currentShepherdPersonId;

  const PersonItem({
    required this.id,
    required this.primaryBranchId,
    required this.fullName,
    this.preferredName,
    this.phoneE164,
    this.email,
    required this.contactPreference,
    required this.membershipStage,
    required this.participationStatus,
    this.infoNeededFlag = false,
    this.currentShepherdPersonId,
  });

  factory PersonItem.fromJson(Map<String, dynamic> json) {
    return PersonItem(
      id: json['id'] as String,
      primaryBranchId: (json['primaryBranchId'] ?? '') as String,
      fullName: (json['fullName'] ?? '') as String,
      preferredName: json['preferredName'] as String?,
      phoneE164: json['phoneE164'] as String?,
      email: json['email'] as String?,
      contactPreference: (json['contactPreference'] ?? 'call') as String,
      membershipStage: (json['membershipStage'] ?? 'member') as String,
      participationStatus: (json['participationStatus'] ?? 'active') as String,
      infoNeededFlag: json['infoNeededFlag'] == true,
      currentShepherdPersonId: json['currentShepherdPersonId'] as String?,
    );
  }
}

class GroupItem {
  final String id;
  final String? branchId;
  final List<String> branchIds;
  final String scopeType;
  final String name;
  final String category;
  final String? purpose;
  final String status;
  final String? normalScheduleSummary;
  final String? normalLocation;
  final bool allowLeaderMemberMgmt;
  final bool allowLeaderCoLeaderAppointment;
  final int memberCount;
  final List<String> leaderUids;
  final List<String> coLeaderUids;

  const GroupItem({
    required this.id,
    this.branchId,
    this.branchIds = const [],
    required this.scopeType,
    required this.name,
    required this.category,
    this.purpose,
    this.status = 'active',
    this.normalScheduleSummary,
    this.normalLocation,
    this.allowLeaderMemberMgmt = true,
    this.allowLeaderCoLeaderAppointment = false,
    required this.memberCount,
    required this.leaderUids,
    this.coLeaderUids = const [],
  });

  factory GroupItem.fromJson(Map<String, dynamic> json) {
    return GroupItem(
      id: json['id'] as String,
      branchId: json['branchId'] as String?,
      branchIds: (json['branchIds'] as List<dynamic>? ?? const []).map((e) => e.toString()).toList(),
      scopeType: (json['scopeType'] ?? 'branch') as String,
      name: (json['name'] ?? '') as String,
      category: (json['category'] ?? 'other') as String,
      purpose: json['purpose'] as String?,
      status: (json['status'] ?? 'active') as String,
      normalScheduleSummary: json['normalScheduleSummary'] as String?,
      normalLocation: json['normalLocation'] as String?,
      allowLeaderMemberMgmt: json['allowLeaderMemberMgmt'] != false,
      allowLeaderCoLeaderAppointment: json['allowLeaderCoLeaderAppointment'] == true,
      memberCount: (json['memberCount'] as num?)?.toInt() ?? 0,
      leaderUids: (json['leaderUids'] as List<dynamic>? ?? const []).map((e) => e.toString()).toList(),
      coLeaderUids: (json['coLeaderUids'] as List<dynamic>? ?? const []).map((e) => e.toString()).toList(),
    );
  }
}

class ActivityItem {
  final String id;
  final String branchId;
  final String? groupId;
  final List<String> participatingGroupIds;
  final String? seriesId;
  final String title;
  final String activityType;
  final String? purpose;
  final String? venueOrRoom;
  final String mode;
  final String startsAt;
  final String endsAt;
  final String timezone;
  final String organizerUid;
  final String status;
  final String scheduleStatus;
  final String? serviceDateLocal;
  final String? closingDateLocal;
  final String? localStartTime;
  final String? localClosingTime;
  final bool overnightEndsNextDay;
  final String recurrencePattern;
  final String? reportDeadlineAt;
  final String? actualStartsAt;
  final String? actualClosingAt;
  final bool? useActualClosingForReminders;
  final String lateEveningPolicy;
  final List<int>? reportReminderDelaysMinutes;
  final int? reportDeadlineMinutes;
  final String? serviceRecorderUid;
  final String? actingServiceRecorderUid;
  final String? attendanceOwnerUid;
  final String? financeOwnerUid;
  final String? reviewerUid;
  final String? cancelledAt;
  final String? cancellationReason;
  final String? notHeldAt;
  final String? notHeldReason;
  final String? attendanceFinalizedAt;
  final int anonymousHeadcount;
  final bool requiresServiceReport;
  final String? reportOverallStatus;
  final String? attendanceSectionStatus;
  final String? ministrySectionStatus;
  final String? financeSectionStatus;

  const ActivityItem({
    required this.id,
    required this.branchId,
    this.groupId,
    this.participatingGroupIds = const [],
    this.seriesId,
    required this.title,
    required this.activityType,
    this.purpose,
    this.venueOrRoom,
    required this.mode,
    required this.startsAt,
    required this.endsAt,
    required this.timezone,
    required this.organizerUid,
    required this.status,
    this.scheduleStatus = 'published',
    this.serviceDateLocal,
    this.closingDateLocal,
    this.localStartTime,
    this.localClosingTime,
    this.overnightEndsNextDay = false,
    this.recurrencePattern = 'none',
    this.reportDeadlineAt,
    this.actualStartsAt,
    this.actualClosingAt,
    this.useActualClosingForReminders,
    this.lateEveningPolicy = 'respect_quiet_hours',
    this.reportReminderDelaysMinutes,
    this.reportDeadlineMinutes,
    this.serviceRecorderUid,
    this.actingServiceRecorderUid,
    this.attendanceOwnerUid,
    this.financeOwnerUid,
    this.reviewerUid,
    this.cancelledAt,
    this.cancellationReason,
    this.notHeldAt,
    this.notHeldReason,
    this.attendanceFinalizedAt,
    this.anonymousHeadcount = 0,
    this.requiresServiceReport = false,
    this.reportOverallStatus,
    this.attendanceSectionStatus,
    this.ministrySectionStatus,
    this.financeSectionStatus,
  });

  bool get isCancelledOrNotHeld =>
      cancelledAt != null ||
      notHeldAt != null ||
      scheduleStatus == 'cancelled' ||
      scheduleStatus == 'not_held' ||
      status == 'cancelled' ||
      status == 'not_held';

  factory ActivityItem.fromJson(Map<String, dynamic> json) {
    final repSummary = json['reportSummary'] as Map<String, dynamic>?;
    return ActivityItem(
      id: json['id'] as String,
      branchId: (json['branchId'] ?? '') as String,
      groupId: json['groupId'] as String?,
      participatingGroupIds: (json['participatingGroupIds'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      seriesId: json['seriesId'] as String?,
      title: (json['title'] ?? '') as String,
      activityType: (json['activityType'] ?? 'meeting') as String,
      purpose: json['purpose'] as String?,
      venueOrRoom: json['venueOrRoom'] as String?,
      mode: (json['mode'] ?? 'in_person') as String,
      startsAt: (json['startsAt'] ?? '') as String,
      endsAt: (json['endsAt'] ?? '') as String,
      timezone: (json['timezone'] ?? 'Africa/Accra') as String,
      organizerUid: (json['organizerUid'] ?? '') as String,
      status: (json['status'] ?? 'scheduled') as String,
      scheduleStatus: (json['scheduleStatus'] ?? 'published') as String,
      serviceDateLocal: json['serviceDateLocal'] as String?,
      closingDateLocal: json['closingDateLocal'] as String?,
      localStartTime: json['localStartTime'] as String?,
      localClosingTime: json['localClosingTime'] as String?,
      overnightEndsNextDay: json['overnightEndsNextDay'] == true,
      recurrencePattern: (json['recurrencePattern'] ?? 'none') as String,
      reportDeadlineAt: json['reportDeadlineAt'] as String?,
      actualStartsAt: json['actualStartsAt'] as String?,
      actualClosingAt: json['actualClosingAt'] as String?,
      useActualClosingForReminders: json['useActualClosingForReminders'] as bool?,
      lateEveningPolicy: (json['lateEveningPolicy'] ?? 'respect_quiet_hours') as String,
      reportReminderDelaysMinutes:
          (json['reportReminderDelaysMinutes'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList(),
      reportDeadlineMinutes: (json['reportDeadlineMinutes'] as num?)?.toInt(),
      serviceRecorderUid: json['serviceRecorderUid'] as String?,
      actingServiceRecorderUid: json['actingServiceRecorderUid'] as String?,
      attendanceOwnerUid: json['attendanceOwnerUid'] as String?,
      financeOwnerUid: json['financeOwnerUid'] as String?,
      reviewerUid: json['reviewerUid'] as String?,
      cancelledAt: json['cancelledAt'] as String?,
      cancellationReason: json['cancellationReason'] as String?,
      notHeldAt: json['notHeldAt'] as String?,
      notHeldReason: json['notHeldReason'] as String?,
      attendanceFinalizedAt: json['attendanceFinalizedAt'] as String?,
      anonymousHeadcount: (json['anonymousHeadcount'] as num?)?.toInt() ?? 0,
      requiresServiceReport: json['requiresServiceReport'] == true ||
          json['activityType'] == 'sunday_service' ||
          repSummary != null,
      reportOverallStatus:
          (json['reportOverallStatus'] ?? repSummary?['overallStatus']) as String?,
      attendanceSectionStatus: (json['attendanceSectionStatus'] ??
          repSummary?['attendanceSectionStatus']) as String?,
      ministrySectionStatus: (json['ministrySectionStatus'] ??
          repSummary?['ministrySectionStatus']) as String?,
      financeSectionStatus: (json['financeSectionStatus'] ??
          repSummary?['financeSectionStatus']) as String?,
    );
  }
}

class OutboxMutation {
  final String clientActionId;
  final String tenantId;
  final String userUid;
  final String actionType;
  final String endpointPath;
  final Map<String, dynamic> payload;
  final String status; // queued | syncing | conflict | failed
  final int retryCount;
  final String? lastError;
  final String createdAtUtc;

  const OutboxMutation({
    required this.clientActionId,
    required this.tenantId,
    required this.userUid,
    required this.actionType,
    required this.endpointPath,
    required this.payload,
    required this.status,
    required this.retryCount,
    this.lastError,
    required this.createdAtUtc,
  });
}
