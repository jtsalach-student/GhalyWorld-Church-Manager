class GroupMembershipRequestItem {
  final String id;
  final String branchId;
  final String groupId;
  final String groupName;
  final String personId;
  final String personName;
  final String? personPhone;
  final String? activityInstanceId;
  final String requestedByUid;
  final String requestedRole;
  final String status;
  final String? notes;
  final String? reviewedByUid;
  final String? reviewedAt;
  final String? reviewReason;
  final String createdAt;

  const GroupMembershipRequestItem({
    required this.id,
    required this.branchId,
    required this.groupId,
    required this.groupName,
    required this.personId,
    required this.personName,
    this.personPhone,
    this.activityInstanceId,
    required this.requestedByUid,
    required this.requestedRole,
    required this.status,
    this.notes,
    this.reviewedByUid,
    this.reviewedAt,
    this.reviewReason,
    required this.createdAt,
  });

  factory GroupMembershipRequestItem.fromJson(Map<String, dynamic> json) {
    return GroupMembershipRequestItem(
      id: (json['id'] ?? '') as String,
      branchId: (json['branchId'] ?? '') as String,
      groupId: (json['groupId'] ?? '') as String,
      groupName: (json['groupName'] ?? 'Group') as String,
      personId: (json['personId'] ?? '') as String,
      personName: (json['personName'] ?? 'Person') as String,
      personPhone: json['personPhone'] as String?,
      activityInstanceId: json['activityInstanceId'] as String?,
      requestedByUid: (json['requestedByUid'] ?? '') as String,
      requestedRole: (json['requestedRole'] ?? 'member') as String,
      status: (json['status'] ?? 'pending') as String,
      notes: json['notes'] as String?,
      reviewedByUid: json['reviewedByUid'] as String?,
      reviewedAt: json['reviewedAt'] as String?,
      reviewReason: json['reviewReason'] as String?,
      createdAt: (json['createdAt'] ?? '') as String,
    );
  }
}

class OversightSummaryTotals {
  final int heldActivitiesCount;
  final int finalizedHeldActivitiesCount;
  final int unfinalizedHeldActivitiesCount;
  final int cancelledCount;
  final int notHeldCount;
  final int expectedSlotsTotal;
  final int identifiedPresentTotal;
  final int uniqueAttendeesTotal;
  final int confirmedAbsentTotal;
  final int excusedTotal;
  final int unknownMarksTotal;
  final int guestAttendanceTotal;
  final int anonymousHeadcountTotal;
  final double? confirmedAttendanceRatePercent;
  final int careTasksCompletedTotal;
  final int careTasksDueTotal;
  final int careTasksUnassignedCount;
  final int peopleBroughtAttendedTotal;

  const OversightSummaryTotals({
    this.heldActivitiesCount = 0,
    this.finalizedHeldActivitiesCount = 0,
    this.unfinalizedHeldActivitiesCount = 0,
    this.cancelledCount = 0,
    this.notHeldCount = 0,
    this.expectedSlotsTotal = 0,
    this.identifiedPresentTotal = 0,
    this.uniqueAttendeesTotal = 0,
    this.confirmedAbsentTotal = 0,
    this.excusedTotal = 0,
    this.unknownMarksTotal = 0,
    this.guestAttendanceTotal = 0,
    this.anonymousHeadcountTotal = 0,
    this.confirmedAttendanceRatePercent,
    this.careTasksCompletedTotal = 0,
    this.careTasksDueTotal = 0,
    this.careTasksUnassignedCount = 0,
    this.peopleBroughtAttendedTotal = 0,
  });

