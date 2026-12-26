import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/app_providers.dart';
import '../../core/services/api_client.dart';
import '../../core/theme/design_tokens.dart';
import '../../shared/widgets/motion_widgets.dart';
import '../../shared/widgets/spatial_widgets.dart';

/// Individual activity switch item for a non-Senior-Pastor dashboard.
class RoleTodoItem {
  final String id;
  final String title;
  final String subtitle;
  final String scheduleLabel;

  /// ISO weekdays `1=Mon .. 7=Sun`. Empty list means every day.
  final List<int> activeDays;

  /// Minutes since midnight `[0..1439]`, null means open start.
  final int? startMinutes;

  /// Minutes since midnight `[0..1439]`, null means open end.
  final int? endMinutes;
  final String periodKey;
  final bool completed;

  const RoleTodoItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.scheduleLabel,
    this.activeDays = const [],
    this.startMinutes,
    this.endMinutes,
    required this.periodKey,
    this.completed = false,
  });

  RoleTodoItem copyWith({bool? completed}) {
    return RoleTodoItem(
      id: id,
      title: title,
      subtitle: subtitle,
      scheduleLabel: scheduleLabel,
      activeDays: activeDays,
      startMinutes: startMinutes,
      endMinutes: endMinutes,
      periodKey: periodKey,
      completed: completed ?? this.completed,
    );
  }

  factory RoleTodoItem.fromJson(
    Map<String, dynamic> json, {
    String fallbackPeriodKey = '',
  }) {
    return RoleTodoItem(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      subtitle: json['subtitle']?.toString() ?? '',
      scheduleLabel: json['scheduleLabel']?.toString() ?? 'Daily',
      activeDays: (json['activeDays'] as List<dynamic>? ?? const [])
          .map((e) => (e as num).toInt())
          .toList(),
      startMinutes: (json['startMinutes'] as num?)?.toInt(),
      endMinutes: (json['endMinutes'] as num?)?.toInt(),
      periodKey: json['periodKey']?.toString() ?? fallbackPeriodKey,
      completed: json['completed'] == true,
    );
  }
}

class TodoWindowStatus {
  final bool isActive;
  final String badgeText;
  final String inactiveReason;

  const TodoWindowStatus({
    required this.isActive,
    required this.badgeText,
    this.inactiveReason = '',
  });
}

/// Evaluates whether [item] is currently inside its permitted day/time window.
TodoWindowStatus evaluateTodoActivityWindow(RoleTodoItem item, DateTime now) {
  if (item.activeDays.isEmpty &&
      item.startMinutes == null &&
      item.endMinutes == null) {
    return const TodoWindowStatus(isActive: true, badgeText: 'Anytime');
  }

  final dayOk =
      item.activeDays.isEmpty || item.activeDays.contains(now.weekday);
  final nowMin = now.hour * 60 + now.minute;
  final afterStart = item.startMinutes == null || nowMin >= item.startMinutes!;
  final beforeEnd = item.endMinutes == null || nowMin <= item.endMinutes!;

  if (dayOk && afterStart && beforeEnd) {
    return const TodoWindowStatus(isActive: true, badgeText: 'Active now');
  }

  return TodoWindowStatus(
    isActive: false,
    badgeText: 'Scheduled',
    inactiveReason: 'Available ${item.scheduleLabel}',
  );
}