  factory OversightSummaryTotals.fromJson(Map<String, dynamic> json) {
    return OversightSummaryTotals(
      heldActivitiesCount: (json['heldActivitiesCount'] as num?)?.toInt() ?? 0,
      finalizedHeldActivitiesCount: (json['finalizedHeldActivitiesCount'] as num?)?.toInt() ?? 0,
      unfinalizedHeldActivitiesCount: (json['unfinalizedHeldActivitiesCount'] as num?)?.toInt() ?? 0,
      cancelledCount: (json['cancelledCount'] as num?)?.toInt() ?? 0,
      notHeldCount: (json['notHeldCount'] as num?)?.toInt() ?? 0,
      expectedSlotsTotal: (json['expectedSlotsTotal'] as num?)?.toInt() ?? 0,
      identifiedPresentTotal: (json['identifiedPresentTotal'] as num?)?.toInt() ?? 0,
      uniqueAttendeesTotal: (json['uniqueAttendeesTotal'] as num?)?.toInt() ?? 0,
      confirmedAbsentTotal: (json['confirmedAbsentTotal'] as num?)?.toInt() ?? 0,
      excusedTotal: (json['excusedTotal'] as num?)?.toInt() ?? 0,
      unknownMarksTotal: (json['unknownMarksTotal'] as num?)?.toInt() ?? 0,
      guestAttendanceTotal: (json['guestAttendanceTotal'] as num?)?.toInt() ?? 0,
      anonymousHeadcountTotal: (json['anonymousHeadcountTotal'] as num?)?.toInt() ?? 0,
      confirmedAttendanceRatePercent: (json['confirmedAttendanceRatePercent'] as num?)?.toDouble(),
      careTasksCompletedTotal: (json['careTasksCompletedTotal'] as num?)?.toInt() ?? 0,
      careTasksDueTotal: (json['careTasksDueTotal'] as num?)?.toInt() ?? 0,
      careTasksUnassignedCount: (json['careTasksUnassignedCount'] as num?)?.toInt() ?? 0,
      peopleBroughtAttendedTotal: (json['peopleBroughtAttendedTotal'] as num?)?.toInt() ?? 0,
    );
  }
}

class OversightActivitySummaryItem {
  final String activityId;
  final String branchId;
  final String branchName;
  final String title;
  final String activityType;
  final String? purpose;
  final String? venueOrRoom;
  final String mode;
  final String? startsAt;
  final String? serviceDateLocal;
  final List<String> groupNames;
  final String organizerName;
  final String status;
  final bool isCancelledOrNotHeld;
  final String? cancellationOrNotHeldReason;
  final bool attendanceFinalized;
  final int expectedCount;
  final int presentCount;
  final int absentCount;
  final int excusedCount;
  final int unknownCount;
  final int guestCount;
  final int anonymousHeadcount;
  final String reportOverallStatus;

  const OversightActivitySummaryItem({
    required this.activityId,
    required this.branchId,
    required this.branchName,
    required this.title,
    required this.activityType,
    this.purpose,
    this.venueOrRoom,
    required this.mode,
    this.startsAt,
    this.serviceDateLocal,
    this.groupNames = const [],
    required this.organizerName,
    required this.status,
    this.isCancelledOrNotHeld = false,
    this.cancellationOrNotHeldReason,
    this.attendanceFinalized = false,
    this.expectedCount = 0,
    this.presentCount = 0,
    this.absentCount = 0,
    this.excusedCount = 0,
    this.unknownCount = 0,
    this.guestCount = 0,
    this.anonymousHeadcount = 0,
    this.reportOverallStatus = 'draft',
  });

  factory OversightActivitySummaryItem.fromJson(Map<String, dynamic> json) {
    return OversightActivitySummaryItem(
      activityId: (json['activityId'] ?? '') as String,
      branchId: (json['branchId'] ?? '') as String,
      branchName: (json['branchName'] ?? 'Branch') as String,
      title: (json['title'] ?? 'Activity') as String,
      activityType: (json['activityType'] ?? 'custom_meeting') as String,
      purpose: json['purpose'] as String?,
      venueOrRoom: json['venueOrRoom'] as String?,
      mode: (json['mode'] ?? 'in_person') as String,
      startsAt: json['startsAt'] as String?,
      serviceDateLocal: json['serviceDateLocal'] as String?,
      groupNames: (json['groupNames'] as List<dynamic>? ?? const []).map((e) => e.toString()).toList(),
      organizerName: (json['organizerName'] ?? 'Leader') as String,
      status: (json['status'] ?? 'scheduled') as String,
      isCancelledOrNotHeld: json['isCancelledOrNotHeld'] == true,
      cancellationOrNotHeldReason: json['cancellationOrNotHeldReason'] as String?,
      attendanceFinalized: json['attendanceFinalized'] == true,
      expectedCount: (json['expectedCount'] as num?)?.toInt() ?? 0,
      presentCount: (json['presentCount'] as num?)?.toInt() ?? 0,
      absentCount: (json['absentCount'] as num?)?.toInt() ?? 0,
      excusedCount: (json['excusedCount'] as num?)?.toInt() ?? 0,
      unknownCount: (json['unknownCount'] as num?)?.toInt() ?? 0,
      guestCount: (json['guestCount'] as num?)?.toInt() ?? 0,
      anonymousHeadcount: (json['anonymousHeadcount'] as num?)?.toInt() ?? 0,
      reportOverallStatus: (json['reportOverallStatus'] ?? 'draft') as String,
    );
  }
}

class OversightMatrixCellItem {
  final String activityId;
  final String activityTitle;
  final String? dateLocal;
  final String activityType;
  final String status;
  final String? absenceReason;
  final String? checkInSource;

  const OversightMatrixCellItem({
    required this.activityId,
    required this.activityTitle,
    this.dateLocal,
    required this.activityType,
    required this.status,
    this.absenceReason,
    this.checkInSource,
  });

  factory OversightMatrixCellItem.fromJson(Map<String, dynamic> json) {
    return OversightMatrixCellItem(
      activityId: (json['activityId'] ?? '') as String,
      activityTitle: (json['activityTitle'] ?? 'Activity') as String,
      dateLocal: json['dateLocal'] as String?,
      activityType: (json['activityType'] ?? '') as String,
      status: (json['status'] ?? 'not_expected') as String,
      absenceReason: json['absenceReason'] as String?,
      checkInSource: json['checkInSource'] as String?,
    );
  }
}

class OversightMemberMatrixRowItem {
  final String personId;
  final String fullName;
  final String membershipStage;
  final String branchName;
  final List<String> groupNames;
  final int expectedHeldCount;
  final int presentCount;
  final int absentCount;
  final int excusedCount;
  final int unknownCount;
  final double? attendanceRatePercent;
  final List<OversightMatrixCellItem> cells;

  const OversightMemberMatrixRowItem({
    required this.personId,
    required this.fullName,
    required this.membershipStage,
    required this.branchName,
    this.groupNames = const [],
    this.expectedHeldCount = 0,
    this.presentCount = 0,
    this.absentCount = 0,
    this.excusedCount = 0,
    this.unknownCount = 0,
    this.attendanceRatePercent,
    this.cells = const [],
  });