String _isoDateKey(DateTime dt) {
  final y = dt.year.toString().padLeft(4, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final d = dt.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

String _weekdayShort(int weekday) => switch (weekday) {
  DateTime.monday => 'Mon',
  DateTime.tuesday => 'Tue',
  DateTime.wednesday => 'Wed',
  DateTime.thursday => 'Thu',
  DateTime.friday => 'Fri',
  DateTime.saturday => 'Sat',
  _ => 'Sun',
};

const Map<String, List<Map<String, dynamic>>> _defaultTodoSpecsByRole = {
  'branch_pastor': [
    {
      'id': 'bp_sunday_service',
      'title': 'Lead Sunday service',
      'subtitle': 'Pre-service briefing & pulpit readiness',
      'scheduleLabel': 'Sun 06:00–13:30',
      'activeDays': [7],
      'startMinutes': 360,
      'endMinutes': 810,
    },
    {
      'id': 'bp_midweek_word',
      'title': 'Midweek Bible service',
      'subtitle': 'Lead midweek word & prayer session',
      'scheduleLabel': 'Wed 17:00–21:00',
      'activeDays': [3],
      'startMinutes': 1020,
      'endMinutes': 1260,
    },
    {
      'id': 'bp_weekly_report',
      'title': 'Approve weekly reports',
      'subtitle': 'Sign off Sunday attendance & summaries',
      'scheduleLabel': 'Sun–Mon',
      'activeDays': [7, 1],
      'startMinutes': 720,
      'endMinutes': 1380,
    },
    {
      'id': 'bp_branch_care',
      'title': 'Care calls & visits',
      'subtitle': 'Follow up on open care cases',
      'scheduleLabel': 'Daily',
      'activeDays': <int>[],
      'startMinutes': null,
      'endMinutes': null,
    },
  ],
  'sunday_school_pastor': [
    {
      'id': 'ss_teacher_sync',
      'title': 'Brief class teachers',
      'subtitle': 'Confirm age-group teacher coverage',
      'scheduleLabel': 'Sun 06:30–09:30',
      'activeDays': [7],
      'startMinutes': 390,
      'endMinutes': 570,
    },
    {
      'id': 'ss_sunday_checkin',
      'title': 'Children check-in (<12)',
      'subtitle': 'Record Sunday School headcount',
      'scheduleLabel': 'Sun 07:00–13:00',
      'activeDays': [7],
      'startMinutes': 420,
      'endMinutes': 780,
    },
    {
      'id': 'ss_sunday_prep',
      'title': 'Prepare Sunday lesson',
      'subtitle': 'Classroom setup & craft materials',
      'scheduleLabel': 'Sat 10:00–20:00',
      'activeDays': [6],
      'startMinutes': 600,
      'endMinutes': 1200,
    },
    {
      'id': 'ss_family_followup',
      'title': 'Family follow-up calls',
      'subtitle': 'Check in on new & absent kids',
      'scheduleLabel': 'Daily',
      'activeDays': <int>[],
      'startMinutes': null,
      'endMinutes': null,
    },
  ],
  'group_leader': [
    {
      'id': 'gl_rehearsal',
      'title': 'Lead group gathering',
      'subtitle': 'Rehearsal or fellowship meeting',
      'scheduleLabel': 'Thu–Sat',
      'activeDays': [4, 5, 6],
      'startMinutes': 900,
      'endMinutes': 1320,
    },
    {
      'id': 'gl_roster',
      'title': 'Mark group attendance',
      'subtitle': 'Submit present & absent members',
      'scheduleLabel': 'Sun 07:00–14:30',
      'activeDays': [7],
      'startMinutes': 420,
      'endMinutes': 870,
    },
    {
      'id': 'gl_requests',
      'title': 'Review join requests',
      'subtitle': 'Welcome pending group applicants',
      'scheduleLabel': 'Daily',
      'activeDays': <int>[],
      'startMinutes': null,
      'endMinutes': null,
    },
    {
      'id': 'gl_notice',
      'title': 'Send group update',
      'subtitle': 'Post upcoming schedule reminder',
      'scheduleLabel': 'Daily',
      'activeDays': <int>[],
      'startMinutes': null,
      'endMinutes': null,
    },
  ],
  'co_leader': [
    {
      'id': 'cl_checkin',
      'title': 'Log group check-in',
      'subtitle': 'Assist with roster & visitor welcome',
      'scheduleLabel': 'Sun 07:00–14:00',
      'activeDays': [7],
      'startMinutes': 420,
      'endMinutes': 840,
    },
    {
      'id': 'cl_rehearsal',
      'title': 'Support midweek prep',
      'subtitle': 'Coordinate setup & member readiness',
      'scheduleLabel': 'Wed 16:00–21:00',
      'activeDays': [3],
      'startMinutes': 960,
      'endMinutes': 1260,
    },
    {
      'id': 'cl_care',
      'title': 'Absent member call',
      'subtitle': 'Reach out to missed attendees',
      'scheduleLabel': 'Daily',
      'activeDays': <int>[],
      'startMinutes': null,
      'endMinutes': null,
    },
    {
      'id': 'cl_handover',
      'title': 'Sync notes with leader',
      'subtitle': 'Share updates from care calls',
      'scheduleLabel': 'Daily',
      'activeDays': <int>[],
      'startMinutes': null,
      'endMinutes': null,
    },
  ],
  'church_admin': [
    {
      'id': 'ca_midweek_setup',
      'title': 'Publish weekly schedule',
      'subtitle': 'Confirm midweek & Sunday venues',
      'scheduleLabel': 'Mon–Wed',
      'activeDays': [1, 2, 3],
      'startMinutes': 480,
      'endMinutes': 1080,
    },
    {
      'id': 'ca_sunday_desk',
      'title': 'Coordinate admin desk',
      'subtitle': 'Verify service report checklists',
      'scheduleLabel': 'Sun 06:30–14:30',
      'activeDays': [7],
      'startMinutes': 390,
      'endMinutes': 870,
    },
    {
      'id': 'ca_duplicates',
      'title': 'Resolve duplicate profiles',
      'subtitle': 'Merge flagged directory matches',
      'scheduleLabel': 'Daily',
      'activeDays': <int>[],
      'startMinutes': null,
      'endMinutes': null,
    },
    {
      'id': 'ca_notices',
      'title': 'Review support tickets',
      'subtitle': 'Triage member inquiries & requests',
      'scheduleLabel': 'Daily',
      'activeDays': <int>[],
      'startMinutes': null,
      'endMinutes': null,
    },
  ],
  'service_recorder': [
    {
      'id': 'sr_sunday_report',
      'title': 'Submit Sunday report',
      'subtitle': 'Adults, youth, converts & notes',
      'scheduleLabel': 'Sun 08:00–18:00',
      'activeDays': [7],
      'startMinutes': 480,
      'endMinutes': 1080,
    },
    {
      'id': 'sr_first_timers',
      'title': 'Verify first-timer cards',
      'subtitle': 'Log new visitor phone numbers',
      'scheduleLabel': 'Sun 09:00–20:00',
      'activeDays': [7],
      'startMinutes': 540,
      'endMinutes': 1200,
    },
    {
      'id': 'sr_midweek_report',
      'title': 'Submit midweek stats',
      'subtitle': 'Record Wednesday service numbers',
      'scheduleLabel': 'Wed 17:30–22:00',
      'activeDays': [3],
      'startMinutes': 1050,
      'endMinutes': 1320,
    },
    {
      'id': 'sr_notes_audit',
      'title': 'Finalize service notes',
      'subtitle': 'Review submitted counts & highlights',
      'scheduleLabel': 'Daily',
      'activeDays': <int>[],
      'startMinutes': null,
      'endMinutes': null,
    },
  ],
  'attendance_volunteer': [
    {
      'id': 'av_headcount',
      'title': 'Capture service headcount',
      'subtitle': 'Adults, children & overflow count',
      'scheduleLabel': 'Sun 07:00–13:30',
      'activeDays': [7],
      'startMinutes': 420,
      'endMinutes': 810,
    },
    {
      'id': 'av_visitors',
      'title': 'Welcome & log visitors',
      'subtitle': 'Register first-timers at welcome desk',
      'scheduleLabel': 'Sun 07:30–13:00',
      'activeDays': [7],
      'startMinutes': 450,
      'endMinutes': 780,
    },
    {
      'id': 'av_midweek',
      'title': 'Midweek gate tally',
      'subtitle': 'Track Wednesday arrival headcount',
      'scheduleLabel': 'Wed 17:00–21:00',
      'activeDays': [3],
      'startMinutes': 1020,
      'endMinutes': 1260,
    },
    {
      'id': 'av_sync',
      'title': 'Sync offline counts',
      'subtitle': 'Confirm roster tallies are saved',
      'scheduleLabel': 'Daily',
      'activeDays': <int>[],
      'startMinutes': null,
      'endMinutes': null,
    },
  ],
  'finance_officer': [
    {
      'id': 'fo_sunday_count',
      'title': 'Verify Sunday offering',
      'subtitle': 'Double-count cash & MoMo deposits',
      'scheduleLabel': 'Sun 09:00–18:00',
      'activeDays': [7],
      'startMinutes': 540,
      'endMinutes': 1080,
    },
    {
      'id': 'fo_bank_deposit',
      'title': 'Lodge weekend cash',
      'subtitle': 'Upload deposit slip & ledger ref',
      'scheduleLabel': 'Mon 08:00–16:30',
      'activeDays': [1],
      'startMinutes': 480,
      'endMinutes': 990,
    },
    {
      'id': 'fo_approvals',
      'title': 'Review pending approvals',
      'subtitle': 'Complete 2nd-person finance sign-off',
      'scheduleLabel': 'Daily',
      'activeDays': <int>[],
      'startMinutes': null,
      'endMinutes': null,
    },
    {
      'id': 'fo_expenses',
      'title': 'Log expense receipts',
      'subtitle': 'Reconcile disbursements & bills',
      'scheduleLabel': 'Daily',
      'activeDays': <int>[],
      'startMinutes': null,
      'endMinutes': null,
    },
  ],
  'sermon_publisher': [
    {
      'id': 'sp_sunday_upload',
      'title': 'Upload Sunday sermon',
      'subtitle': 'Trim audio/video & attach artwork',
      'scheduleLabel': 'Sun–Mon',
      'activeDays': [7, 1],
      'startMinutes': 660,
      'endMinutes': 1320,
    },
    {
      'id': 'sp_midweek_clip',
      'title': 'Clip midweek teaching',
      'subtitle': 'Publish Wednesday teaching highlight',
      'scheduleLabel': 'Thu 08:00–18:00',
      'activeDays': [4],
      'startMinutes': 480,
      'endMinutes': 1080,
    },
    {
      'id': 'sp_metadata',
      'title': 'Tag speaker & scripture',
      'subtitle': 'Add sermon series & Bible passage',
      'scheduleLabel': 'Daily',
      'activeDays': <int>[],
      'startMinutes': null,
      'endMinutes': null,
    },
    {
      'id': 'sp_publish',
      'title': 'Publish queued media',
      'subtitle': 'Release reviewed sermons to library',
      'scheduleLabel': 'Daily',
      'activeDays': <int>[],
      'startMinutes': null,
      'endMinutes': null,
    },
  ],
  'member': [
    {
      'id': 'mb_sunday_rsvp',
      'title': 'Confirm Sunday attendance',
      'subtitle': 'RSVP & invite family or guests',
      'scheduleLabel': 'Fri–Sun',
      'activeDays': [5, 6, 7],
      'startMinutes': 420,
      'endMinutes': 1080,
    },
    {
      'id': 'mb_midweek_join',
      'title': 'Midweek service check-in',
      'subtitle': 'Join Wednesday prayer & Word',
      'scheduleLabel': 'Wed 17:00–21:00',
      'activeDays': [3],
      'startMinutes': 1020,
      'endMinutes': 1260,
    },
    {
      'id': 'mb_sermon_devotion',
      'title': 'Listen to latest sermon',
      'subtitle': 'Catch up on this week’s message',
      'scheduleLabel': 'Daily',
      'activeDays': <int>[],
      'startMinutes': null,
      'endMinutes': null,
    },
    {
      'id': 'mb_group_connect',
      'title': 'Check fellowship updates',
      'subtitle': 'Read group notices & prayers',
      'scheduleLabel': 'Daily',
      'activeDays': <int>[],
      'startMinutes': null,
      'endMinutes': null,
    },
  ],
  'platform_admin': [
    {
      'id': 'pa_sunday_watch',
      'title': 'Peak Sunday uptime watch',
      'subtitle': 'Monitor church check-in & upload load',
      'scheduleLabel': 'Sun 06:00–15:00',
      'activeDays': [7],
      'startMinutes': 360,
      'endMinutes': 900,
    },
    {
      'id': 'pa_support',
      'title': 'Audit support queue',
      'subtitle': 'Process authorized tenant tickets',
      'scheduleLabel': 'Mon–Fri',
      'activeDays': [1, 2, 3, 4, 5],
      'startMinutes': 480,
      'endMinutes': 1080,
    },
    {
      'id': 'pa_health',
      'title': 'Check API & DB health',
      'subtitle': 'Review Neon compute & latency metrics',
      'scheduleLabel': 'Daily',
      'activeDays': <int>[],
      'startMinutes': null,
      'endMinutes': null,
    },
    {
      'id': 'pa_grants',
      'title': 'Expire stale support grants',
      'subtitle': 'Verify temporary access timeboxes',
      'scheduleLabel': 'Daily',
      'activeDays': <int>[],
      'startMinutes': null,
      'endMinutes': null,
    },
  ],
  'care_coordinator': [
    {
      'id': 'cc_first_timers',
      'title': 'Call Sunday first-timers',
      'subtitle': 'Complete 48-hour warm welcome outreach',
      'scheduleLabel': 'Mon–Tue',
      'activeDays': [1, 2],
      'startMinutes': 480,
      'endMinutes': 1140,
    },
    {
      'id': 'cc_sunday_desk',
      'title': 'Greet newcomers on site',
      'subtitle': 'Host welcome lounge after service',
      'scheduleLabel': 'Sun 08:30–14:00',
      'activeDays': [7],
      'startMinutes': 510,
      'endMinutes': 840,
    },
    {
      'id': 'cc_queue',
      'title': 'Clear overdue care cases',
      'subtitle': 'Assign pastoral calls & home visits',
      'scheduleLabel': 'Daily',
      'activeDays': <int>[],
      'startMinutes': null,
      'endMinutes': null,
    },
    {
      'id': 'cc_notes',
      'title': 'Log care follow-up notes',
      'subtitle': 'Update outcome & prayer needs',
      'scheduleLabel': 'Daily',
      'activeDays': <int>[],
      'startMinutes': null,
      'endMinutes': null,
    },
  ],
  'usher_greeter': [
    {
      'id': 'ug_sunday_welcome',
      'title': 'Sanctuary door welcome',
      'subtitle': 'Greet arrivals & hand visitor cards',
      'scheduleLabel': 'Sun 07:00–12:30',
      'activeDays': [7],
      'startMinutes': 420,
      'endMinutes': 750,
    },
    {
      'id': 'ug_midweek_ushers',
      'title': 'Midweek seating prep',
      'subtitle': 'Ready sanctuary rows & envelopes',
      'scheduleLabel': 'Wed 17:00–20:30',
      'activeDays': [3],
      'startMinutes': 1020,
      'endMinutes': 1230,
    },
    {
      'id': 'ug_visitor_cards',
      'title': 'Deliver visitor cards',
      'subtitle': 'Hand filled cards to care desk',
      'scheduleLabel': 'Daily',
      'activeDays': <int>[],
      'startMinutes': null,
      'endMinutes': null,
    },
  ],
  'media_tech': [
    {
      'id': 'mt_sunday_av',
      'title': 'Sound & projection check',
      'subtitle': 'Test mics, slides & livestream audio',
      'scheduleLabel': 'Sun 06:30–13:00',
      'activeDays': [7],
      'startMinutes': 390,
      'endMinutes': 780,
    },
    {
      'id': 'mt_midweek_av',
      'title': 'Midweek AV setup',
      'subtitle': 'Prepare mics & lyrics deck',
      'scheduleLabel': 'Wed 17:00–21:00',
      'activeDays': [3],
      'startMinutes': 1020,
      'endMinutes': 1260,
    },
    {
      'id': 'mt_archive',
      'title': 'Back up service recording',
      'subtitle': 'Verify raw audio/video archive upload',
      'scheduleLabel': 'Daily',
      'activeDays': <int>[],
      'startMinutes': null,
      'endMinutes': null,
    },
  ],
};

/// Returns role-tailored checklist items for offline/test contexts when the server list is omitted.
List<RoleTodoItem> buildDefaultTodosForRole(String roleCode, {DateTime? now}) {
  final periodKey = _isoDateKey(now ?? DateTime.now());
  final normalized = roleCode.trim().toLowerCase();
  final specs =
      _defaultTodoSpecsByRole[normalized] ??
      const [
        {
          'id': 'min_sunday_duty',
          'title': 'Sunday service duty',
          'subtitle': 'Complete assigned Sunday ministry task',
          'scheduleLabel': 'Sun 07:00–13:30',
          'activeDays': [7],
          'startMinutes': 420,
          'endMinutes': 810,
        },
        {
          'id': 'min_midweek_duty',
          'title': 'Midweek check-in',
          'subtitle': 'Participate in Wednesday ministry prep',
          'scheduleLabel': 'Wed 17:00–21:00',
          'activeDays': [3],
          'startMinutes': 1020,
          'endMinutes': 1260,
        },
        {
          'id': 'min_daily_update',
          'title': 'Review ministry tasks',
          'subtitle': 'Keep daily follow-ups & updates current',
          'scheduleLabel': 'Daily',
          'activeDays': <int>[],
          'startMinutes': null,
          'endMinutes': null,
        },
      ];
  return [
    for (final spec in specs)
      RoleTodoItem.fromJson(spec, fallbackPeriodKey: periodKey),
  ];
}

List<RoleTodoItem> parseRoleTodoItems(
  List<dynamic>? raw, {
  required String roleCode,
  DateTime? now,
}) {
  final fallbackKey = _isoDateKey(now ?? DateTime.now());
  if (raw != null && raw.isNotEmpty) {
    return [
      for (final entry in raw)
        if (entry is Map<String, dynamic>)
          RoleTodoItem.fromJson(entry, fallbackPeriodKey: fallbackKey)
        else if (entry is Map)
          RoleTodoItem.fromJson(
            Map<String, dynamic>.from(entry),
            fallbackPeriodKey: fallbackKey,
          ),
    ];
  }
  return buildDefaultTodosForRole(roleCode, now: now);
}

/// Compact 1/4-row Activity Checklist card with ON/OFF switches, day/time window
/// locking, Postgres persistence, and celebratory reward animation on completion.
class ActorTodoChecklistCard extends ConsumerStatefulWidget {
  final String roleCode;
  final List<dynamic>? rawChecklist;
  final DateTime? nowOverride;
  final Future<void> Function(RoleTodoItem item, bool completed)?
  onToggleOverride;
  final VoidCallback? onAllActiveCompleted;

  const ActorTodoChecklistCard({
    super.key,
    required this.roleCode,
    this.rawChecklist,
    this.nowOverride,
    this.onToggleOverride,
    this.onAllActiveCompleted,
  });

  @override
  ConsumerState<ActorTodoChecklistCard> createState() =>
      _ActorTodoChecklistCardState();
}

class _ActorTodoChecklistCardState extends ConsumerState<ActorTodoChecklistCard>
    with SingleTickerProviderStateMixin {
  late List<RoleTodoItem> _items;
  late final AnimationController _rewardController;
  Timer? _rewardHideTimer;
  bool _showRewardBanner = false;
  bool _allActiveReward = false;
  String? _lastCompletedTitle;
  final Set<String> _savingIds = <String>{};

  @override
  void initState() {
    super.initState();
    _items = parseRoleTodoItems(
      widget.rawChecklist,
      roleCode: widget.roleCode,
      now: widget.nowOverride,
    );
    _rewardController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void didUpdateWidget(covariant ActorTodoChecklistCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rawChecklist != widget.rawChecklist ||
        oldWidget.roleCode != widget.roleCode) {
      _items = parseRoleTodoItems(
        widget.rawChecklist,
        roleCode: widget.roleCode,
        now: widget.nowOverride,
      );
    }
  }

  @override
  void dispose() {
    _rewardHideTimer?.cancel();
    _rewardController.dispose();
    super.dispose();
  }

  DateTime get _now => widget.nowOverride ?? DateTime.now();

  void _triggerReward({
    required String completedTitle,
    required bool allActiveDone,
  }) {
    _rewardHideTimer?.cancel();
    final reduced = MotionTokens.isReducedMotion(
      context,
      appPref: ref.read(appPreferencesProvider).reduceMotion,
    );
    setState(() {
      _showRewardBanner = true;
      _allActiveReward = allActiveDone;
      _lastCompletedTitle = completedTitle;
    });
    if (!reduced) {
      _rewardController.forward(from: 0.0);
    }
    AppFeedbackSound.playConfirmedIfEnabled(ref);
    _rewardHideTimer = Timer(const Duration(milliseconds: 2200), () {
      if (mounted) {
        setState(() => _showRewardBanner = false);
      }
    });
  }

  Future<void> _toggle(RoleTodoItem item, bool nextValue) async {
    final idx = _items.indexWhere((t) => t.id == item.id);
    if (idx < 0) return;

    final previous = _items[idx];
    final updated = previous.copyWith(completed: nextValue);
    setState(() {
      _items = [
        for (var i = 0; i < _items.length; i++)
          if (i == idx) updated else _items[i],
      ];
      _savingIds.add(item.id);
    });

    if (nextValue) {
      final now = _now;
      final activeItems = _items
          .where((it) => evaluateTodoActivityWindow(it, now).isActive)
          .toList();
      final allActiveDone =
          activeItems.isNotEmpty && activeItems.every((it) => it.completed);
      _triggerReward(completedTitle: item.title, allActiveDone: allActiveDone);
    } else if (_showRewardBanner) {
      setState(() => _showRewardBanner = false);
    }

    try {
      if (widget.onToggleOverride != null) {
        await widget.onToggleOverride!(updated, nextValue);
      } else {
        final tenantId = ref.read(authSessionProvider).activeTenantId;
        await ref
            .read(apiClientProvider)
            .postJson(
              '/today/todos/toggle',
              tenantId: tenantId,
              body: {
                'itemId': item.id,
                'periodKey': item.periodKey,
                'completed': nextValue,
                'roleCode': widget.roleCode,
              },
            );
      }
    } on ApiException catch (e) {
      if (!e.isNetworkError && mounted) {
        setState(() {
          _items = [
            for (var i = 0; i < _items.length; i++)
              if (i == idx) previous else _items[i],
          ];
          _showRewardBanner = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not update "${item.title}": ${e.message}'),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _items = [
            for (var i = 0; i < _items.length; i++)
              if (i == idx) previous else _items[i],
          ];
          _showRewardBanner = false;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _savingIds.remove(item.id));
      }
    }

    if (mounted && nextValue && widget.onAllActiveCompleted != null) {
      final activeItems = _items
          .where((it) => evaluateTodoActivityWindow(it, _now).isActive)
          .toList();
      if (activeItems.isNotEmpty && activeItems.every((it) => it.completed)) {
        widget.onAllActiveCompleted!();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = _now;
    final doneCount = _items.where((i) => i.completed).length;
    final totalCount = _items.length;
    final progress = totalCount == 0 ? 0.0 : doneCount / totalCount;

    final activeItems = _items
        .where((i) => evaluateTodoActivityWindow(i, now).isActive)
        .toList();
    final allActiveDone =
        activeItems.isNotEmpty && activeItems.every((i) => i.completed);

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentGreen = isDark
        ? DesignTokens.accentGreen
        : DesignTokens.accentGreenStrong;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(
              DesignTokens.spatialPanelRadius,
            ),
            border: allActiveDone
                ? Border.all(
                    color: accentGreen.withValues(alpha: 0.6),
                    width: 1.3,
                  )
                : null,
          ),
          child: SpatialGlassPanel(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                LucideIcons.checkCheck,
                                size: 15,
                                color: accentGreen,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'Activity Checklist',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: DesignTokens.ink(context),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${_weekdayShort(now.weekday)} · $doneCount of $totalCount done',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: DesignTokens.inkMutedFor(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 38,
                      height: 38,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(end: progress),
                        duration: const Duration(milliseconds: 350),
                        curve: Curves.easeOutCubic,
                        builder: (context, animVal, _) => CustomPaint(
                          painter: _CircularGoalRingPainter(
                            progress: animVal,
                            trackColor: DesignTokens.glassOverlay(
                              context,
                              0.14,
                            ),
                            activeColor: accentGreen,
                          ),
                          child: Center(
                            child: Text(
                              '$doneCount/$totalCount',
                              style: DesignTokens.tabularStyle.copyWith(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: DesignTokens.ink(context),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  switchInCurve: Curves.easeOutBack,
                  switchOutCurve: Curves.easeIn,
                  child: _showRewardBanner
                      ? Padding(
                          key: const Key('todo-reward-banner'),
                          padding: const EdgeInsets.only(top: 10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  accentGreen.withValues(alpha: 0.22),
                                  DesignTokens.warning.withValues(alpha: 0.18),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: accentGreen.withValues(alpha: 0.55),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  _allActiveReward
                                      ? LucideIcons.trophy
                                      : LucideIcons.circleCheck,
                                  size: 14,
                                  color: _allActiveReward
                                      ? DesignTokens.warning
                                      : accentGreen,
                                ),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: Text(
                                    _allActiveReward
                                        ? 'All active tasks completed!'
                                        : 'Activity completed! Great job${_lastCompletedTitle != null ? ' · $_lastCompletedTitle' : ''}',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: DesignTokens.ink(context),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : allActiveDone
                      ? Padding(
                          key: const Key('todo-all-done-ribbon'),
                          padding: const EdgeInsets.only(top: 10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: accentGreen.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(
                                color: accentGreen.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  LucideIcons.award,
                                  size: 13,
                                  color: accentGreen,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'All active tasks done',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: accentGreen,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
                const SizedBox(height: 10),
                for (var i = 0; i < _items.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  _TodoSwitchRow(
                    item: _items[i],
                    window: evaluateTodoActivityWindow(_items[i], now),
                    saving: _savingIds.contains(_items[i].id),
                    accentGreen: accentGreen,
                    onChanged: (next) => _toggle(_items[i], next),
                  ),
                ],
              ],
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _rewardController,
              builder: (context, _) {
                if (!_rewardController.isAnimating &&
                    _rewardController.value == 0.0) {
                  return const SizedBox.shrink();
                }
                if (_rewardController.isCompleted) {
                  return const SizedBox.shrink();
                }
                return CustomPaint(
                  painter: _RewardBurstPainter(
                    progress: _rewardController.value,
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _TodoSwitchRow extends StatelessWidget {
  final RoleTodoItem item;
  final TodoWindowStatus window;
  final bool saving;
  final Color accentGreen;
  final ValueChanged<bool> onChanged;

  const _TodoSwitchRow({
    required this.item,
    required this.window,
    required this.saving,
    required this.accentGreen,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isLocked = !window.isActive;
    final done = item.completed;

    final rowBg = done
        ? accentGreen.withValues(alpha: isDark ? 0.14 : 0.10)
        : isLocked
        ? DesignTokens.glassOverlay(context, 0.03)
        : DesignTokens.glassOverlay(context, 0.055);
    final rowBorder = done
        ? accentGreen.withValues(alpha: 0.45)
        : isLocked
        ? DesignTokens.borderFor(context).withValues(alpha: 0.45)
        : DesignTokens.borderFor(context);

    return AnimatedScale(
      scale: done ? 1.0 : 0.995,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutBack,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
        decoration: BoxDecoration(
          color: rowBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: rowBorder),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: Icon(
                done
                    ? LucideIcons.circleCheck
                    : isLocked
                    ? LucideIcons.clock
                    : LucideIcons.circleDot,
                key: ValueKey('${item.id}_${done}_$isLocked'),
                size: 14,
                color: done
                    ? accentGreen
                    : isLocked
                    ? DesignTokens.inkMutedFor(context)
                    : DesignTokens.primary,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      decoration: done ? TextDecoration.lineThrough : null,
                      color: isLocked && !done
                          ? DesignTokens.inkMutedFor(context)
                          : DesignTokens.ink(context),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 5,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: DesignTokens.glassOverlay(context, 0.08),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          item.scheduleLabel,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: DesignTokens.inkMutedFor(context),
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: isLocked
                              ? DesignTokens.glassOverlay(context, 0.06)
                              : accentGreen.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          isLocked ? 'Locked' : 'Active',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: isLocked
                                ? DesignTokens.inkMutedFor(context)
                                : accentGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            Tooltip(
              message: window.isActive
                  ? (done ? 'Mark as not done' : 'Mark activity done')
                  : window.inactiveReason,
              child: Transform.scale(
                scale: 0.78,
                child: Switch.adaptive(
                  key: Key('todo-switch-${item.id}'),
                  value: done,
                  activeTrackColor: DesignTokens.accentGreenStrong,
                  onChanged: window.isActive && !saving ? onChanged : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CircularGoalRingPainter extends CustomPainter {
  final double progress;
  final Color trackColor;
  final Color activeColor;

  _CircularGoalRingPainter({
    required this.progress,
    required this.trackColor,
    required this.activeColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (math.min(size.width, size.height) - 4) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0) return;
    final activePaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.4
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      math.pi * 2 * progress.clamp(0.0, 1.0),
      false,
      activePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _CircularGoalRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.activeColor != activeColor;
  }
}

class _RewardBurstPainter extends CustomPainter {
  final double progress;

  _RewardBurstPainter({required this.progress});

  static const _palette = [
    Color(0xFF4ADE80),
    Color(0xFFFBBF24),
    Color(0xFF38BDF8),
    Color(0xFFFFFFFF),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.0 || progress >= 1.0) return;

    final origin = Offset(size.width * 0.72, size.height * 0.24);
    final eased = Curves.easeOutCubic.transform(progress);
    final alpha = (1.0 - progress).clamp(0.0, 1.0);
    const particleCount = 16;

    for (var i = 0; i < particleCount; i++) {
      final angle =
          (math.pi * 2 / particleCount) * i + (i.isEven ? 0.14 : -0.1);
      final maxRadius = (size.shortestSide * 0.42) + (i % 3) * 14.0;
      final dist = maxRadius * eased;
      final gravityY = progress * progress * 22.0;
      final pos = Offset(
        origin.dx + math.cos(angle) * dist,
        origin.dy + math.sin(angle) * dist + gravityY,
      );

      final color = _palette[i % _palette.length].withValues(alpha: alpha);
      final paint = Paint()..color = color;
      final radius = (i % 3 == 0 ? 4.0 : 2.6) * (1.0 - progress * 0.35);

      if (i % 4 == 0) {
        // Draw 4-point sparkle star
        final path = Path()
          ..moveTo(pos.dx, pos.dy - radius * 1.4)
          ..lineTo(pos.dx + radius * 0.45, pos.dy - radius * 0.45)
          ..lineTo(pos.dx + radius * 1.4, pos.dy)
          ..lineTo(pos.dx + radius * 0.45, pos.dy + radius * 0.45)
          ..lineTo(pos.dx, pos.dy + radius * 1.4)
          ..lineTo(pos.dx - radius * 0.45, pos.dy + radius * 0.45)
          ..lineTo(pos.dx - radius * 1.4, pos.dy)
          ..lineTo(pos.dx - radius * 0.45, pos.dy - radius * 0.45)
          ..close();
        canvas.drawPath(path, paint);
      } else {
        canvas.drawCircle(pos, radius, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RewardBurstPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