  factory OversightMemberMatrixRowItem.fromJson(Map<String, dynamic> json) {
    return OversightMemberMatrixRowItem(
      personId: (json['personId'] ?? '') as String,
      fullName: (json['fullName'] ?? 'Member') as String,
      membershipStage: (json['membershipStage'] ?? 'member') as String,
      branchName: (json['branchName'] ?? 'Branch') as String,
      groupNames: (json['groupNames'] as List<dynamic>? ?? const []).map((e) => e.toString()).toList(),
      expectedHeldCount: (json['expectedHeldCount'] as num?)?.toInt() ?? 0,
      presentCount: (json['presentCount'] as num?)?.toInt() ?? 0,
      absentCount: (json['absentCount'] as num?)?.toInt() ?? 0,
      excusedCount: (json['excusedCount'] as num?)?.toInt() ?? 0,
      unknownCount: (json['unknownCount'] as num?)?.toInt() ?? 0,
      attendanceRatePercent: (json['attendanceRatePercent'] as num?)?.toDouble(),
      cells: (json['cells'] as List<dynamic>? ?? const [])
          .map((e) => OversightMatrixCellItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class OversightAbsenceAlertItem {
  final String personId;
  final String fullName;
  final String? phoneE164;
  final String branchName;
  final List<String> groupNames;
  final int confirmedAbsentCount;
  final int presentCount;
  final int expectedHeldCount;
  final int unknownCount;
  final List<Map<String, dynamic>> missedActivities;
  final String disclosureNote;

  const OversightAbsenceAlertItem({
    required this.personId,
    required this.fullName,
    this.phoneE164,
    required this.branchName,
    this.groupNames = const [],
    this.confirmedAbsentCount = 0,
    this.presentCount = 0,
    this.expectedHeldCount = 0,
    this.unknownCount = 0,
    this.missedActivities = const [],
    this.disclosureNote = '',
  });

  factory OversightAbsenceAlertItem.fromJson(Map<String, dynamic> json) {
    return OversightAbsenceAlertItem(
      personId: (json['personId'] ?? '') as String,
      fullName: (json['fullName'] ?? 'Member') as String,
      phoneE164: json['phoneE164'] as String?,
      branchName: (json['branchName'] ?? 'Branch') as String,
      groupNames: (json['groupNames'] as List<dynamic>? ?? const []).map((e) => e.toString()).toList(),
      confirmedAbsentCount: (json['confirmedAbsentCount'] as num?)?.toInt() ?? 0,
      presentCount: (json['presentCount'] as num?)?.toInt() ?? 0,
      expectedHeldCount: (json['expectedHeldCount'] as num?)?.toInt() ?? 0,
      unknownCount: (json['unknownCount'] as num?)?.toInt() ?? 0,
      missedActivities: (json['missedActivities'] as List<dynamic>? ?? const [])
          .map((e) => e as Map<String, dynamic>)
          .toList(),
      disclosureNote: (json['disclosureNote'] ?? '') as String,
    );
  }
}

class OversightNoAttendanceJoinItem {
  final String personId;
  final String fullName;
  final String groupId;
  final String groupName;
  final String joinedAt;
  final int heldGroupActivitiesSinceJoin;
  final int unknownCount;

  const OversightNoAttendanceJoinItem({
    required this.personId,
    required this.fullName,
    required this.groupId,
    required this.groupName,
    required this.joinedAt,
    this.heldGroupActivitiesSinceJoin = 0,
    this.unknownCount = 0,
  });

  factory OversightNoAttendanceJoinItem.fromJson(Map<String, dynamic> json) {
    return OversightNoAttendanceJoinItem(
      personId: (json['personId'] ?? '') as String,
      fullName: (json['fullName'] ?? 'Member') as String,
      groupId: (json['groupId'] ?? '') as String,
      groupName: (json['groupName'] ?? 'Group') as String,
      joinedAt: (json['joinedAt'] ?? '') as String,
      heldGroupActivitiesSinceJoin: (json['heldGroupActivitiesSinceJoin'] as num?)?.toInt() ?? 0,
      unknownCount: (json['unknownCount'] as num?)?.toInt() ?? 0,
    );
  }
}

class OversightBroughtPersonItem {
  final String inviteePersonId;
  final String inviteeName;
  final String activityId;
  final String activityTitle;
  final String? dateLocal;
  final String attendeeType;

  const OversightBroughtPersonItem({
    required this.inviteePersonId,
    required this.inviteeName,
    required this.activityId,
    required this.activityTitle,
    this.dateLocal,
    required this.attendeeType,
  });

  factory OversightBroughtPersonItem.fromJson(Map<String, dynamic> json) {
    return OversightBroughtPersonItem(
      inviteePersonId: (json['inviteePersonId'] ?? '') as String,
      inviteeName: (json['inviteeName'] ?? 'Invitee') as String,
      activityId: (json['activityId'] ?? '') as String,
      activityTitle: (json['activityTitle'] ?? 'Activity') as String,
      dateLocal: json['dateLocal'] as String?,
      attendeeType: (json['attendeeType'] ?? 'guest') as String,
    );
  }
}

class OversightStaffRowItem {
  final String uid;
  final String displayName;
  final List<String> roles;
  final int careTasksCompletedTotal;
  final int careTasksDueTotal;
  final int careTasksOverdue;
  final String dutiesSummary;
  final int activitiesLedCount;
  final int reportSectionsSubmitted;
  final int reportSectionsPending;
  final int peopleBroughtAttendedCount;
  final List<OversightBroughtPersonItem> peopleBroughtDetails;

  const OversightStaffRowItem({
    required this.uid,
    required this.displayName,
    this.roles = const [],
    this.careTasksCompletedTotal = 0,
    this.careTasksDueTotal = 0,
    this.careTasksOverdue = 0,
    this.dutiesSummary = '',
    this.activitiesLedCount = 0,
    this.reportSectionsSubmitted = 0,
    this.reportSectionsPending = 0,
    this.peopleBroughtAttendedCount = 0,
    this.peopleBroughtDetails = const [],
  });

  factory OversightStaffRowItem.fromJson(Map<String, dynamic> json) {
    return OversightStaffRowItem(
      uid: (json['uid'] ?? '') as String,
      displayName: (json['displayName'] ?? 'Staff') as String,
      roles: (json['roles'] as List<dynamic>? ?? const []).map((e) => e.toString()).toList(),
      careTasksCompletedTotal: (json['careTasksCompletedTotal'] as num?)?.toInt() ?? 0,
      careTasksDueTotal: (json['careTasksDueTotal'] as num?)?.toInt() ?? 0,
      careTasksOverdue: (json['careTasksOverdue'] as num?)?.toInt() ?? 0,
      dutiesSummary: (json['dutiesSummary'] ?? '') as String,
      activitiesLedCount: (json['activitiesLedCount'] as num?)?.toInt() ?? 0,
      reportSectionsSubmitted: (json['reportSectionsSubmitted'] as num?)?.toInt() ?? 0,
      reportSectionsPending: (json['reportSectionsPending'] as num?)?.toInt() ?? 0,
      peopleBroughtAttendedCount: (json['peopleBroughtAttendedCount'] as num?)?.toInt() ?? 0,
      peopleBroughtDetails: (json['peopleBroughtDetails'] as List<dynamic>? ?? const [])
          .map((e) => OversightBroughtPersonItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class ParticipationOversightData {
  final String scopeMode;
  final String periodStart;
  final String periodEnd;
  final OversightSummaryTotals summaryTotals;
  final List<String> disclosureNotes;
  final bool hasUnfinalizedActivities;
  final bool hasCancelledOrNotHeldExcluded;
  final List<OversightActivitySummaryItem> activitySummaries;
  final List<Map<String, dynamic>> matrixColumns;
  final List<OversightMemberMatrixRowItem> memberMatrix;
  final List<OversightAbsenceAlertItem> repeatedConfirmedAbsences;
  final List<OversightAbsenceAlertItem> zeroAttendanceInPeriod;
  final List<OversightNoAttendanceJoinItem> noAttendanceSinceJoining;
  final List<OversightStaffRowItem> staffResponsibility;
  final List<Map<String, dynamic>> filterBranches;
  final List<Map<String, dynamic>> filterGroups;
  final List<Map<String, dynamic>> filterLeaders;
  final List<Map<String, dynamic>> filterPeople;

  const ParticipationOversightData({
    this.scopeMode = 'church_wide',
    required this.periodStart,
    required this.periodEnd,
    required this.summaryTotals,
    this.disclosureNotes = const [],
    this.hasUnfinalizedActivities = false,
    this.hasCancelledOrNotHeldExcluded = false,
    this.activitySummaries = const [],
    this.matrixColumns = const [],
    this.memberMatrix = const [],
    this.repeatedConfirmedAbsences = const [],
    this.zeroAttendanceInPeriod = const [],
    this.noAttendanceSinceJoining = const [],
    this.staffResponsibility = const [],
    this.filterBranches = const [],
    this.filterGroups = const [],
    this.filterLeaders = const [],
    this.filterPeople = const [],
  });

  factory ParticipationOversightData.fromJson(Map<String, dynamic> json) {
    final disclosures = (json['disclosures'] as Map<String, dynamic>?) ?? const {};
    final options = (json['filterOptions'] as Map<String, dynamic>?) ?? const {};
    return ParticipationOversightData(
      scopeMode: (json['scopeMode'] ?? 'church_wide') as String,
      periodStart: (json['periodStart'] ?? '') as String,
      periodEnd: (json['periodEnd'] ?? '') as String,
      summaryTotals: OversightSummaryTotals.fromJson(
        (json['summaryTotals'] as Map<String, dynamic>?) ?? const {},
      ),
      disclosureNotes: (disclosures['notes'] as List<dynamic>? ?? const []).map((e) => e.toString()).toList(),
      hasUnfinalizedActivities: disclosures['hasUnfinalizedActivities'] == true,
      hasCancelledOrNotHeldExcluded: disclosures['hasCancelledOrNotHeldExcluded'] == true,
      activitySummaries: (json['activitySummaries'] as List<dynamic>? ?? const [])
          .map((e) => OversightActivitySummaryItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      matrixColumns: (json['matrixColumns'] as List<dynamic>? ?? const [])
          .map((e) => e as Map<String, dynamic>)
          .toList(),
      memberMatrix: (json['memberMatrix'] as List<dynamic>? ?? const [])
          .map((e) => OversightMemberMatrixRowItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      repeatedConfirmedAbsences: (json['repeatedConfirmedAbsences'] as List<dynamic>? ?? const [])
          .map((e) => OversightAbsenceAlertItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      zeroAttendanceInPeriod: (json['zeroAttendanceInPeriod'] as List<dynamic>? ?? const [])
          .map((e) => OversightAbsenceAlertItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      noAttendanceSinceJoining: (json['noAttendanceSinceJoining'] as List<dynamic>? ?? const [])
          .map((e) => OversightNoAttendanceJoinItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      staffResponsibility: (json['staffResponsibility'] as List<dynamic>? ?? const [])
          .map((e) => OversightStaffRowItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      filterBranches: (options['branches'] as List<dynamic>? ?? const [])
          .map((e) => e as Map<String, dynamic>)
          .toList(),
      filterGroups: (options['groups'] as List<dynamic>? ?? const [])
          .map((e) => e as Map<String, dynamic>)
          .toList(),
      filterLeaders: (options['leaders'] as List<dynamic>? ?? const [])
          .map((e) => e as Map<String, dynamic>)
          .toList(),
      filterPeople: (options['people'] as List<dynamic>? ?? const [])
          .map((e) => e as Map<String, dynamic>)
          .toList(),
    );
  }
}

class PersonTimelineEvent {
  final String id;
  final String kind;
  final String timestamp;
  final String title;
  final String subtitle;
  final String badge;

  const PersonTimelineEvent({
    required this.id,
    required this.kind,
    required this.timestamp,
    required this.title,
    required this.subtitle,
    required this.badge,
  });

  factory PersonTimelineEvent.fromJson(Map<String, dynamic> json) {
    return PersonTimelineEvent(
      id: (json['id'] ?? '') as String,
      kind: (json['kind'] ?? 'attendance') as String,
      timestamp: (json['timestamp'] ?? '') as String,
      title: (json['title'] ?? '') as String,
      subtitle: (json['subtitle'] ?? '') as String,
      badge: (json['badge'] ?? '') as String,
    );
  }
}
