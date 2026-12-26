import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/domain/service_schedule_helper.dart';
import '../../core/models/app_models.dart';
import '../../core/offline/local_database.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/api_client.dart';
import '../../core/services/service_stats_importer.dart';
import '../../core/theme/design_tokens.dart';
import '../../shared/widgets/common_widgets.dart';
import '../../shared/widgets/error_handling.dart';
import '../../shared/widgets/skeletons.dart';
import '../../shared/widgets/spatial_widgets.dart';

const Map<String, String> kActivityTypeLabels = {
  'sunday_service': 'Sunday Church Service',
  'midweek_service': 'Midweek Service',
  'bible_study': 'Bible Study / Cell Meeting',
  'morning_prayer': 'Morning Prayer',
  'evening_prayer': 'Evening Prayer',
  'outreach': 'Evangelism / Outreach',
  'rehearsal': 'Ministry Rehearsal',
  'choir_rehearsal': 'Choir Rehearsal',
  'leadership_meeting': 'Leadership Meeting',
  'training': 'Training & Discipleship',
  'custom_meeting': 'Custom Activity / Meeting',
};

String activityTypeLabel(String type) =>
    kActivityTypeLabels[type] ??
    type
        .split('_')
        .where((s) => s.isNotEmpty)
        .map((s) => s[0].toUpperCase() + s.substring(1))
        .join(' ');

/// E01: Activities Calendar & Unified Activity List
class ActivitiesListScreen extends ConsumerStatefulWidget {
  const ActivitiesListScreen({super.key});

  @override
  ConsumerState<ActivitiesListScreen> createState() => _ActivitiesListScreenState();
}

class _ActivitiesListScreenState extends ConsumerState<ActivitiesListScreen> {
  final _newActivityFabKey = GlobalKey();
  bool _loading = true;
  String? _error;
  List<ActivityItem> _items = const [];
  String _typeFilter = 'all';

  void _openNewActivityFlyout() {
    var origin = Alignment.bottomRight;
    final box = _newActivityFabKey.currentContext?.findRenderObject() as RenderBox?;
    final size = MediaQuery.sizeOf(context);
    if (box != null && box.hasSize && size.width > 0 && size.height > 0) {
      final center = box.localToGlobal(box.size.center(Offset.zero));
      final ax = ((center.dx / size.width) * 2 - 1).clamp(-1.0, 1.0);
      final ay = ((center.dy / size.height) * 2 - 1).clamp(-1.0, 1.0);
      origin = Alignment(ax, ay);
    }

    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close New Activity form',
      barrierColor: Colors.black.withValues(alpha: 0.55),
      transitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (dlgCtx, _, _) => SafeArea(
        child: Align(
          alignment: Alignment.bottomRight,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 20, 24),
            child: _NewActivityFlyoutCard(
              onCreated: _load,
            ),
          ),
        ),
      ),
      transitionBuilder: (_, anim, _, child) {
        final curved = CurvedAnimation(
          parent: anim,
          curve: MotionTokens.springCurve,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
          child: ScaleTransition(
            scale: Tween<double>(begin: MotionTokens.popoverStartScale, end: 1.0).animate(curved),
            alignment: origin,
            child: child,
          ),
        );
      },
    );
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    final session = ref.read(authSessionProvider);
    setState(() {
      _loading = true;
      _error = null;
    });

    final tid = session.activeTenantId;
    final uid = session.uid ?? 'anon';
    if (tid == null) {
      if (mounted) setState(() { _loading = false; _error = 'No workspace active.'; });
      return;
    }

    final cacheKey = 'activities:$tid:${session.selectedBranchId ?? "all"}';
    try {
      final res = await ref.read(apiClientProvider).getJson(
        '/activities',
        tenantId: tid,
        query: {if (session.selectedBranchId != null) 'branchId': session.selectedBranchId!},
      );
      await ref.read(localDatabaseProvider).putSnapshot(cacheKey: cacheKey, tenantId: tid, userUid: uid, payload: res);
      final raw = res['activities'] as List<dynamic>? ?? const [];
      if (mounted) {
        setState(() {
          _items = raw.map((e) => ActivityItem.fromJson(e as Map<String, dynamic>)).toList();
          _loading = false;
        });
      }
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        final cached = await ref.read(localDatabaseProvider).getSnapshot(cacheKey: cacheKey, tenantId: tid, userUid: uid);
        if (cached != null && mounted) {
          final raw = cached['activities'] as List<dynamic>? ?? const [];
          setState(() {
            _items = raw.map((e) => ActivityItem.fromJson(e as Map<String, dynamic>)).toList();
            _loading = false;
          });
          return;
        }
      }
      if (mounted) setState(() { _error = e.message; _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _typeFilter == 'all'
        ? _items
        : _items.where((a) => a.activityType == _typeFilter).toList();

    final ctx = ref.watch(authSessionProvider).tenantContext;
    final width = MediaQuery.sizeOf(context).width;
    final hideTopBar = width >= 840;
    final isDesktop = width >= 960;

    final bodyContent = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: DesignTokens.space8),
        SpatialGlassPanel(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ScopeSelector(onChanged: _load),
              const SizedBox(height: DesignTokens.space8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ChoiceChip(
                      label: const Text('All'),
                      selected: _typeFilter == 'all',
                      onSelected: (_) => setState(() => _typeFilter = 'all'),
                    ),
                    ...kActivityTypeLabels.entries.map(
                      (e) => Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: ChoiceChip(
                          label: Text(e.value),
                          selected: _typeFilter == e.key,
                          onSelected: (_) => setState(() => _typeFilter = e.key),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: DesignTokens.space16),
        DelayedSkeletonWrapper(
          isLoading: _loading,
          skeleton: const SkeletonCardList(),
          onRetry: _load,
          child: _error != null
              ? ErrorRetryView(message: _error!, onRetry: _load)
              : filtered.isEmpty
                  ? EmptyStateView(
                      title: _typeFilter == 'all' ? 'No activities scheduled' : 'No matching activities',
                      subtitle: 'Create services, Bible studies, prayer meetings, rehearsals, outreach, or trainings.',
                      icon: LucideIcons.calendar,
                    )
                  : SpatialGlassPanel(
                      title: 'Services & Activities (${filtered.length})',
                      icon: LucideIcons.calendar,
                      child: Column(
                        children: [
                          for (var i = 0; i < filtered.length; i++) ...[
                            if (i > 0) const Divider(height: 1),
                            Builder(builder: (context) {
                              final a = filtered[i];
                              final statusChip = a.status == 'not_held'
                                  ? 'not_held'
                                  : (a.cancelledAt != null || a.status == 'cancelled')
                                      ? 'cancelled'
                                      : a.scheduleStatus == 'draft'
                                          ? 'draft'
                                          : null;
                              final timeLabel = (a.localStartTime != null && a.localClosingTime != null)
                                  ? '${a.localStartTime}-${a.localClosingTime}'
                                  : '(Times awaiting config)';
                              final venuePart = (a.venueOrRoom != null && a.venueOrRoom!.isNotEmpty)
                                  ? ' · ${a.venueOrRoom}'
                                  : '';
                              return ListTile(
                                leading: Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: a.isCancelledOrNotHeld
                                        ? DesignTokens.dangerSoft
                                        : DesignTokens.softSurface,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    a.mode == 'in_person' ? LucideIcons.calendar : LucideIcons.video,
                                    size: 18,
                                    color: a.isCancelledOrNotHeld
                                        ? const Color(0xFFFF3B5C)
                                        : DesignTokens.primaryPressed,
                                  ),
                                ),
                                title: Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(a.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                                    if (statusChip != null)
                                      ReportStatusChip(status: statusChip)
                                    else if (a.requiresServiceReport && a.reportOverallStatus != null)
                                      ReportStatusChip(
                                        status: a.reportOverallStatus!,
                                        overdue: a.reportDeadlineAt != null &&
                                            DateTime.tryParse(a.reportDeadlineAt!)?.isBefore(DateTime.now().toUtc()) == true &&
                                            a.reportOverallStatus != 'complete',
                                      ),
                                  ],
                                ),
                                subtitle: Text(
                                  '${activityTypeLabel(a.activityType)}$venuePart\n'
                                  '${a.serviceDateLocal ?? ''} $timeLabel · ${a.timezone}',
                                ),
                                isThreeLine: true,
                                trailing: const Icon(LucideIcons.chevronRight),
                                onTap: () => showDialog<void>(
                                  context: context,
                                  barrierColor: Colors.black.withValues(alpha: 0.72),
                                  builder: (_) => _ActivityActionPopupDialog(
                                    activity: a,
                                    onSaved: _load,
                                  ),
                                ),
                              );
                            }),
                          ],
                        ],
                      ),
                    ),
        ),
      ],
    );

    return Scaffold(
      appBar: hideTopBar
          ? null
          : AppBar(
              title: const Text('Activities'),
              actions: [
                IconButton(
                  tooltip: 'Participation Oversight',
                  onPressed: () => context.push('/oversight'),
                  icon: const Icon(LucideIcons.barChart3),
                ),
                IconButton(
                  tooltip: 'Activity Reports',
                  onPressed: () => context.push('/activities/sunday-report'),
                  icon: const Icon(LucideIcons.fileBarChart),
                ),
              ],
            ),
      floatingActionButton: (ctx?.can('canManageActivities') ?? false)
          ? Padding(
              padding: EdgeInsets.only(bottom: isDesktop ? 28 : 84),
              child: FloatingActionButton.extended(
                key: _newActivityFabKey,
                onPressed: _openNewActivityFlyout,
                backgroundColor: DesignTokens.accentGreen,
                foregroundColor: DesignTokens.accentGreenInk,
                icon: const Icon(LucideIcons.plus),
                label: const Text('New Activity'),
              ),
            )
          : null,
      body: SpatialBackdropShell(
        child: isDesktop
            ? SpatialDesktopPageFrame(
                onRefresh: _load,
                onQuickAdd: () => context.go('/activities'),
                child: bodyContent,
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 120),
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1280),
                      child: bodyContent,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// E02: Create or Edit Service / Activity Schedule & Section Owners
class CreateActivityScreen extends ConsumerStatefulWidget {
  final String? editActivityId;
  const CreateActivityScreen({super.key, this.editActivityId});

  @override
  ConsumerState<CreateActivityScreen> createState() => _CreateActivityScreenState();
}

class _CreateActivityScreenState extends ConsumerState<CreateActivityScreen> {
  final _titleCtrl = TextEditingController();
  final _purposeCtrl = TextEditingController();
  final _venueCtrl = TextEditingController();
  final _serviceDateCtrl = TextEditingController();
  final _closingDateCtrl = TextEditingController();
  final _startTimeCtrl = TextEditingController();
  final _closingTimeCtrl = TextEditingController();
  final _delaysCtrl = TextEditingController();
  final _deadlineMinutesCtrl = TextEditingController();

  String? _selectedBranchId;
  String? _selectedTemplateId;
  String _activityType = 'sunday_service';
  String _mode = 'in_person';
  String _timezone = 'Africa/Accra';
  String _recurrencePattern = 'none';
  int _recurrenceCount = 4;
  String _scheduleStatus = 'published';
  String _lateEveningPolicy = 'respect_quiet_hours';
  bool _overnightEndsNextDay = false;
  bool _requiresServiceReport = true;
  bool _saveAsTemplate = false;
  bool _useActualClosingForReminders = false;
  bool _recordingConsentNotice = false;

  List<GroupItem> _groups = const [];
  final Set<String> _selectedGroupIds = <String>{};

  String? _serviceRecorderUid;
  String? _actingServiceRecorderUid;
  String? _attendanceOwnerUid;
  String? _financeOwnerUid;
  String? _reviewerUid;

  bool _loadingExisting = false;
  bool _isRecurringSeries = false;
  bool _saving = false;
  bool _checkingServerPreview = false;
  ServiceSchedulePreview? _serverPreview;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initDefaults();
    Future.microtask(_loadGroups);
    if (widget.editActivityId != null) {
      Future.microtask(_loadExistingActivity);
    }
  }

  Future<void> _loadGroups() async {
    final tid = ref.read(authSessionProvider).activeTenantId;
    if (tid == null) return;
    try {
      final res = await ref.read(apiClientProvider).getJson('/groups', tenantId: tid);
      final raw = res['groups'] as List<dynamic>? ?? const [];
      if (mounted) {
        setState(() => _groups = raw.map((e) => GroupItem.fromJson(e as Map<String, dynamic>)).toList());
      }
    } catch (_) {
      // Groups selector remains optional if offline without cache.
    }
  }

  void _initDefaults() {
    final session = ref.read(authSessionProvider);
    final ctx = session.tenantContext;
    final branches = ctx?.branches ?? const [];
    final branchId = session.selectedBranchId ?? (branches.isNotEmpty ? branches.first.id : null);
    _selectedBranchId = branchId;
    _serviceDateCtrl.text = _nextSundayYmd();
    _closingDateCtrl.text = _serviceDateCtrl.text;
    // IMPORTANT: Never invent a default starting time or 12:00 closing time for new services.
    _startTimeCtrl.text = '';
    _closingTimeCtrl.text = '';
    _applyBranchDefaults(branchId, overrideScheduleFields: false);
  }

  String _nextSundayYmd() {
    final now = DateTime.now();
    final daysUntilSunday = (DateTime.sunday - now.weekday) % 7;
    final d = now.add(Duration(days: daysUntilSunday));
    return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  void _applyBranchDefaults(String? branchId, {bool overrideScheduleFields = true}) {
    final ctx = ref.read(authSessionProvider).tenantContext;
    if (ctx == null) return;
    final delays = ctx.effectiveDelaysForBranch(branchId);
    final deadline = ctx.effectiveDeadlineForBranch(branchId);
    final useActual = ctx.effectiveUseActualClosingForBranch(branchId);
    BranchModel? selectedBranch;
    if (branchId != null) {
      for (final b in ctx.branches) {
        if (b.id == branchId) {
          selectedBranch = b;
          break;
        }
      }
    }
    _timezone = selectedBranch?.timezone ?? ctx.defaultTimezone;
    if (overrideScheduleFields || _delaysCtrl.text.trim().isEmpty) {
      _delaysCtrl.text = delays.join(', ');
    }
    if (overrideScheduleFields || _deadlineMinutesCtrl.text.trim().isEmpty) {
      _deadlineMinutesCtrl.text = deadline.toString();
    }
    if (overrideScheduleFields) {
      _useActualClosingForReminders = useActual;
      _serviceRecorderUid ??= selectedBranch?.defaultServiceRecorderUid;
      _actingServiceRecorderUid ??= selectedBranch?.actingServiceRecorderUid;
    } else {
      _useActualClosingForReminders = useActual;
      _serviceRecorderUid = selectedBranch?.defaultServiceRecorderUid;
      _actingServiceRecorderUid = selectedBranch?.actingServiceRecorderUid;
      _financeOwnerUid = null;
      _reviewerUid = null;
    }
  }

  void _applyTemplate(WeeklyTemplateModel tpl) {
    setState(() {
      _selectedTemplateId = tpl.id;
      if (_titleCtrl.text.trim().isEmpty) _titleCtrl.text = tpl.title;
      _activityType = tpl.activityType;
      _overnightEndsNextDay = tpl.overnightEndsNextDay;
      if (tpl.localStartTime != null) _startTimeCtrl.text = tpl.localStartTime!;
      if (tpl.localClosingTime != null) _closingTimeCtrl.text = tpl.localClosingTime!;
      if (tpl.defaultTimezone != null && tpl.defaultTimezone!.isNotEmpty) {
        _timezone = tpl.defaultTimezone!;
      }
      if (tpl.reportReminderDelaysMinutes != null && tpl.reportReminderDelaysMinutes!.isNotEmpty) {
        _delaysCtrl.text = tpl.reportReminderDelaysMinutes!.join(', ');
      }
      if (tpl.reportDeadlineMinutes != null) {
        _deadlineMinutesCtrl.text = tpl.reportDeadlineMinutes.toString();
      }
      _requiresServiceReport = true;
      if (_overnightEndsNextDay && _serviceDateCtrl.text.trim().isNotEmpty) {
        _closingDateCtrl.text = ServiceScheduleHelper.addDaysToYmd(_serviceDateCtrl.text.trim(), 1);
      }
      _serverPreview = null;
    });
  }

  Future<void> _loadExistingActivity() async {
    final editId = widget.editActivityId;
    if (editId == null) return;
    setState(() { _loadingExisting = true; _error = null; });
    try {
      final res = await ref.read(apiClientProvider).getJson(
        '/activities/$editId',
        tenantId: ref.read(authSessionProvider).activeTenantId,
      );
      final act = (res['activity'] as Map<String, dynamic>?) ?? const {};
      final partGroups = (res['participatingGroups'] as List<dynamic>?) ?? const [];

      final delaysList = _parseActDelays(act);
      if (mounted) {
        setState(() {
          _selectedBranchId = act['branchId'] as String? ?? _selectedBranchId;
          _titleCtrl.text = (act['title'] as String?) ?? '';
          _purposeCtrl.text = (act['purpose'] as String?) ?? '';
          _venueCtrl.text = (act['venueOrRoom'] as String?) ?? '';
          _activityType = (act['activityType'] as String?) ?? 'sunday_service';
          _mode = (act['mode'] as String?) ?? 'in_person';
          _timezone = (act['timezone'] as String?) ?? _timezone;
          _serviceDateCtrl.text = (act['serviceDateLocal'] as String?) ?? _serviceDateCtrl.text;
          _closingDateCtrl.text = (act['closingDateLocal'] as String?) ?? _serviceDateCtrl.text;
          _startTimeCtrl.text = (act['localStartTime'] as String?) ?? '';
          _closingTimeCtrl.text = (act['localClosingTime'] as String?) ?? '';
          _overnightEndsNextDay = act['overnightEndsNextDay'] == true;
          _recurrencePattern = (act['recurrencePattern'] as String?) ?? 'none';
          _scheduleStatus = (act['scheduleStatus'] as String?) ?? 'published';
          _lateEveningPolicy = (act['lateEveningPolicy'] as String?) ?? 'respect_quiet_hours';
          _requiresServiceReport =
              (act['requiresServiceReport'] as bool?) ?? true;
          _useActualClosingForReminders =
              act['useActualClosingForReminders'] == true || _useActualClosingForReminders;
          _selectedGroupIds.clear();
          if (act['groupId'] is String && (act['groupId'] as String).isNotEmpty) {
            _selectedGroupIds.add(act['groupId'] as String);
          }
          if (act['participatingGroupIds'] is List) {
            for (final id in (act['participatingGroupIds'] as List<dynamic>)) {
              if (id is String && id.isNotEmpty) _selectedGroupIds.add(id);
            }
          }
          for (final g in partGroups) {
            if (g is Map && g['id'] is String) {
              _selectedGroupIds.add(g['id'] as String);
            }
          }
          _delaysCtrl.text = delaysList.join(', ');
          _deadlineMinutesCtrl.text =
              ((act['reportDeadlineMinutes'] as num?)?.toInt() ?? 360).toString();
          _serviceRecorderUid = act['serviceRecorderUid'] as String?;
          _actingServiceRecorderUid = act['actingServiceRecorderUid'] as String?;
          _attendanceOwnerUid = act['attendanceOwnerUid'] as String?;
          _financeOwnerUid = act['financeOwnerUid'] as String?;
          _reviewerUid = act['reviewerUid'] as String?;
          _isRecurringSeries = (act['templateId'] != null) ||
              (act['seriesId'] != null) ||
              (_recurrencePattern != 'none');
          _loadingExisting = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loadingExisting = false;
        });
      }
    }
  }

  List<int> _parseActDelays(Map<String, dynamic> act) {
    final rawList = act['reportReminderDelaysMinutes'];
    if (rawList is List && rawList.isNotEmpty) {
      return rawList.map((e) => (e as num).toInt()).toList();
    }
    final rawJson = act['reportReminderDelaysJson'] as String?;
    if (rawJson != null && rawJson.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawJson);
        if (decoded is List && decoded.isNotEmpty) {
          return decoded.map((e) => (e as num).toInt()).toList();
        }
      } catch (_) {}
    }
    final ctx = ref.read(authSessionProvider).tenantContext;
    return ctx?.effectiveDelaysForBranch(act['branchId'] as String?) ?? const [15, 120, 300];
  }

  List<int> _currentDelays() => ServiceScheduleHelper.parseDelaysCsv(_delaysCtrl.text);

  int _currentDeadlineMinutes() =>
      int.tryParse(_deadlineMinutesCtrl.text.trim())?.clamp(15, 20160) ?? 360;

  ServiceSchedulePreview _computeLocalPreview() {
    return ServiceScheduleHelper.computePreview(
      timezone: _timezone,
      serviceDate: _serviceDateCtrl.text.trim(),
      closingDate: _closingDateCtrl.text.trim(),
      startTime: _startTimeCtrl.text.trim(),
      closingTime: _closingTimeCtrl.text.trim(),
      overnightEndsNextDay: _overnightEndsNextDay,
      scheduleStatus: _scheduleStatus,
      reminderDelaysMinutes: _currentDelays(),
      reportDeadlineMinutes: _currentDeadlineMinutes(),
      useActualClosingForReminders: _useActualClosingForReminders,
    );
  }

  Future<void> _verifyOnServer() async {
    if (ref.read(authSessionProvider).activeTenantId == null) {
      setState(() => _serverPreview = _computeLocalPreview());
      return;
    }
    setState(() { _checkingServerPreview = true; _error = null; });
    try {
      final res = await ref.read(apiClientProvider).postJson(
        '/activities/schedule/preview',
        tenantId: ref.read(authSessionProvider).activeTenantId,
        body: {
          'branchId': _selectedBranchId,
          'serviceDate': _serviceDateCtrl.text.trim(),
          if (_closingDateCtrl.text.trim().isNotEmpty) 'closingDate': _closingDateCtrl.text.trim(),
          'startTime': _startTimeCtrl.text.trim().isEmpty ? null : _startTimeCtrl.text.trim(),
          'closingTime': _closingTimeCtrl.text.trim().isEmpty ? null : _closingTimeCtrl.text.trim(),
          'overnightEndsNextDay': _overnightEndsNextDay,
          'timezone': _timezone,
          'scheduleStatus': _scheduleStatus,
          'reportReminderDelaysMinutes': _currentDelays(),
          'reportDeadlineMinutes': _currentDeadlineMinutes(),
          'useActualClosingForReminders': _useActualClosingForReminders,
        },
      );
      if (mounted) {
        setState(() {
          _serverPreview = ServiceSchedulePreview.fromJson(res);
          _checkingServerPreview = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _checkingServerPreview = false;
        });
      }
    }
  }

  Future<String?> _askRecurrenceScope() async {
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Apply Recurring Schedule Change'),
        content: const Text(
          'Should this schedule and owner update apply only to this occurrence, or to this and future occurrences? Historical services and submitted reports are preserved.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop('single'),
            child: const Text('This occurrence only'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop('this_and_future'),
            child: const Text('This & future occurrences'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _purposeCtrl.dispose();
    _venueCtrl.dispose();
    _serviceDateCtrl.dispose();
    _closingDateCtrl.dispose();
    _startTimeCtrl.dispose();
    _closingTimeCtrl.dispose();
    _delaysCtrl.dispose();
    _deadlineMinutesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final preview = _computeLocalPreview();
    if (_titleCtrl.text.trim().length < 2) {
      setState(() => _error = 'Please enter a service or activity title (at least 2 characters).');
      return;
    }
    if (!preview.valid) {
      setState(() => _error = preview.validationError ?? 'Please fix invalid service times before saving.');
      return;
    }
    final session = ref.read(authSessionProvider);
    final branchId = _selectedBranchId ?? session.selectedBranchId;
    if (branchId == null) {
      setState(() => _error = 'Select a church branch.');
      return;
    }

    String editScope = 'single';
    if (widget.editActivityId != null && _isRecurringSeries) {
      final chosen = await _askRecurrenceScope();
      if (chosen == null) return;
      editScope = chosen;
    }

    setState(() { _saving = true; _error = null; });

    final startClean = _startTimeCtrl.text.trim().isEmpty ? null : _startTimeCtrl.text.trim();
    final closeClean = _closingTimeCtrl.text.trim().isEmpty ? null : _closingTimeCtrl.text.trim();
    final closeDateClean = _closingDateCtrl.text.trim().isEmpty ? null : _closingDateCtrl.text.trim();
    final purposeClean = _purposeCtrl.text.trim().isEmpty ? null : _purposeCtrl.text.trim();
    final venueClean = _venueCtrl.text.trim().isEmpty ? null : _venueCtrl.text.trim();
    final selectedGroups = _selectedGroupIds.toList();

    try {
      if (widget.editActivityId != null) {
        await ref.read(syncOutboxProvider.notifier).submitOrQueue(
          actionType: 'update_service_schedule',
          endpointPath: '/activities/${widget.editActivityId}/schedule',
          payload: {
            'action': 'update_schedule',
            'editScope': editScope,
            'title': _titleCtrl.text.trim(),
            'purpose': purposeClean,
            'venueOrRoom': venueClean,
            'participatingGroupIds': selectedGroups,
            'serviceDate': _serviceDateCtrl.text.trim(),
            'closingDate': closeDateClean,
            'startTime': startClean,
            'closingTime': closeClean,
            'overnightEndsNextDay': _overnightEndsNextDay,
            'timezone': _timezone,
            'scheduleStatus': _scheduleStatus,
            'requiresServiceReport': _requiresServiceReport,
            'lateEveningPolicy': _lateEveningPolicy,
            'serviceRecorderUid': _serviceRecorderUid,
            'actingServiceRecorderUid': _actingServiceRecorderUid,
            'attendanceOwnerUid': _attendanceOwnerUid,
            'financeOwnerUid': _financeOwnerUid,
            'reviewerUid': _reviewerUid,
            if (_requiresServiceReport) 'reportReminderDelaysMinutes': _currentDelays(),
            if (_requiresServiceReport) 'reportDeadlineMinutes': _currentDeadlineMinutes(),
            'useActualClosingForReminders': _useActualClosingForReminders,
          },
        );
      } else {
        await ref.read(syncOutboxProvider.notifier).submitOrQueue(
          actionType: 'create_activity',
          endpointPath: '/activities',
          payload: {
            'branchId': branchId,
            'groupId': selectedGroups.isNotEmpty ? selectedGroups.first : null,
            'participatingGroupIds': selectedGroups,
            'title': _titleCtrl.text.trim(),
            'purpose': purposeClean,
            'venueOrRoom': venueClean,
            'activityType': _activityType,
            'mode': _mode,
            'serviceDate': _serviceDateCtrl.text.trim(),
            'closingDate': closeDateClean,
            'startTime': ?startClean,
            'closingTime': ?closeClean,
            'overnightEndsNextDay': _overnightEndsNextDay,
            'recurrencePattern': _recurrencePattern,
            'recurrenceCount': _recurrencePattern == 'none' ? 1 : _recurrenceCount,
            'saveAsTemplate': _saveAsTemplate,
            'scheduleStatus': _scheduleStatus,
            'requiresServiceReport': _requiresServiceReport,
            'lateEveningPolicy': _lateEveningPolicy,
            'timezone': _timezone,
            'serviceRecorderUid': _serviceRecorderUid,
            'actingServiceRecorderUid': _actingServiceRecorderUid,
            'attendanceOwnerUid': _attendanceOwnerUid,
            'financeOwnerUid': _financeOwnerUid,
            'reviewerUid': _reviewerUid,
            if (_requiresServiceReport) 'reportReminderDelaysMinutes': _currentDelays(),
            if (_requiresServiceReport) 'reportDeadlineMinutes': _currentDeadlineMinutes(),
            'useActualClosingForReminders': _useActualClosingForReminders,
            'recordingEnabled': _recordingConsentNotice,
          },
        );
      }
      if (mounted) {
        final router = GoRouter.maybeOf(context);
        if (router != null && router.canPop()) {
          router.pop();
        } else {
          Navigator.of(context).maybePop();
        }
      }
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _saving = false; });
    }
  }

  Widget _staffDropdown({
    required String label,
    required String? value,
    required List<StaffMemberModel> staff,
    required ValueChanged<String?> onChanged,
  }) {
    final ids = staff.map((s) => s.uid).toSet();
    final safeValue = (value != null && ids.contains(value)) ? value : null;
    return DropdownButtonFormField<String?>(
      key: ValueKey('$label-$safeValue-${staff.length}'),
      initialValue: safeValue,
      decoration: InputDecoration(labelText: label),
      isExpanded: true,
      items: [
        const DropdownMenuItem<String?>(
          value: null,
          child: Text('Branch default / unassigned'),
        ),
        ...staff.map(
          (s) => DropdownMenuItem<String?>(
            value: s.uid,
            child: Text('${s.displayName} (${s.roles.join(', ')})'),
          ),
        ),
      ],
      onChanged: onChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctx = ref.watch(authSessionProvider).tenantContext;
    final branches = ctx?.branches ?? const <BranchModel>[];
    final staff = ctx?.staffDirectory ?? const <StaffMemberModel>[];
    final branchTemplates = (ctx?.weeklyTemplates ?? const <WeeklyTemplateModel>[])
        .where((t) => _selectedBranchId == null || t.branchId == null || t.branchId == _selectedBranchId)
        .toList();
    final tzChoices = <String>[
      ...kCommonChurchTimezones,
      if (!kCommonChurchTimezones.contains(_timezone)) _timezone,
    ];
    final preview = _serverPreview ?? _computeLocalPreview();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.editActivityId != null ? 'Edit Service Schedule' : 'Create Service / Activity'),
      ),
      body: _loadingExisting
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(DesignTokens.space16),
              children: [
                if (widget.editActivityId == null && branchTemplates.isNotEmpty) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(DesignTokens.space12),
                      child: DropdownButtonFormField<String?>(
                        key: ValueKey('tpl-$_selectedBranchId-$_selectedTemplateId'),
                        initialValue: branchTemplates.any((t) => t.id == _selectedTemplateId)
                            ? _selectedTemplateId
                            : null,
                        decoration: const InputDecoration(
                          labelText: 'Optional: Prefill from Branch Weekly Template',
                        ),
                        isExpanded: true,
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('Custom / Blank schedule (no auto-filled times)'),
                          ),
                          ...branchTemplates.map(
                            (t) => DropdownMenuItem<String?>(
                              value: t.id,
                              child: Text(
                                '${t.title} (${t.localStartTime ?? '??'}–${t.localClosingTime ?? '??'})',
                              ),
                            ),
                          ),
                        ],
                        onChanged: (id) {
                          if (id == null) {
                            setState(() => _selectedTemplateId = null);
                            return;
                          }
                          final tpl = branchTemplates.firstWhere((t) => t.id == id);
                          _applyTemplate(tpl);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: DesignTokens.space12),
                ],
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(DesignTokens.space16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (branches.isNotEmpty) ...[
                          DropdownButtonFormField<String>(
                            key: ValueKey('br-$_selectedBranchId-${branches.length}'),
                            initialValue: branches.any((b) => b.id == _selectedBranchId)
                                ? _selectedBranchId
                                : branches.first.id,
                            decoration: const InputDecoration(labelText: 'Church Branch *'),
                            isExpanded: true,
                            items: branches
                                .map((b) => DropdownMenuItem(value: b.id, child: Text(b.name)))
                                .toList(),
                            onChanged: widget.editActivityId != null
                                ? null
                                : (v) {
                                    setState(() {
                                      _selectedBranchId = v;
                                      _applyBranchDefaults(v, overrideScheduleFields: true);
                                      _serverPreview = null;
                                    });
                                  },
                          ),
                          const SizedBox(height: DesignTokens.space12),
                        ],
                        TextField(
                          controller: _titleCtrl,
                          decoration: InputDecoration(
                            labelText: 'Service / Activity Name *',
                            errorText: _titleCtrl.text.isNotEmpty && _titleCtrl.text.trim().length < 2
                                ? 'Enter at least 2 characters'
                                : null,
                          ),
                          onChanged: (_) => setState(() {
                            _serverPreview = null;
                            _error = null;
                          }),
                        ),
                        const SizedBox(height: DesignTokens.space12),
                        TextField(
                          controller: _purposeCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Purpose / Theme (optional)',
                            hintText: 'e.g. Choir ministration practice, Weekly youth fellowship',
                          ),
                        ),
                        const SizedBox(height: DesignTokens.space12),
                        TextField(
                          controller: _venueCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Venue / Meeting Room (optional)',
                            hintText: 'e.g. Main Auditorium, Choir Loft, Zoom Room 1',
                          ),
                        ),
                        const SizedBox(height: DesignTokens.space12),
                        DropdownButtonFormField<String>(
                          key: ValueKey('type-$_activityType'),
                          initialValue: kActivityTypeLabels.containsKey(_activityType)
                              ? _activityType
                              : 'custom_meeting',
                          decoration: const InputDecoration(labelText: 'Activity Type'),
                          isExpanded: true,
                          items: kActivityTypeLabels.entries
                              .map(
                                (e) => DropdownMenuItem(value: e.key, child: Text(e.value)),
                              )
                              .toList(),
                          onChanged: widget.editActivityId != null
                              ? null
                              : (v) {
                                  setState(() {
                                    _activityType = v ?? 'sunday_service';
                                    _serverPreview = null;
                                  });
                                },
                        ),
                        Builder(
                          builder: (context) {
                            final pol = ActivityReportPolicyModel.forType(_activityType);
                            final parts = <String>[
                              if (pol.requireAttendance) 'Named Attendance',
                              if (pol.requireMinistryNotes) 'Activity Notes',
                              if (pol.includeFirstTimers) 'First-Timers',
                              if (pol.includeDecisionsForChrist) 'Decisions',
                              if (pol.includeOutreachSummary) 'Outreach Contacts',
                              if (pol.includeOfferings) 'Offerings (Finance-protected)',
                            ];
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                'Tailored report fields: ${parts.join(', ')}'
                                '${!pol.includeOfferings ? ' (Offerings & Decisions omitted)' : ''}',
                                style: const TextStyle(fontSize: 12, color: DesignTokens.inkSecondary),
                              ),
                            );
                          },
                        ),
                        if (_groups.isNotEmpty) ...[
                          const SizedBox(height: DesignTokens.space12),
                          Text(
                            'Participating Groups (deduplicated expected roster)',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: _groups
                                .where((g) =>
                                    _selectedBranchId == null ||
                                    g.scopeType == 'tenant' ||
                                    g.branchId == _selectedBranchId ||
                                    g.branchIds.contains(_selectedBranchId))
                                .map((g) {
                              final selected = _selectedGroupIds.contains(g.id);
                              return FilterChip(
                                label: Text(g.name),
                                selected: selected,
                                onSelected: (sel) {
                                  setState(() {
                                    if (sel) {
                                      _selectedGroupIds.add(g.id);
                                    } else {
                                      _selectedGroupIds.remove(g.id);
                                    }
                                  });
                                },
                              );
                            }).toList(),
                          ),
                        ],
                        const SizedBox(height: DesignTokens.space12),
                        DropdownButtonFormField<String>(
                          key: ValueKey('mode-$_mode'),
                          initialValue: _mode,
                          decoration: const InputDecoration(labelText: 'Meeting Mode'),
                          isExpanded: true,
                          items: const [
                            DropdownMenuItem(value: 'in_person', child: Text('In Person')),
                            DropdownMenuItem(value: 'online', child: Text('Online (LiveKit Audio/Video)')),
                            DropdownMenuItem(value: 'hybrid', child: Text('Hybrid')),
                          ],
                          onChanged: (v) => setState(() => _mode = v ?? 'in_person'),
                        ),
                        if (_mode != 'in_person')
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Enable Recording (Shows Consent Notice on Join)'),
                            value: _recordingConsentNotice,
                            onChanged: (v) => setState(() => _recordingConsentNotice = v),
                          ),
                        const SizedBox(height: DesignTokens.space12),
                        DropdownButtonFormField<String>(
                          key: ValueKey('status-$_scheduleStatus'),
                          initialValue: _scheduleStatus,
                          decoration: const InputDecoration(
                            labelText: 'Schedule Status (Draft skips reminders until published)',
                          ),
                          isExpanded: true,
                          items: const [
                            DropdownMenuItem(
                              value: 'published',
                              child: Text('Published (generate report reminders)'),
                            ),
                            DropdownMenuItem(
                              value: 'draft',
                              child: Text('Draft (awaiting schedule confirmation)'),
                            ),
                          ],
                          onChanged: (v) => setState(() {
                            _scheduleStatus = v ?? 'published';
                            _serverPreview = null;
                          }),
                        ),
                        const SizedBox(height: DesignTokens.space12),
                        DropdownButtonFormField<String>(
                          key: ValueKey('tz-$_timezone'),
                          initialValue: _timezone,
                          decoration: const InputDecoration(labelText: 'Branch / Service Timezone (IANA) *'),
                          isExpanded: true,
                          items: tzChoices
                              .map((z) => DropdownMenuItem(value: z, child: Text(z)))
                              .toList(),
                          onChanged: (v) => setState(() {
                            _timezone = v ?? 'Africa/Accra';
                            _serverPreview = null;
                          }),
                        ),
                        const SizedBox(height: DesignTokens.space12),
                        TextField(
                          controller: _serviceDateCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Service Date (YYYY-MM-DD) *',
                            hintText: '2026-11-22',
                          ),
                          onChanged: (v) => setState(() {
                            if (!_overnightEndsNextDay) {
                              _closingDateCtrl.text = v.trim();
                            } else if (_closingDateCtrl.text.trim() == v.trim()) {
                              _closingDateCtrl.text = ServiceScheduleHelper.addDaysToYmd(v.trim(), 1);
                            }
                            _serverPreview = null;
                          }),
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Overnight service (closes on next date)'),
                          value: _overnightEndsNextDay,
                          onChanged: (v) {
                            setState(() {
                              _overnightEndsNextDay = v;
                              final svc = _serviceDateCtrl.text.trim();
                              if (v && svc.isNotEmpty && _closingDateCtrl.text.trim() == svc) {
                                _closingDateCtrl.text = ServiceScheduleHelper.addDaysToYmd(svc, 1);
                              } else if (!v && svc.isNotEmpty) {
                                _closingDateCtrl.text = svc;
                              }
                              _serverPreview = null;
                            });
                          },
                        ),
                        if (_overnightEndsNextDay) ...[
                          TextField(
                            controller: _closingDateCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Closing Date (Next Day, YYYY-MM-DD) *',
                              hintText: '2026-11-23',
                            ),
                            onChanged: (_) => setState(() => _serverPreview = null),
                          ),
                          const SizedBox(height: DesignTokens.space12),
                        ],
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _startTimeCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Start Time (HH:MM)',
                                  hintText: 'e.g. 09:00',
                                ),
                                onChanged: (_) => setState(() => _serverPreview = null),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextField(
                                controller: _closingTimeCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Closing Time (HH:MM)',
                                  hintText: 'e.g. 12:00 or 14:00',
                                ),
                                onChanged: (_) => setState(() => _serverPreview = null),
                              ),
                            ),
                          ],
                        ),
                        if (widget.editActivityId == null) ...[
                          const SizedBox(height: DesignTokens.space12),
                          DropdownButtonFormField<String>(
                            key: ValueKey('rec-$_recurrencePattern'),
                            initialValue: _recurrencePattern,
                            decoration: const InputDecoration(labelText: 'Recurrence'),
                            items: const [
                              DropdownMenuItem(value: 'none', child: Text('One-time service')),
                              DropdownMenuItem(value: 'weekly', child: Text('Weekly (e.g. Every Sunday)')),
                              DropdownMenuItem(value: 'biweekly', child: Text('Every 2 weeks')),
                              DropdownMenuItem(value: 'daily', child: Text('Daily')),
                              DropdownMenuItem(value: 'monthly', child: Text('Monthly')),
                            ],
                            onChanged: (v) => setState(() => _recurrencePattern = v ?? 'none'),
                          ),
                          if (_recurrencePattern != 'none') ...[
                            const SizedBox(height: DesignTokens.space8),
                            DropdownButtonFormField<int>(
                              key: ValueKey('reccnt-$_recurrenceCount'),
                              initialValue: _recurrenceCount,
                              decoration: const InputDecoration(labelText: 'Occurrences to create now'),
                              items: const [2, 4, 6, 8, 12]
                                  .map((c) => DropdownMenuItem(value: c, child: Text('$c occurrences')))
                                  .toList(),
                              onChanged: (v) => setState(() => _recurrenceCount = v ?? 4),
                            ),
                          ],
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Save schedule as reusable branch template'),
                            value: _saveAsTemplate,
                            onChanged: (v) => setState(() => _saveAsTemplate = v),
                          ),
                        ],
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Requires Service Report & Section Reminders'),
                          value: _requiresServiceReport,
                          onChanged: (v) => setState(() {
                            _requiresServiceReport = v;
                            _serverPreview = null;
                          }),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_requiresServiceReport) ...[
                  const SizedBox(height: DesignTokens.space12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(DesignTokens.space16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Responsible Team & Reminder Rules',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: DesignTokens.space12),
                          _staffDropdown(
                            label: 'Accountable Report Owner / Recorder',
                            value: _serviceRecorderUid,
                            staff: staff,
                            onChanged: (v) => setState(() => _serviceRecorderUid = v),
                          ),
                          const SizedBox(height: DesignTokens.space8),
                          _staffDropdown(
                            label: 'Acting Replacement Recorder',
                            value: _actingServiceRecorderUid,
                            staff: staff,
                            onChanged: (v) => setState(() => _actingServiceRecorderUid = v),
                          ),
                          const SizedBox(height: DesignTokens.space8),
                          _staffDropdown(
                            label: 'Attendance Team Owner',
                            value: _attendanceOwnerUid,
                            staff: staff,
                            onChanged: (v) => setState(() => _attendanceOwnerUid = v),
                          ),
                          if (ActivityReportPolicyModel.forType(_activityType).includeOfferings) ...[
                            const SizedBox(height: DesignTokens.space8),
                            _staffDropdown(
                              label: 'Treasurer / Finance Officer',
                              value: _financeOwnerUid,
                              staff: staff,
                              onChanged: (v) => setState(() => _financeOwnerUid = v),
                            ),
                          ],
                          const SizedBox(height: DesignTokens.space8),
                          _staffDropdown(
                            label: 'Reviewing Leader / Pastor',
                            value: _reviewerUid,
                            staff: staff,
                            onChanged: (v) => setState(() => _reviewerUid = v),
                          ),
                          const SizedBox(height: DesignTokens.space12),
                          DropdownButtonFormField<String>(
                            key: ValueKey('lep-$_lateEveningPolicy'),
                            initialValue: _lateEveningPolicy,
                            decoration: const InputDecoration(
                              labelText: 'Quiet-Hours / Late-Evening Reminder Policy',
                            ),
                            isExpanded: true,
                            items: const [
                              DropdownMenuItem(
                                value: 'respect_quiet_hours',
                                child: Text('Respect quiet hours (defer late-night pushes to 06:00 local)'),
                              ),
                              DropdownMenuItem(
                                value: 'send_immediately',
                                child: Text('Send immediately after closing time'),
                              ),
                            ],
                            onChanged: (v) => setState(() {
                              _lateEveningPolicy = v ?? 'respect_quiet_hours';
                              _serverPreview = null;
                            }),
                          ),
                          const SizedBox(height: DesignTokens.space12),
                          TextField(
                            controller: _delaysCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Reminder delays after closing (minutes, CSV)',
                              hintText: 'Suggested: 15, 120, 300',
                            ),
                            onChanged: (_) => setState(() => _serverPreview = null),
                          ),
                          const SizedBox(height: DesignTokens.space8),
                          TextField(
                            controller: _deadlineMinutesCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Submission deadline after closing (minutes)',
                              hintText: 'Suggested: 360 (6 hours)',
                            ),
                            onChanged: (_) => setState(() => _serverPreview = null),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Use recorded actual closing time as reminder basis'),
                            subtitle: const Text(
                              'Requires explicit church leadership policy; scheduled closing time is used otherwise.',
                            ),
                            value: _useActualClosingForReminders,
                            onChanged: (v) => setState(() {
                              _useActualClosingForReminders = v;
                              _serverPreview = null;
                            }),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: DesignTokens.space12),
                ScheduleReminderPreviewCard(
                  preview: preview,
                  heading: 'Local Service & Reminder Times ($_timezone)',
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: _checkingServerPreview ? null : _verifyOnServer,
                    icon: const Icon(LucideIcons.refreshCw, size: 15),
                    label: Text(
                      _checkingServerPreview ? 'Checking on server...' : 'Verify Schedule Preview on Server',
                    ),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 6),
                  TypedErrorBanner(
                    error: _error!,
                    onRetry: _submit,
                  ),
                ],
                const SizedBox(height: DesignTokens.space12),
                Builder(
                  builder: (context) {
                    final canSubmit = !_saving &&
                        _titleCtrl.text.trim().length >= 2 &&
                        preview.valid &&
                        (_selectedBranchId ?? ref.read(authSessionProvider).selectedBranchId) != null;
                    return ElevatedButton(
                      onPressed: canSubmit ? _submit : null,
                      child: _saving
                          ? const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                ),
                                SizedBox(width: 8),
                                Text('Saving to database...'),
                              ],
                            )
                          : Text(
                              widget.editActivityId != null
                                  ? 'Save Schedule Changes'
                                  : 'Save Service Schedule',
                            ),
                    );
                  },
                ),
                const SizedBox(height: 32),
              ],
            ),
    );
  }
}

/// E03: Activity Detail, Schedule Context, Reminders, RSVP, Attendance & Service Report
class ActivityDetailScreen extends ConsumerStatefulWidget {
  final String activityId;
  const ActivityDetailScreen({super.key, required this.activityId});

  @override
  ConsumerState<ActivityDetailScreen> createState() => _ActivityDetailScreenState();
}

class _ActivityDetailScreenState extends ConsumerState<ActivityDetailScreen> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _detail;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final res = await ref.read(apiClientProvider).getJson(
        '/activities/${widget.activityId}',
        tenantId: ref.read(authSessionProvider).activeTenantId,
      );
      if (mounted) setState(() { _detail = res; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<void> _rsvp(String response) async {
    await ref.read(apiClientProvider).postJson(
      '/activities/rsvp',
      tenantId: ref.read(authSessionProvider).activeTenantId,
      body: {'activityId': widget.activityId, 'response': response},
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('RSVP updated: $response')));
    }
  }

  Future<void> _finalize() async {
    await ref.read(apiClientProvider).postJson(
      '/activities/finalize',
      tenantId: ref.read(authSessionProvider).activeTenantId,
      body: {'activityId': widget.activityId},
    );
    await _load();
  }

  Future<void> _reconcileOnline() async {
    try {
      final res = await ref.read(apiClientProvider).postJson(
        '/activities/${widget.activityId}/reconcile-online',
        tenantId: ref.read(authSessionProvider).activeTenantId,
        body: const {},
      );
      if (mounted) {
        final count = res['reconciledCount'] ?? 0;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Reconciled $count online participants into named attendance.')),
        );
      }
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Reconcile failed: $e')));
      }
    }
  }

  Future<void> _recordActualTimesDialog(Map<String, dynamic> act) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final startCtrl = TextEditingController(
      text: (act['actualStartsAt'] as String?) ?? (act['startsAt'] as String?) ?? nowIso,
    );
    final closeCtrl = TextEditingController(
      text: (act['actualClosingAt'] as String?) ?? nowIso,
    );

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Record Actual Start / Closing Times'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Actual service timestamps are stored separately from your published schedule. Scheduled reminders only shift to actual closing if your church policy enables it.',
                style: TextStyle(fontSize: 12, color: DesignTokens.inkSecondary),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: startCtrl,
                decoration: const InputDecoration(labelText: 'Actual Start (ISO UTC)'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: closeCtrl,
                decoration: const InputDecoration(labelText: 'Actual Closing (ISO UTC)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Save Actual Times')),
        ],
      ),
    );
    if (ok != true) {
      startCtrl.dispose();
      closeCtrl.dispose();
      return;
    }

    final startVal = startCtrl.text.trim();
    final closeVal = closeCtrl.text.trim();
    startCtrl.dispose();
    closeCtrl.dispose();

    await ref.read(syncOutboxProvider.notifier).submitOrQueue(
      actionType: 'update_service_schedule',
      endpointPath: '/activities/${widget.activityId}/schedule',
      payload: {
        'action': 'record_actual_times',
        'actualStartsAtIso': startVal.isEmpty ? null : startVal,
        'actualClosingAtIso': closeVal.isEmpty ? null : closeVal,
      },
    );
    await _load();
  }

  Future<void> _markNotHeldOrCancelDialog(
    Map<String, dynamic> act, {
    required String action,
  }) async {
    final isNotHeld = action == 'mark_not_held';
    final reasonCtrl = TextEditingController(
      text: isNotHeld ? 'Activity did not hold on schedule' : 'Activity cancelled by church leadership',
    );
    final isRecurring =
        act['templateId'] != null || (act['recurrencePattern']?.toString() ?? 'none') != 'none';
    String scope = 'single';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(isNotHeld ? 'Mark Activity as Not Held' : 'Cancel Activity'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isNotHeld
                    ? 'Recording this activity as Not Held excludes it from member absence/attendance denominators instead of marking everyone absent.'
                    : 'Cancelling halts pending reminders for this activity while excluding it from attendance denominators.',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonCtrl,
                decoration: InputDecoration(
                  labelText: isNotHeld ? 'Reason Not Held *' : 'Cancellation Reason *',
                ),
              ),
              if (isRecurring) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: ValueKey('cscope-$scope'),
                  initialValue: scope,
                  decoration: const InputDecoration(labelText: 'Recurrence Scope'),
                  items: const [
                    DropdownMenuItem(value: 'single', child: Text('This occurrence only')),
                    DropdownMenuItem(value: 'this_and_future', child: Text('This & future occurrences')),
                  ],
                  onChanged: (v) => setDlg(() => scope = v ?? 'single'),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Keep Activity')),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: ElevatedButton.styleFrom(backgroundColor: DesignTokens.danger),
              child: Text(isNotHeld ? 'Confirm Not Held' : 'Confirm Cancel'),
            ),
          ],
        ),
      ),
    );
    final reason = reasonCtrl.text.trim();
    reasonCtrl.dispose();
    if (confirmed != true || reason.length < 2) return;

    await ref.read(syncOutboxProvider.notifier).submitOrQueue(
      actionType: 'update_service_schedule',
      endpointPath: '/activities/${widget.activityId}/schedule',
      payload: {
        'action': action,
        'editScope': scope,
        'cancellationReason': reason,
      },
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final act = _detail?['activity'] as Map<String, dynamic>?;
    final reportSummary = _detail?['reportSummary'] as Map<String, dynamic>?;
    final participatingGroups =
        (_detail?['participatingGroups'] as List<dynamic>? ?? const []).whereType<Map<String, dynamic>>().toList();
    final expectedRoster =
        (_detail?['expectedRoster'] as List<dynamic>? ?? const []).whereType<Map<String, dynamic>>().toList();
    final roster = (_detail?['roster'] as List<dynamic>? ?? const []).whereType<Map<String, dynamic>>().toList();
    final outreachLogs =
        (_detail?['outreachLogs'] as List<dynamic>? ?? const []).whereType<Map<String, dynamic>>().toList();
    final onlineSummary = _detail?['onlineAttendanceSummary'] as Map<String, dynamic>?;
    final reminders = ((_detail?['reminders'] as List<dynamic>?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(ServiceReminderItem.fromJson)
        .toList();
    final activityType = act?['activityType']?.toString() ?? 'custom_meeting';
    final purpose = act?['purpose']?.toString();
    final venueOrRoom = act?['venueOrRoom']?.toString();
    final mode = act?['mode']?.toString() ?? 'in_person';
    final tz = act?['timezone']?.toString() ?? 'Africa/Accra';
    final rawStatus = act?['status']?.toString() ?? 'scheduled';
    final isNotHeld = rawStatus == 'not_held';
    final isCancelled = act?['cancelledAt'] != null || rawStatus == 'cancelled';
    final isInactive = isNotHeld || isCancelled;
    final scheduleStatus = isNotHeld
        ? 'not_held'
        : isCancelled
            ? 'cancelled'
            : (act?['scheduleStatus']?.toString() ?? 'published');
    final localStart = act?['localStartTime']?.toString();
    final localClosing = act?['localClosingTime']?.toString();
    final serviceDate = act?['serviceDateLocal']?.toString();
    final closingDate = act?['closingDateLocal']?.toString();
    final deadlineUtc = act?['reportDeadlineAt']?.toString();

    final presentCount = roster.where((r) => r['status'] == 'present').length;
    final absentCount = roster.where((r) => r['status'] == 'absent').length;
    final excusedCount = roster.where((r) => r['status'] == 'excused').length;

    return Scaffold(
      appBar: AppBar(title: Text(act?['title']?.toString() ?? 'Activity Detail')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Padding(padding: const EdgeInsets.all(16), child: ErrorRetryView(message: _error!, onRetry: _load))
              : ListView(
                  padding: const EdgeInsets.all(DesignTokens.space16),
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(DesignTokens.space16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(act?['title']?.toString() ?? '', style: Theme.of(context).textTheme.headlineSmall),
                                ReportStatusChip(status: scheduleStatus),
                                if (reportSummary != null && !isInactive)
                                  ReportStatusChip(
                                    status: reportSummary['overallStatus']?.toString() ?? 'draft',
                                    overdue: reportSummary['overdue'] == true,
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Type: ${activityTypeLabel(activityType)} · Mode: ${mode.replaceAll('_', ' ')} · Timezone: $tz',
                            ),
                            if (purpose != null && purpose.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text('Purpose: $purpose', style: const TextStyle(color: DesignTokens.inkSecondary)),
                            ],
                            if (venueOrRoom != null && venueOrRoom.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text('Venue / Room: $venueOrRoom', style: const TextStyle(color: DesignTokens.inkSecondary)),
                            ],
                            if (serviceDate != null || localStart != null || localClosing != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Schedule: ${serviceDate ?? 'TBD'} ${(closingDate != null && closingDate != serviceDate) ? 'to $closingDate ' : ''}'
                                '· ${localStart ?? 'Start not set'}-${localClosing ?? 'Closing not set'} ($tz)',
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ],
                            if (deadlineUtc != null && !isInactive) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Report Deadline: ${ServiceScheduleHelper.formatInstantInZone(deadlineUtc, tz)} ($tz)',
                                style: const TextStyle(fontSize: 13, color: DesignTokens.inkSecondary),
                              ),
                            ],
                            if (participatingGroups.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: participatingGroups
                                    .map(
                                      (g) => Chip(
                                        visualDensity: VisualDensity.compact,
                                        label: Text(g['name']?.toString() ?? 'Group'),
                                      ),
                                    )
                                    .toList(),
                              ),
                            ],
                            if (act?['actualStartsAt'] != null || act?['actualClosingAt'] != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Recorded Actuals: ${ServiceScheduleHelper.formatInstantInZone(act?['actualStartsAt']?.toString(), tz)} - '
                                '${ServiceScheduleHelper.formatInstantInZone(act?['actualClosingAt']?.toString(), tz)}',
                                style: const TextStyle(fontSize: 12, color: DesignTokens.primaryPressed),
                              ),
                            ],
                            if (isInactive) ...[
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: DesignTokens.dangerSoft,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${isNotHeld ? 'Marked Not Held' : 'Cancelled'}: ${act?['cancellationReason'] ?? 'Recorded by leadership'} '
                                  '(Excluded from absence and attendance denominators)',
                                  style: const TextStyle(color: DesignTokens.danger, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ] else ...[
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  Chip(label: Text('Expected: ${expectedRoster.length}')),
                                  Chip(label: Text('Present: $presentCount')),
                                  Chip(label: Text('Absent: $absentCount')),
                                  Chip(label: Text('Excused: $excusedCount')),
                                ],
                              ),
                            ],
                            const SizedBox(height: DesignTokens.space16),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                ElevatedButton.icon(
                                  onPressed: () => context
                                      .push('/activities/${widget.activityId}/attendance')
                                      .then((_) => _load()),
                                  icon: const Icon(LucideIcons.checkCircle, size: 16),
                                  label: const Text('Take Attendance'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => context
                                      .push('/activities/${widget.activityId}/sunday-report')
                                      .then((_) => _load()),
                                  icon: const Icon(LucideIcons.fileBarChart, size: 16),
                                  label: const Text('Activity Report'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => context
                                      .push('/activities/${widget.activityId}/edit')
                                      .then((_) => _load()),
                                  icon: const Icon(LucideIcons.pencil, size: 16),
                                  label: const Text('Edit Schedule'),
                                ),
                                OutlinedButton(
                                  onPressed: act == null ? null : () => _recordActualTimesDialog(act),
                                  child: const Text('Record Actual Times'),
                                ),
                                if (mode != 'in_person') ...[
                                  OutlinedButton.icon(
                                    onPressed: () => context.push('/meetings/${widget.activityId}/lobby'),
                                    icon: const Icon(LucideIcons.video, size: 16),
                                    label: const Text('Join Online Meeting'),
                                  ),
                                  OutlinedButton(
                                    onPressed: _reconcileOnline,
                                    child: Text(
                                      'Reconcile Online (${onlineSummary?['distinctMatchedPeople'] ?? 0})',
                                    ),
                                  ),
                                ],
                                OutlinedButton(
                                  onPressed: () => context.push('/meetings/${widget.activityId}/summary'),
                                  child: const Text('Meeting Summary'),
                                ),
                                if (!isInactive) ...[
                                  TextButton(
                                    onPressed: _finalize,
                                    child: const Text('Finalize Register'),
                                  ),
                                  if (act != null)
                                    TextButton(
                                      onPressed: () => _markNotHeldOrCancelDialog(act, action: 'mark_not_held'),
                                      style: TextButton.styleFrom(foregroundColor: DesignTokens.warning),
                                      child: const Text('Mark Not Held'),
                                    ),
                                  if (act != null)
                                    TextButton(
                                      onPressed: () => _markNotHeldOrCancelDialog(act, action: 'cancel'),
                                      style: TextButton.styleFrom(foregroundColor: DesignTokens.danger),
                                      child: const Text('Cancel Activity'),
                                    ),
                                ],
                              ],
                            ),
                            const SizedBox(height: DesignTokens.space12),
                            Wrap(
                              spacing: 8,
                              children: ['going', 'maybe', 'declined']
                                  .map((r) => ActionChip(label: Text('RSVP: $r'), onPressed: () => _rsvp(r)))
                                  .toList(),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (outreachLogs.isNotEmpty) ...[
                      const SizedBox(height: DesignTokens.space12),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(DesignTokens.space16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Evangelism / Community Contacts Reached (${outreachLogs.length})',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Logged separately from participating outreach workers and guests.',
                                style: TextStyle(fontSize: 12, color: DesignTokens.inkSecondary),
                              ),
                              const SizedBox(height: 8),
                              ...outreachLogs.map(
                                (ol) => ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(ol['workerName']?.toString() ?? 'Outreach Worker'),
                                  subtitle: Text(
                                    'Contacts made: ${ol['contactsMadeCount'] ?? 0} · Invitations: ${ol['invitationsGivenCount'] ?? 0}'
                                    '${ol['notes'] != null ? ' · ${ol['notes']}' : ''}',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    if (reminders.isNotEmpty) ...[
                      const SizedBox(height: DesignTokens.space12),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(DesignTokens.space16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Section Report Reminders (${reminders.length})',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 8),
                              ...reminders.map(
                                (r) => Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Padding(
                                        padding: EdgeInsets.only(top: 2, right: 10),
                                        child: Icon(LucideIcons.bell, size: 16, color: DesignTokens.primary),
                                      ),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Wrap(
                                              spacing: 8,
                                              runSpacing: 4,
                                              crossAxisAlignment: WrapCrossAlignment.center,
                                              children: [
                                                Text(
                                                  '${r.section.toUpperCase()} · ${r.stageKey} (${r.kind})',
                                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                                ),
                                                ReportStatusChip(
                                                  status: r.status.startsWith('cancelled')
                                                      ? 'complete'
                                                      : r.status == 'sent'
                                                          ? 'submitted'
                                                          : 'draft',
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${ServiceScheduleHelper.formatInstantInZone(r.scheduledForUtc, tz)} ($tz)',
                                              style: const TextStyle(fontSize: 12, color: DesignTokens.inkSecondary),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
    );
  }
}

class _RegisterAttendee {
  final String personId;
  String fullName;
  String? phoneE164;
  String membershipStage;
  String? expectedRole;
  String attendeeType;
  String status;
  String? absenceReason;
  String? invitedByPersonId;
  String? invitedByName;
  String checkInSource;
  bool dirty = false;

  _RegisterAttendee({
    required this.personId,
    required this.fullName,
    this.phoneE164,
    this.membershipStage = 'member',
    this.expectedRole,
    this.attendeeType = 'member',
    this.status = 'unknown',
    this.absenceReason,
    this.invitedByPersonId,
    this.invitedByName,
    this.checkInSource = 'manual',
  });
}

/// E04: Searchable Multi-Select & Offline-Capable Attendance Register
class AttendanceRegisterScreen extends ConsumerStatefulWidget {
  final String activityId;
  const AttendanceRegisterScreen({super.key, required this.activityId});

  @override
  ConsumerState<AttendanceRegisterScreen> createState() => _AttendanceRegisterScreenState();
}

class _AttendanceRegisterScreenState extends ConsumerState<AttendanceRegisterScreen> {
  final Map<String, _RegisterAttendee> _entriesByPersonId = {};
  final _anonCtrl = TextEditingController(text: '0');
  final _rosterSearchCtrl = TextEditingController();

  Map<String, dynamic>? _activity;
  List<GroupItem> _participatingGroups = const [];
  List<GroupItem> _allGroups = const [];
  List<PersonItem> _allPeople = const [];
  List<Map<String, dynamic>> _outreachLogs = const [];

  String _statusFilter = 'all';
  String? _membershipRequestNotice;
  String? _error;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  @override
  void dispose() {
    _anonCtrl.dispose();
    _rosterSearchCtrl.dispose();
    super.dispose();
  }

  String _normalizePhoneDigits(String? raw) => (raw ?? '').replaceAll(RegExp(r'\D'), '');

  void _hydrateFromPayload(
    Map<String, dynamic> detail,
    List<PersonItem> allPeople,
    List<GroupItem> allGroups,
  ) {
    final act = (detail['activity'] as Map<String, dynamic>?) ?? const {};
    final partGroups = (detail['participatingGroups'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(GroupItem.fromJson)
        .toList();
    final expectedRaw = (detail['expectedRoster'] as List<dynamic>? ?? const []).whereType<Map<String, dynamic>>();
    final recordedRaw = (detail['roster'] as List<dynamic>? ?? const []).whereType<Map<String, dynamic>>();
    final outreach = (detail['outreachLogs'] as List<dynamic>? ?? const []).whereType<Map<String, dynamic>>().toList();

    final peopleLookup = {for (final p in allPeople) p.id: p};
    final map = <String, _RegisterAttendee>{};

    // Seed deduplicated expected roster first (unmarked defaults to 'unknown', never 'absent')
    for (final exp in expectedRaw) {
      final pid = exp['personId']?.toString() ?? '';
      if (pid.isEmpty) continue;
      final personJson = exp['person'] as Map<String, dynamic>?;
      final fromDir = peopleLookup[pid];
      map.putIfAbsent(
        pid,
        () => _RegisterAttendee(
          personId: pid,
          fullName: personJson?['fullName']?.toString() ?? fromDir?.fullName ?? 'Member',
          phoneE164: personJson?['phoneE164']?.toString() ?? fromDir?.phoneE164,
          membershipStage: personJson?['membershipStage']?.toString() ?? fromDir?.membershipStage ?? 'member',
          expectedRole: exp['expectedRole']?.toString(),
          attendeeType: 'member',
          status: 'unknown',
        ),
      );
    }

    // Merge recorded attendance entries cleanly without creating duplicates
    for (final rec in recordedRaw) {
      final pid = rec['personId']?.toString() ?? '';
      if (pid.isEmpty) continue;
      final personJson = rec['person'] as Map<String, dynamic>?;
      final fromDir = peopleLookup[pid];
      final inviterId = rec['invitedByPersonId']?.toString();
      final inviterName = inviterId != null ? peopleLookup[inviterId]?.fullName : null;

      final existing = map[pid];
      if (existing != null) {
        existing.status = rec['status']?.toString() ?? 'unknown';
        existing.attendeeType = rec['attendeeType']?.toString() ?? existing.attendeeType;
        existing.absenceReason = rec['absenceReason']?.toString();
        existing.invitedByPersonId = inviterId ?? existing.invitedByPersonId;
        existing.invitedByName = inviterName ?? existing.invitedByName;
        existing.checkInSource = rec['checkInSource']?.toString() ?? existing.checkInSource;
      } else {
        map[pid] = _RegisterAttendee(
          personId: pid,
          fullName: personJson?['fullName']?.toString() ?? fromDir?.fullName ?? 'Attendee',
          phoneE164: personJson?['phoneE164']?.toString() ?? fromDir?.phoneE164,
          membershipStage: personJson?['membershipStage']?.toString() ?? fromDir?.membershipStage ?? 'member',
          attendeeType: rec['attendeeType']?.toString() ?? 'member',
          status: rec['status']?.toString() ?? 'unknown',
          absenceReason: rec['absenceReason']?.toString(),
          invitedByPersonId: inviterId,
          invitedByName: inviterName,
          checkInSource: rec['checkInSource']?.toString() ?? 'manual',
        );
      }
    }

    // Fallback: if activity has no linked groups yet and roster is empty, expose church/branch people
    // as 'unknown' so operators can still use the searchable multi-select dropdown immediately.
    if (map.isEmpty && allPeople.isNotEmpty) {
      for (final p in allPeople) {
        map[p.id] = _RegisterAttendee(
          personId: p.id,
          fullName: p.fullName,
          phoneE164: p.phoneE164,
          membershipStage: p.membershipStage,
          attendeeType: p.membershipStage == 'guest' ? 'guest' : 'member',
          status: 'unknown',
        );
      }
    }

    _entriesByPersonId
      ..clear()
      ..addAll(map);
    _activity = act;
    _participatingGroups = partGroups;
    _allGroups = allGroups;
    _allPeople = allPeople;
    _outreachLogs = outreach;
    _anonCtrl.text = ((act['anonymousHeadcount'] as num?)?.toInt() ?? 0).toString();
  }

  Future<void> _load() async {
    final session = ref.read(authSessionProvider);
    setState(() {
      _loading = true;
      _error = null;
    });

    final tid = session.activeTenantId;
    final uid = session.uid ?? 'anon';
    final cacheKey = 'attendance-detail:$tid:${widget.activityId}';
    try {
      final results = await Future.wait([
        ref.read(apiClientProvider).getJson('/activities/${widget.activityId}', tenantId: tid),
        ref.read(apiClientProvider).getJson('/people', tenantId: tid),
        ref.read(apiClientProvider).getJson('/groups', tenantId: tid),
      ]);
      final detail = results[0];
      final pplRaw = (results[1]['people'] as List<dynamic>?) ?? const [];
      final grpsRaw = (results[2]['groups'] as List<dynamic>?) ?? const [];
      if (tid != null) {
        await ref.read(localDatabaseProvider).putSnapshot(
          cacheKey: cacheKey,
          tenantId: tid,
          userUid: uid,
          payload: {
            'detail': detail,
            'people': pplRaw,
            'groups': grpsRaw,
          },
        );
      }
      final ppl = pplRaw.map((e) => PersonItem.fromJson(e as Map<String, dynamic>)).toList();
      final grps = grpsRaw.map((e) => GroupItem.fromJson(e as Map<String, dynamic>)).toList();
      if (mounted) {
        setState(() {
          _hydrateFromPayload(detail, ppl, grps);
          _loading = false;
        });
      }
    } on ApiException catch (e) {
      if (e.isNetworkError && tid != null) {
        final cached = await ref.read(localDatabaseProvider).getSnapshot(
          cacheKey: cacheKey,
          tenantId: tid,
          userUid: uid,
        );
        if (cached != null && mounted) {
          final detail = (cached['detail'] as Map<String, dynamic>?) ?? const {};
          final ppl = ((cached['people'] as List<dynamic>?) ?? const [])
              .map((x) => PersonItem.fromJson(x as Map<String, dynamic>))
              .toList();
          final grps = ((cached['groups'] as List<dynamic>?) ?? const [])
              .map((x) => GroupItem.fromJson(x as Map<String, dynamic>))
              .toList();
          setState(() {
            _hydrateFromPayload(detail, ppl, grps);
            _loading = false;
          });
          return;
        }
      }
      if (mounted) setState(() { _error = e.message; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  bool get _isInactiveActivity {
    final st = _activity?['status']?.toString() ?? 'scheduled';
    return _activity?['cancelledAt'] != null || st == 'cancelled' || st == 'not_held';
  }

  Future<void> _openMultiSelectPresentDialog() async {
    if (_isInactiveActivity) return;
    // Pool includes expected/recorded entries PLUS church members not yet on the list
    final candidateMap = <String, _RegisterAttendee>{};
    for (final entry in _entriesByPersonId.entries) {
      candidateMap[entry.key] = entry.value;
    }
    for (final p in _allPeople) {
      candidateMap.putIfAbsent(
        p.id,
        () => _RegisterAttendee(
          personId: p.id,
          fullName: p.fullName,
          phoneE164: p.phoneE164,
          membershipStage: p.membershipStage,
          attendeeType: p.membershipStage == 'guest' ? 'guest' : 'member',
          status: 'unknown',
        ),
      );
    }
    final candidates = candidateMap.values.toList()
      ..sort((a, b) => a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase()));

    final selectedIds = <String>{
      for (final c in candidates)
        if (_entriesByPersonId[c.personId]?.status == 'present') c.personId,
    };
    String searchQuery = '';

    final applied = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final q = searchQuery.trim().toLowerCase();
          final filtered = q.isEmpty
              ? candidates
              : candidates.where((c) {
                  return c.fullName.toLowerCase().contains(q) ||
                      (c.phoneE164 ?? '').toLowerCase().contains(q);
                }).toList();

          return AlertDialog(
            title: const Text('Select Present Attendees'),
            content: SizedBox(
              width: 440,
              height: 400,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    key: const Key('multiselect-search-field'),
                    decoration: const InputDecoration(
                      labelText: 'Search name or phone',
                      prefixIcon: Icon(LucideIcons.search, size: 18),
                    ),
                    onChanged: (v) => setDlg(() => searchQuery = v),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      TextButton(
                        onPressed: () {
                          setDlg(() {
                            for (final f in filtered) {
                              selectedIds.add(f.personId);
                            }
                          });
                        },
                        child: Text('Select filtered (${filtered.length})'),
                      ),
                      TextButton(
                        onPressed: () => setDlg(selectedIds.clear),
                        child: const Text('Clear all'),
                      ),
                    ],
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(child: Text('No matching people found.'))
                        : ListView.builder(
                            itemCount: filtered.length,
                            itemBuilder: (_, idx) {
                              final item = filtered[idx];
                              final checked = selectedIds.contains(item.personId);
                              final curStatus = _entriesByPersonId[item.personId]?.status ?? 'unknown';
                              return CheckboxListTile(
                                dense: true,
                                value: checked,
                                onChanged: (v) {
                                  setDlg(() {
                                    if (v == true) {
                                      selectedIds.add(item.personId);
                                    } else {
                                      selectedIds.remove(item.personId);
                                    }
                                  });
                                },
                                title: Text(item.fullName, style: const TextStyle(fontWeight: FontWeight.w600)),
                                subtitle: Text(
                                  '${item.phoneE164 ?? 'No phone'} · Current: $curStatus'
                                  '${item.expectedRole != null ? ' · ${item.expectedRole}' : ''}',
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
              ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: Text('Mark ${selectedIds.length} Present'),
              ),
            ],
          );
        },
      ),
    );

    if (applied != true || !mounted) return;
    setState(() {
      for (final c in candidates) {
        final existing = _entriesByPersonId[c.personId];
        if (selectedIds.contains(c.personId)) {
          if (existing != null) {
            existing.status = 'present';
            existing.absenceReason = null;
            existing.dirty = true;
          } else {
            c.status = 'present';
            c.dirty = true;
            _entriesByPersonId[c.personId] = c;
          }
        } else if (existing != null && existing.status == 'present') {
          // If deselected via multi-select, revert safely to 'unknown' (not automatically absent)
          existing.status = 'unknown';
          existing.dirty = true;
        }
      }
    });
  }

  Future<void> _editAbsenceReason(_RegisterAttendee item) async {
    final ctrl = TextEditingController(text: item.absenceReason ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Absence / Excuse Reason (${item.fullName})'),
        content: TextField(
          controller: ctrl,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Reason (optional)',
            hintText: 'e.g. Travelling for work, Unwell, University exams',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Save Reason')),
        ],
      ),
    );
    final reason = ctrl.text.trim();
    ctrl.dispose();
    if (ok == true && mounted) {
      setState(() {
        item.absenceReason = reason.isEmpty ? null : reason;
        item.dirty = true;
      });
    }
  }

  Future<void> _openAddAttendeeSheet() async {
    if (_isInactiveActivity) return;
    final activityType = _activity?['activityType']?.toString() ?? 'custom_meeting';
    final isOutreach = activityType == 'outreach';
    final availableGroups = _participatingGroups.isNotEmpty ? _participatingGroups : _allGroups;

    String mode = 'existing_member';
    String searchQuery = '';
    PersonItem? pickedExisting;
    PersonItem? pickedInviter;
    bool consentContact = true;
    String guestAttendeeType = isOutreach ? 'worker' : 'guest';
    bool addToGroup = false;
    String? targetGroupId = availableGroups.isNotEmpty ? availableGroups.first.id : null;
    bool confirmNotDuplicate = false;
    bool submitting = false;
    String? sheetError;
    List<Map<String, dynamic>> serverDuplicates = const [];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _TextControllerGroupScope(
        count: 3,
        builder: (ctx, ctrls) {
          final nameCtrl = ctrls[0];
          final phoneCtrl = ctrls[1];
          final emailCtrl = ctrls[2];
          return StatefulBuilder(
            builder: (ctx, setSheet) {
          final qName = nameCtrl.text.trim().toLowerCase();
          final qPhoneDigits = _normalizePhoneDigits(phoneCtrl.text);
          final localMatches = mode == 'new_person' && (qName.length >= 2 || qPhoneDigits.length >= 6)
              ? _allPeople.where((p) {
                  final pDigits = _normalizePhoneDigits(p.phoneE164);
                  final phoneHit = qPhoneDigits.length >= 6 && pDigits.contains(qPhoneDigits);
                  final nameHit = qName.length >= 2 && p.fullName.toLowerCase().contains(qName);
                  return phoneHit || nameHit;
                }).take(4).toList()
              : const <PersonItem>[];

          final existingFiltered = searchQuery.trim().isEmpty
              ? _allPeople.take(25).toList()
              : _allPeople
                  .where((p) =>
                      p.fullName.toLowerCase().contains(searchQuery.trim().toLowerCase()) ||
                      (p.phoneE164 ?? '').toLowerCase().contains(searchQuery.trim().toLowerCase()))
                  .take(25)
                  .toList();

          Future<void> submitAdd() async {
            setSheet(() {
              sheetError = null;
              submitting = true;
            });

            if (mode == 'existing_member' && pickedExisting == null) {
              setSheet(() {
                sheetError = 'Select an existing church member first.';
                submitting = false;
              });
              return;
            }
            if ((mode == 'new_person' || mode == 'guest') && nameCtrl.text.trim().length < 2) {
              setSheet(() {
                sheetError = 'Enter a full name (at least 2 characters).';
                submitting = false;
              });
              return;
            }
            if (addToGroup && (targetGroupId == null || targetGroupId!.isEmpty)) {
              setSheet(() {
                sheetError = 'Choose a target group for enrolment.';
                submitting = false;
              });
              return;
            }

            final payload = <String, dynamic>{
              'mode': mode,
              if (mode == 'existing_member') 'personId': pickedExisting!.id,
              if (mode != 'existing_member') 'fullName': nameCtrl.text.trim(),
              if (mode != 'existing_member' && phoneCtrl.text.trim().isNotEmpty) 'phone': phoneCtrl.text.trim(),
              if (mode != 'existing_member' && emailCtrl.text.trim().isNotEmpty) 'email': emailCtrl.text.trim(),
              'consentContact': consentContact,
              'attendeeType': mode == 'guest' ? guestAttendeeType : 'member',
              if (pickedInviter != null) 'invitedByPersonId': pickedInviter!.id,
              'confirmNotDuplicate': confirmNotDuplicate,
              'addToGroup': addToGroup,
              if (addToGroup) 'targetGroupId': targetGroupId,
              'markStatus': 'present',
            };

            try {
              final tid = ref.read(authSessionProvider).activeTenantId;
              final res = await ref.read(apiClientProvider).postJson(
                '/activities/${widget.activityId}/attendees',
                tenantId: tid,
                body: payload,
              );

              if (res['status'] == 'duplicate_review_required') {
                final cands = (res['candidates'] as List<dynamic>? ?? const [])
                    .whereType<Map<String, dynamic>>()
                    .toList();
                setSheet(() {
                  serverDuplicates = cands;
                  submitting = false;
                  sheetError =
                      'Possible existing member match found. Select an existing identity below or confirm not a duplicate.';
                });
                return;
              }

              final person = (res['person'] as Map<String, dynamic>?) ?? const {};
              final pid = person['id']?.toString() ?? pickedExisting?.id ?? '';
              final fullName = person['fullName']?.toString() ?? pickedExisting?.fullName ?? nameCtrl.text.trim();
              final gAction = res['groupMembershipAction']?.toString() ?? 'none';
              final gName = res['groupName']?.toString() ?? 'selected group';

              if (mounted) {
                setState(() {
                  if (pid.isNotEmpty) {
                    _entriesByPersonId[pid] = _RegisterAttendee(
                      personId: pid,
                      fullName: fullName,
                      phoneE164: person['phoneE164']?.toString(),
                      membershipStage: person['membershipStage']?.toString() ??
                          pickedExisting?.membershipStage ??
                          (mode == 'guest' ? 'guest' : 'first_timer'),
                      attendeeType: mode == 'guest' ? guestAttendeeType : 'member',
                      status: 'present',
                      invitedByPersonId: pickedInviter?.id,
                      invitedByName: pickedInviter?.fullName,
                      checkInSource: 'manual',
                    );
                  }
                  if (gAction == 'approval_requested') {
                    _membershipRequestNotice =
                        'Attendance saved immediately for $fullName! You lack group-management permission for $gName, so an approval request was sent to the leader/pastor.';
                  } else if (gAction == 'added_directly') {
                    _membershipRequestNotice = '$fullName marked present and added directly to $gName.';
                  }
                });
              }
              if (ctx.mounted) Navigator.of(ctx).pop();
            } on ApiException catch (e) {
              if (e.isNetworkError) {
                await ref.read(syncOutboxProvider.notifier).submitOrQueue(
                  actionType: 'add_activity_attendee',
                  endpointPath: '/activities/${widget.activityId}/attendees',
                  payload: payload,
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Attendee action queued offline for sync.')),
                  );
                }
                return;
              }
              setSheet(() {
                sheetError = e.message;
                submitting = false;
              });
            } catch (e) {
              setSheet(() {
                sheetError = e.toString();
                submitting = false;
              });
            }
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              16,
              16,
              16 + MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Add Attendee', style: Theme.of(ctx).textTheme.titleLarge),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ChoiceChip(
                        label: const Text('Existing Member'),
                        selected: mode == 'existing_member',
                        onSelected: (_) => setSheet(() {
                          mode = 'existing_member';
                          sheetError = null;
                          serverDuplicates = const [];
                        }),
                      ),
                      ChoiceChip(
                        label: const Text('New Person'),
                        selected: mode == 'new_person',
                        onSelected: (_) => setSheet(() {
                          mode = 'new_person';
                          sheetError = null;
                          serverDuplicates = const [];
                        }),
                      ),
                      ChoiceChip(
                        label: const Text('Activity Guest'),
                        selected: mode == 'guest',
                        onSelected: (_) => setSheet(() {
                          mode = 'guest';
                          sheetError = null;
                          serverDuplicates = const [];
                        }),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (mode == 'existing_member') ...[
                    const Text(
                      'Select a church member not yet on this list. Joining or attending another group never resets their first-timer deadline.',
                      style: TextStyle(fontSize: 12, color: DesignTokens.inkSecondary),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      decoration: const InputDecoration(
                        labelText: 'Search church directory',
                        prefixIcon: Icon(LucideIcons.search, size: 16),
                      ),
                      onChanged: (v) => setSheet(() => searchQuery = v),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 180,
                      child: ListView.builder(
                        itemCount: existingFiltered.length,
                        itemBuilder: (_, idx) {
                          final p = existingFiltered[idx];
                          final selected = pickedExisting?.id == p.id;
                          return ListTile(
                            dense: true,
                            selected: selected,
                            leading: Icon(
                              selected ? LucideIcons.checkCircle : LucideIcons.user,
                              color: selected ? DesignTokens.primary : DesignTokens.inkSecondary,
                            ),
                            title: Text(p.fullName),
                            subtitle: Text('${p.phoneE164 ?? 'No phone'} · ${p.membershipStage}'),
                            onTap: () => setSheet(() => pickedExisting = p),
                          );
                        },
                      ),
                    ),
                  ] else ...[
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(labelText: 'Full Name *'),
                      onChanged: (_) => setSheet(() {}),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(labelText: 'Phone Number (optional)'),
                      onChanged: (_) => setSheet(() {}),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email (optional — not required)',
                      ),
                    ),
                    if (mode == 'guest' && isOutreach) ...[
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        key: ValueKey('gtype-$guestAttendeeType'),
                        initialValue: guestAttendeeType,
                        decoration: const InputDecoration(labelText: 'Participant Role'),
                        items: const [
                          DropdownMenuItem(value: 'worker', child: Text('Participating Worker / Helper')),
                          DropdownMenuItem(value: 'guest', child: Text('Visiting Guest')),
                        ],
                        onChanged: (v) => setSheet(() => guestAttendeeType = v ?? 'guest'),
                      ),
                    ],
                    if (_allPeople.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String?>(
                        key: ValueKey('inv-${pickedInviter?.id}'),
                        initialValue: pickedInviter?.id,
                        decoration: const InputDecoration(labelText: 'Invited / Brought By (optional)'),
                        isExpanded: true,
                        items: [
                          const DropdownMenuItem<String?>(value: null, child: Text('Walk-in / Self')),
                          ..._allPeople.map(
                            (p) => DropdownMenuItem<String?>(
                              value: p.id,
                              child: Text(p.fullName),
                            ),
                          ),
                        ],
                        onChanged: (v) {
                          setSheet(() {
                            pickedInviter = v == null
                                ? null
                                : _allPeople.firstWhere((p) => p.id == v, orElse: () => _allPeople.first);
                          });
                        },
                      ),
                    ],
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: consentContact,
                      onChanged: (v) => setSheet(() => consentContact = v == true),
                      title: const Text('Recorded pastoral / activity contact consent'),
                    ),
                    if (localMatches.isNotEmpty || serverDuplicates.isNotEmpty) ...[
                      Material(
                        color: DesignTokens.warningSoft,
                        borderRadius: BorderRadius.circular(8),
                        clipBehavior: Clip.antiAlias,
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                            const Text(
                              'Possible duplicate church identity found:',
                              style: TextStyle(fontWeight: FontWeight.w700, color: DesignTokens.warning),
                            ),
                            const SizedBox(height: 4),
                            ...localMatches.map(
                              (m) => ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                title: Text('${m.fullName} (${m.phoneE164 ?? 'no phone'})'),
                                subtitle: Text('Stage: ${m.membershipStage}'),
                                trailing: TextButton(
                                  onPressed: () => setSheet(() {
                                    mode = 'existing_member';
                                    pickedExisting = m;
                                    serverDuplicates = const [];
                                    sheetError = null;
                                  }),
                                  child: const Text('Use Existing'),
                                ),
                              ),
                            ),
                            ...serverDuplicates.map(
                              (m) => ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                title: Text('${m['fullName']} (${m['phoneE164'] ?? 'no phone'})'),
                                trailing: TextButton(
                                  onPressed: () {
                                    final id = m['id']?.toString();
                                    final match = _allPeople.where((p) => p.id == id);
                                    setSheet(() {
                                      mode = 'existing_member';
                                      if (match.isNotEmpty) {
                                        pickedExisting = match.first;
                                      } else if (id != null) {
                                        pickedExisting = PersonItem.fromJson(m);
                                      }
                                      serverDuplicates = const [];
                                      sheetError = null;
                                    });
                                  },
                                  child: const Text('Use Existing'),
                                ),
                              ),
                            ),
                              CheckboxListTile(
                                contentPadding: EdgeInsets.zero,
                                value: confirmNotDuplicate,
                                onChanged: (v) => setSheet(() => confirmNotDuplicate = v == true),
                                title: const Text('Confirm this is a genuinely different person'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                  if (availableGroups.isNotEmpty) ...[
                    const Divider(),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Add to group and mark present'),
                      subtitle: const Text(
                        'If you lack group authority, attendance is still saved immediately and an approval request is sent.',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: addToGroup,
                      onChanged: (v) => setSheet(() => addToGroup = v),
                    ),
                    if (addToGroup)
                      DropdownButtonFormField<String>(
                        key: ValueKey('addgrp-$targetGroupId'),
                        initialValue: targetGroupId,
                        decoration: const InputDecoration(labelText: 'Target Group'),
                        isExpanded: true,
                        items: availableGroups
                            .map((g) => DropdownMenuItem(value: g.id, child: Text(g.name)))
                            .toList(),
                        onChanged: (v) => setSheet(() => targetGroupId = v),
                      ),
                  ],
                  if (sheetError != null) ...[
                    const SizedBox(height: 8),
                    Text(sheetError!, style: const TextStyle(color: DesignTokens.danger)),
                  ],
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: submitting ? null : submitAdd,
                    child: Text(
                      submitting
                          ? 'Saving...'
                          : addToGroup
                              ? 'Add to Group & Mark Present'
                              : 'Save & Mark Present',
                    ),
                  ),
                ],
              ),
            ),
          );
            },
          );
        },
      ),
    );
  }

  Future<void> _logOutreachContactDialog() async {
    final contactsCtrl = TextEditingController(text: '1');
    final invitesCtrl = TextEditingController(text: '1');
    final notesCtrl = TextEditingController();
    String? workerPersonId = _allPeople.isNotEmpty ? _allPeople.first.id : null;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Log Evangelism Contacts'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'People contacted during outreach are tracked separately from participating workers/guests in attendance.',
                  style: TextStyle(fontSize: 12, color: DesignTokens.inkSecondary),
                ),
                const SizedBox(height: 10),
                if (_allPeople.isNotEmpty) ...[
                  DropdownButtonFormField<String>(
                    key: ValueKey('owrk-$workerPersonId'),
                    initialValue: workerPersonId,
                    decoration: const InputDecoration(labelText: 'Outreach Worker *'),
                    isExpanded: true,
                    items: _allPeople
                        .map((p) => DropdownMenuItem(value: p.id, child: Text(p.fullName)))
                        .toList(),
                    onChanged: (v) => setDlg(() => workerPersonId = v),
                  ),
                  const SizedBox(height: 8),
                ],
                TextField(
                  controller: contactsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Community Contacts Made *'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: invitesCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Invitations Given *'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Contact Name / Notes (optional)',
                    hintText: 'e.g. Met Market St trader Rose, invited for Sunday',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Log Outreach')),
          ],
        ),
      ),
    );

    final contactsCount = int.tryParse(contactsCtrl.text.trim()) ?? 0;
    final invitesCount = int.tryParse(invitesCtrl.text.trim()) ?? 0;
    final cNotes = notesCtrl.text.trim();
    contactsCtrl.dispose();
    invitesCtrl.dispose();
    notesCtrl.dispose();
    if (ok != true || workerPersonId == null) return;

    final branchId = _activity?['branchId']?.toString() ??
        ref.read(authSessionProvider).selectedBranchId ??
        ref.read(authSessionProvider).tenantContext?.branches.firstOrNull?.id ??
        'branch-main';

    await ref.read(syncOutboxProvider.notifier).submitOrQueue(
      actionType: 'log_outreach_contact',
      endpointPath: '/activities/outreach',
      payload: {
        'branchId': branchId,
        'activityInstanceId': widget.activityId,
        'workerPersonId': workerPersonId,
        'contactsMadeCount': contactsCount,
        'invitationsGivenCount': invitesCount,
        if (cNotes.isNotEmpty) 'notes': cNotes,
      },
    );
    await _load();
  }

  Future<void> _submit() async {
    if (_isInactiveActivity) return;
    setState(() => _saving = true);
    final ts = DateTime.now().millisecondsSinceEpoch;
    final entries = _entriesByPersonId.values
        .where((e) => e.status != 'unknown' || e.dirty)
        .map((e) => <String, dynamic>{
              'personId': e.personId,
              'status': e.status,
              'attendeeType': e.attendeeType,
              if (e.absenceReason != null && e.absenceReason!.isNotEmpty) 'absenceReason': e.absenceReason,
              if (e.invitedByPersonId != null) 'invitedByPersonId': e.invitedByPersonId,
              'clientActionId': '${widget.activityId}-${e.personId}-$ts',
            })
        .toList();
    final anon = int.tryParse(_anonCtrl.text.trim()) ?? 0;

    try {
      final res = await ref.read(syncOutboxProvider.notifier).submitOrQueue(
        actionType: 'attendance_batch',
        endpointPath: '/activities/attendance',
        payload: {
          'activityId': widget.activityId,
          'anonymousHeadcount': anon,
          'entries': entries,
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res?['queuedOffline'] == true ? 'Attendance queued offline' : 'Attendance saved')),
        );
        final router = GoRouter.maybeOf(context);
        if (router != null && router.canPop()) {
          router.pop();
        } else {
          Navigator.of(context).maybePop();
        }
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final allRows = _entriesByPersonId.values.toList()
      ..sort((a, b) => a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase()));
    final presentTotal = allRows.where((r) => r.status == 'present').length;
    final absentTotal = allRows.where((r) => r.status == 'absent').length;
    final excusedTotal = allRows.where((r) => r.status == 'excused').length;
    final unknownTotal = allRows.where((r) => r.status == 'unknown').length;

    final query = _rosterSearchCtrl.text.trim().toLowerCase();
    final filteredRows = allRows.where((r) {
      if (_statusFilter != 'all' && r.status != _statusFilter) return false;
      if (query.isEmpty) return true;
      return r.fullName.toLowerCase().contains(query) ||
          (r.phoneE164 ?? '').toLowerCase().contains(query);
    }).toList();

    final isOutreach = _activity?['activityType']?.toString() == 'outreach';

    return Scaffold(
      appBar: AppBar(title: const Text('Take Attendance')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Padding(padding: const EdgeInsets.all(16), child: ErrorRetryView(message: _error!, onRetry: _load))
              : ListView(
                  padding: const EdgeInsets.all(DesignTokens.space16),
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(DesignTokens.space16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _activity?['title']?.toString() ?? 'Activity Attendance',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                Chip(label: Text('Present: $presentTotal')),
                                Chip(label: Text('Absent: $absentTotal')),
                                Chip(label: Text('Excused: $excusedTotal')),
                                Chip(label: Text('Not Recorded: $unknownTotal')),
                              ],
                            ),
                            if (_isInactiveActivity) ...[
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: DesignTokens.dangerSoft,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text(
                                  'This activity is Cancelled / Not Held. Named attendance is locked so members are not falsely marked absent.',
                                  style: TextStyle(color: DesignTokens.danger, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    if (_membershipRequestNotice != null) ...[
                      const SizedBox(height: DesignTokens.space12),
                      Container(
                        padding: const EdgeInsets.all(DesignTokens.space12),
                        decoration: BoxDecoration(
                          color: DesignTokens.warningSoft,
                          borderRadius: BorderRadius.circular(DesignTokens.radiusCard),
                        ),
                        child: Text(
                          _membershipRequestNotice!,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                    if (!_isInactiveActivity) ...[
                      const SizedBox(height: DesignTokens.space12),
                      Semantics(
                        label: 'Searchable multi-select attendees dropdown and Add attendee actions',
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ElevatedButton.icon(
                              key: const Key('attendance-multiselect-trigger'),
                              onPressed: _openMultiSelectPresentDialog,
                              icon: const Icon(LucideIcons.listChecks, size: 16),
                              label: Text('Select Members (Multi-Select · $presentTotal)'),
                            ),
                            OutlinedButton.icon(
                              key: const Key('add-attendee-btn'),
                              onPressed: _openAddAttendeeSheet,
                              icon: const Icon(LucideIcons.userPlus, size: 16),
                              label: const Text('Add Attendee'),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: DesignTokens.space12),
                    TextField(
                      controller: _anonCtrl,
                      enabled: !_isInactiveActivity,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Supplemental Anonymous Headcount',
                        helperText: 'Supplements named attendance — never replaces identified attendees',
                      ),
                    ),
                    const SizedBox(height: DesignTokens.space12),
                    TextField(
                      controller: _rosterSearchCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Filter expected / recorded attendees',
                        prefixIcon: Icon(LucideIcons.search, size: 16),
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final entry in const {
                            'all': 'All',
                            'present': 'Present',
                            'absent': 'Absent',
                            'excused': 'Excused',
                            'unknown': 'Not Recorded',
                          }.entries)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(entry.value),
                                selected: _statusFilter == entry.key,
                                onSelected: (_) => setState(() => _statusFilter = entry.key),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: DesignTokens.space12),
                    if (filteredRows.isEmpty)
                      const EmptyStateView(
                        title: 'No matching attendees',
                        subtitle: 'Use Add Attendee or Select Members above to record participation.',
                        icon: LucideIcons.users,
                      )
                    else
                      ...filteredRows.map((item) {
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(item.fullName, style: const TextStyle(fontWeight: FontWeight.w700)),
                                    Chip(
                                      visualDensity: VisualDensity.compact,
                                      label: Text(
                                        item.attendeeType == 'guest'
                                            ? 'Guest'
                                            : item.attendeeType == 'worker'
                                                ? 'Worker'
                                                : item.membershipStage.replaceAll('_', ' '),
                                      ),
                                    ),
                                    if (item.expectedRole != null)
                                      Chip(
                                        visualDensity: VisualDensity.compact,
                                        label: Text('Role: ${item.expectedRole}'),
                                      ),
                                  ],
                                ),
                                if (item.phoneE164 != null || item.invitedByName != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    '${item.phoneE164 ?? ''}'
                                    '${item.invitedByName != null ? ' · Invited by ${item.invitedByName}' : ''}',
                                    style: const TextStyle(fontSize: 12, color: DesignTokens.inkSecondary),
                                  ),
                                ],
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    for (final stEntry in const {
                                      'present': 'Present',
                                      'absent': 'Absent',
                                      'excused': 'Excused',
                                      'unknown': 'Not Recorded',
                                    }.entries)
                                      ChoiceChip(
                                        label: Text(stEntry.value),
                                        selected: item.status == stEntry.key,
                                        onSelected: _isInactiveActivity
                                            ? null
                                            : (_) => setState(() {
                                                  item.status = stEntry.key;
                                                  if (stEntry.key == 'present') item.absenceReason = null;
                                                  item.dirty = true;
                                                }),
                                      ),
                                  ],
                                ),
                                if (item.status == 'absent' || item.status == 'excused') ...[
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          item.absenceReason != null && item.absenceReason!.isNotEmpty
                                              ? 'Reason: ${item.absenceReason}'
                                              : 'No absence reason recorded',
                                          style: const TextStyle(fontSize: 12, color: DesignTokens.inkSecondary),
                                        ),
                                      ),
                                      if (!_isInactiveActivity)
                                        TextButton(
                                          onPressed: () => _editAbsenceReason(item),
                                          child: Text(item.absenceReason == null ? 'Add Reason' : 'Edit Reason'),
                                        ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      }),
                    if (isOutreach) ...[
                      const SizedBox(height: DesignTokens.space12),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(DesignTokens.space16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    'Evangelism Contacts Reached (${_outreachLogs.length})',
                                    style: Theme.of(context).textTheme.titleMedium,
                                  ),
                                  if (!_isInactiveActivity)
                                    OutlinedButton.icon(
                                      onPressed: _logOutreachContactDialog,
                                      icon: const Icon(LucideIcons.plus, size: 15),
                                      label: const Text('Log Contact'),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Logged separately from participating outreach workers/guests in named attendance above.',
                                style: TextStyle(fontSize: 12, color: DesignTokens.inkSecondary),
                              ),
                              ..._outreachLogs.map(
                                (ol) => ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(ol['workerName']?.toString() ?? 'Outreach Worker'),
                                  subtitle: Text(
                                    '${ol['contactsMadeCount'] ?? 0} contacts · ${ol['invitationsGivenCount'] ?? 0} invitations'
                                    '${(ol['notes'] ?? '').toString().isNotEmpty ? ' · ${ol['notes']}' : ''}',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: DesignTokens.space16),
                    ElevatedButton(
                      onPressed: (_saving || _isInactiveActivity) ? null : _submit,
                      child: Text(_saving ? 'Saving...' : 'Save Attendance Batch'),
                    ),
                    const SizedBox(height: 32),
                  ],
                ),
    );
  }
}

/// E05: Section-Owned Sunday / Service Report, Review, Confidentiality & Offline Sync
class SundayReportAndVolunteersScreen extends ConsumerStatefulWidget {
  final String? activityId;
  final String? initialSection;
  const SundayReportAndVolunteersScreen({
    super.key,
    this.activityId,
    this.initialSection,
  });

  @override
  ConsumerState<SundayReportAndVolunteersScreen> createState() =>
      _SundayReportAndVolunteersScreenState();
}

class _SundayReportAndVolunteersScreenState
    extends ConsumerState<SundayReportAndVolunteersScreen> {
  final _anonHeadcountCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  bool _loading = true;
  bool _submitting = false;
  String? _error;
  String? _statusMsg;
  bool _statusIsOffline = false;

  String? _effectiveActivityId;
  List<ActivityItem> _serviceChoices = const [];
  SundayServiceReportData? _report;

  bool _confirmedZeroAttendance = false;
  bool _confirmedZeroFirstTimers = false;
  bool _confirmedZeroDecisions = false;
  bool _confirmedZeroOffering = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  @override
  void didUpdateWidget(covariant SundayReportAndVolunteersScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activityId != widget.activityId && widget.activityId != null) {
      _effectiveActivityId = widget.activityId;
      Future.microtask(_load);
    }
  }

  @override
  void dispose() {
    _anonHeadcountCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    final session = ref.read(authSessionProvider);

    try {
      String? targetId = widget.activityId ?? _effectiveActivityId;

      if (session.activeTenantId == null) {
        if (mounted) {
          setState(() {
            _loading = false;
            _error = 'Sign in to a church workspace to load service reports.';
          });
        }
        return;
      }

      if (targetId == null) {
        final actsRes = await ref.read(apiClientProvider).getJson(
          '/activities',
          tenantId: session.activeTenantId,
          query: {
            if (session.selectedBranchId != null) 'branchId': session.selectedBranchId!,
          },
        );
        final acts = ((actsRes['activities'] as List<dynamic>?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(ActivityItem.fromJson)
            .toList();
        _serviceChoices = acts;
        final preferred = acts.where((a) => a.requiresServiceReport || a.activityType == 'sunday_service');
        targetId = preferred.isNotEmpty
            ? preferred.first.id
            : (acts.isNotEmpty ? acts.first.id : null);
        _effectiveActivityId = targetId;
      }

      if (targetId == null) {
        if (mounted) {
          setState(() {
            _loading = false;
            _report = null;
          });
        }
        return;
      }

      final res = await ref.read(apiClientProvider).getJson(
        '/activities/$targetId/sunday-report',
        tenantId: session.activeTenantId,
      );
      final parsed = SundayServiceReportData.fromJson(res);
      if (mounted) _applyLoadedReport(parsed);
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.toString();
        });
      }
    }
  }

  void _applyLoadedReport(SundayServiceReportData data) {
    setState(() {
      _report = data;
      _loading = false;
      _anonHeadcountCtrl.text = data.anonymousHeadcount.toString();
      _notesCtrl.text = data.serviceNotes ?? '';
      _confirmedZeroAttendance = data.confirmedZeroAttendance;
      _confirmedZeroFirstTimers = data.confirmedZeroFirstTimers;
      _confirmedZeroDecisions = data.confirmedZeroDecisions;
      _confirmedZeroOffering = data.confirmedZeroOffering;
    });
  }

  Future<void> _sendReportAction({
    required String action,
    String? section,
    bool strictZeroCheck = false,
    String? reason,
    int? correctionDueMinutes,
  }) async {
    final rep = _report;
    final actId = _effectiveActivityId ?? rep?.activityId;
    if (rep == null || actId == null) return;

    setState(() {
      _submitting = true;
      _error = null;
      _statusMsg = null;
    });

    final payload = <String, dynamic>{
      'action': action,
      'section': ?section,
      'anonymousHeadcount': int.tryParse(_anonHeadcountCtrl.text.trim()) ?? rep.anonymousHeadcount,
      'serviceNotes': _notesCtrl.text.trim(),
      'confirmedZeroAttendance': _confirmedZeroAttendance,
      'confirmedZeroFirstTimers': _confirmedZeroFirstTimers,
      'confirmedZeroDecisions': _confirmedZeroDecisions,
      'confirmedZeroOffering': _confirmedZeroOffering,
      if (strictZeroCheck) 'strictZeroCheck': true,
      'reason': ?reason,
      'correctionDueMinutes': ?correctionDueMinutes,
    };

    try {
      await ref.read(syncOutboxProvider.notifier).submitOrQueue(
        actionType: action == 'save_draft'
            ? 'save_service_report_draft'
            : 'submit_service_report_section',
        endpointPath: '/activities/$actId/sunday-report',
        payload: payload,
      );

      final stillPending = ref.read(syncOutboxProvider).hasPendingForActivity(actId);
      if (stillPending) {
        if (mounted) {
          setState(() {
            _submitting = false;
            _statusIsOffline = true;
            _statusMsg =
                'Saved offline — queued for server sync. Reminders remain active until synced and accepted.';
          });
        }
        return;
      }

      await _load();
      if (mounted) {
        setState(() {
          _submitting = false;
          _statusIsOffline = false;
          _statusMsg = action == 'save_draft'
              ? 'Draft saved. Reminder schedule unchanged until section submission.'
              : 'Updated $section section ($action).';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = e.toString();
        });
      }
    }
  }

  Future<void> _returnForCorrectionDialog(String section) async {
    final reasonCtrl = TextEditingController();
    final dueCtrl = TextEditingController(text: '240');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Return ${section[0].toUpperCase()}${section.substring(1)} Section'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Provide a clear correction reason and due window. Previous submissions remain in audit history.',
                style: TextStyle(fontSize: 12, color: DesignTokens.inkSecondary),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Correction Reason *',
                  hintText: 'e.g. Confirm overflow tent headcount',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: dueCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Correction due in (minutes)',
                  hintText: '240',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: DesignTokens.warning),
            child: const Text('Return Section'),
          ),
        ],
      ),
    );

    final reason = reasonCtrl.text.trim();
    final dueMinutes = int.tryParse(dueCtrl.text.trim())?.clamp(15, 10080) ?? 240;
    reasonCtrl.dispose();
    dueCtrl.dispose();

    if (ok != true) return;
    if (reason.length < 3) {
      setState(() => _error = 'Correction reason must be at least 3 characters.');
      return;
    }

    await _sendReportAction(
      action: 'return_for_correction',
      section: section,
      reason: reason,
      correctionDueMinutes: dueMinutes,
    );
  }

  Color _sectionBorderColor(String sectionKey) {
    if (widget.initialSection == sectionKey) return DesignTokens.primary;
    return DesignTokens.border;
  }

  double _sectionBorderWidth(String sectionKey) =>
      widget.initialSection == sectionKey ? 2 : 1;

  Widget _buildReviewControls(String section, String status, bool canReview) {
    if (!canReview) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (status != 'complete')
            OutlinedButton.icon(
              onPressed: _submitting
                  ? null
                  : () => _sendReportAction(action: 'approve_section', section: section),
              icon: const Icon(LucideIcons.checkCircle, size: 15),
              label: const Text('Approve Section'),
            ),
          OutlinedButton(
            onPressed: _submitting ? null : () => _returnForCorrectionDialog(section),
            style: OutlinedButton.styleFrom(foregroundColor: DesignTokens.warning),
            child: const Text('Return for Correction'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rep = _report;
    final effectiveId = _effectiveActivityId ?? rep?.activityId ?? '';
    final syncState = ref.watch(syncOutboxProvider);
    final pendingItems =
        effectiveId.isEmpty ? const [] : syncState.pendingForActivity(effectiveId);
    final isOverdue = rep?.reportDeadlineAt != null &&
        DateTime.tryParse(rep!.reportDeadlineAt!)?.isBefore(DateTime.now().toUtc()) == true &&
        rep.overallStatus != 'complete' &&
        rep.cancelledAt == null;

    return Scaffold(
      appBar: AppBar(
        title: Text(rep == null ? 'Activity Report' : '${activityTypeLabel(rep.activityType)} Report'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null && rep == null
              ? Padding(
                  padding: const EdgeInsets.all(16),
                  child: ErrorRetryView(message: _error!, onRetry: _load),
                )
              : rep == null
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('No scheduled activities found yet. Create an activity first.'),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.all(DesignTokens.space16),
                      children: [
                        if (widget.activityId == null && _serviceChoices.length > 1) ...[
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(DesignTokens.space12),
                              child: DropdownButtonFormField<String>(
                                key: ValueKey('sel-svc-$_effectiveActivityId'),
                                initialValue: _serviceChoices.any((a) => a.id == _effectiveActivityId)
                                    ? _effectiveActivityId
                                    : _serviceChoices.first.id,
                                decoration: const InputDecoration(labelText: 'Select Activity Occurrence'),
                                isExpanded: true,
                                items: _serviceChoices
                                    .map(
                                      (a) => DropdownMenuItem(
                                        value: a.id,
                                        child: Text(
                                          '${a.title} (${activityTypeLabel(a.activityType)} · ${a.serviceDateLocal ?? ''} ${a.localClosingTime ?? ''})',
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null && v != _effectiveActivityId) {
                                    _effectiveActivityId = v;
                                    _load();
                                  }
                                },
                              ),
                            ),
                          ),
                          const SizedBox(height: DesignTokens.space12),
                        ],
                        if (pendingItems.isNotEmpty) ...[
                          Container(
                            padding: const EdgeInsets.all(DesignTokens.space12),
                            decoration: BoxDecoration(
                              color: DesignTokens.warningSoft,
                              borderRadius: BorderRadius.circular(DesignTokens.radiusCard),
                              border: Border.all(
                                color: DesignTokens.warning.withValues(alpha: 0.4),
                              ),
                            ),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                const Icon(LucideIcons.refreshCw, size: 16, color: DesignTokens.warning),
                                Text(
                                  'Pending sync (${pendingItems.length} offline action(s)). Reminders stop only after server sync completes.',
                                  style: const TextStyle(
                                    color: DesignTokens.inkPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                TextButton(
                                  onPressed: () async {
                                    await ref.read(syncOutboxProvider.notifier).syncNow();
                                    await _load();
                                  },
                                  child: const Text('Sync Now'),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: DesignTokens.space12),
                        ],
                        if (_error != null) ...[
                          Container(
                            padding: const EdgeInsets.all(DesignTokens.space12),
                            decoration: BoxDecoration(
                              color: DesignTokens.dangerSoft,
                              borderRadius: BorderRadius.circular(DesignTokens.radiusCard),
                            ),
                            child: Text(_error!, style: const TextStyle(color: DesignTokens.danger)),
                          ),
                          const SizedBox(height: DesignTokens.space12),
                        ],
                        if (_statusMsg != null) ...[
                          Container(
                            padding: const EdgeInsets.all(DesignTokens.space12),
                            decoration: BoxDecoration(
                              color: _statusIsOffline
                                  ? DesignTokens.warningSoft
                                  : DesignTokens.successSoft,
                              borderRadius: BorderRadius.circular(DesignTokens.radiusCard),
                            ),
                            child: Text(
                              _statusMsg!,
                              style: TextStyle(
                                color: _statusIsOffline ? DesignTokens.warning : DesignTokens.success,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(height: DesignTokens.space12),
                        ],

                        // Header Context Card
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(DesignTokens.space16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(rep.title, style: Theme.of(context).textTheme.titleLarge),
                                    ReportStatusChip(status: rep.overallStatus, overdue: isOverdue),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${activityTypeLabel(rep.activityType)} · ${rep.serviceDateLocal ?? 'Date TBD'} • '
                                  'Start ${rep.localStartTime ?? 'Not set'} - Close ${rep.localClosingTime ?? 'Not set'} (${rep.timezone})',
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Required sections: ${rep.reportPolicy.applicableSections.join(', ')}'
                                  '${!rep.reportPolicy.includeOfferings ? ' (Offerings & Decisions not required for this activity type)' : ''}',
                                  style: const TextStyle(fontSize: 12, color: DesignTokens.inkSecondary),
                                ),
                                if (rep.reportDeadlineAt != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    'Deadline: ${ServiceScheduleHelper.formatInstantInZone(rep.reportDeadlineAt, rep.timezone)} (${rep.timezone})',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: isOverdue ? DesignTokens.danger : DesignTokens.inkSecondary,
                                    ),
                                  ),
                                ],
                                if (rep.returnReason != null && rep.returnReason!.isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: DesignTokens.warningSoft,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      'Returned (${rep.returnedSection ?? 'section'}): ${rep.returnReason}'
                                      '${rep.correctionDueAt != null ? ' • Due ${ServiceScheduleHelper.formatInstantInZone(rep.correctionDueAt, rep.timezone)}' : ''}',
                                      style: const TextStyle(
                                        color: DesignTokens.warning,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: DesignTokens.space12),

                        // Section 1: Attendance
                        Card(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(DesignTokens.radiusCard),
                            side: BorderSide(
                              color: _sectionBorderColor('attendance'),
                              width: _sectionBorderWidth('attendance'),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(DesignTokens.space16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text('1. Attendance & Headcount', style: Theme.of(context).textTheme.titleMedium),
                                    ReportStatusChip(status: rep.attendanceSectionStatus),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Synced Named Check-Ins: ${rep.identifiedPresentCount} (no duplicate entry needed)',
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: TextButton.icon(
                                    onPressed: () => context
                                        .push('/activities/${rep.activityId}/attendance')
                                        .then((_) => _load()),
                                    icon: const Icon(LucideIcons.users, size: 15),
                                    label: const Text('Open Attendance Register'),
                                  ),
                                ),
                                TextField(
                                  controller: _anonHeadcountCtrl,
                                  enabled: rep.permissions.canEditAttendance,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Anonymous / Overflow Headcount',
                                  ),
                                ),
                                CheckboxListTile(
                                  contentPadding: EdgeInsets.zero,
                                  value: _confirmedZeroAttendance,
                                  onChanged: rep.permissions.canEditAttendance
                                      ? (v) => setState(() => _confirmedZeroAttendance = v == true)
                                      : null,
                                  title: const Text('Confirmed zero attendance (distinct from incomplete draft)'),
                                ),
                                if (rep.permissions.canEditAttendance) ...[
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      OutlinedButton(
                                        onPressed: _submitting
                                            ? null
                                            : () => _sendReportAction(
                                                  action: 'save_draft',
                                                  section: 'attendance',
                                                ),
                                        child: const Text('Save Draft'),
                                      ),
                                      ElevatedButton(
                                        onPressed: _submitting
                                            ? null
                                            : () => _sendReportAction(
                                                  action: 'submit_section',
                                                  section: 'attendance',
                                                  strictZeroCheck: true,
                                                ),
                                        child: const Text('Submit Attendance'),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  const Text(
                                    'Draft saving keeps attendance reminders active until submitted.',
                                    style: TextStyle(fontSize: 12, color: DesignTokens.inkSecondary),
                                  ),
                                ],
                                _buildReviewControls(
                                  'attendance',
                                  rep.attendanceSectionStatus,
                                  rep.permissions.canReviewAttendanceAndMinistry,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: DesignTokens.space12),

                        // Section 2: Ministry / Activity Summary & Notes (Policy-Tailored)
                        if (rep.reportPolicy.applicableSections.contains('ministry') ||
                            rep.reportPolicy.requireMinistryNotes) ...[
                          Card(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(DesignTokens.radiusCard),
                              side: BorderSide(
                                color: _sectionBorderColor('ministry'),
                                width: _sectionBorderWidth('ministry'),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(DesignTokens.space16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    alignment: WrapAlignment.spaceBetween,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        (rep.reportPolicy.includeFirstTimers ||
                                                rep.reportPolicy.includeDecisionsForChrist)
                                            ? '2. Ministry, First-Timers & Decisions'
                                            : '2. Activity Summary & Notes',
                                        style: Theme.of(context).textTheme.titleMedium,
                                      ),
                                      ReportStatusChip(status: rep.ministrySectionStatus),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  if (rep.reportPolicy.includeFirstTimers ||
                                      rep.reportPolicy.includeDecisionsForChrist) ...[
                                    Text(
                                      [
                                        if (rep.reportPolicy.includeFirstTimers)
                                          'First-Timers: ${rep.firstTimersCount}',
                                        if (rep.reportPolicy.includeDecisionsForChrist)
                                          'Decisions for Christ: ${rep.decisionsCount}',
                                        'Invitations: ${rep.invitationsCount}',
                                      ].join('  ·  '),
                                      style: const TextStyle(fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                  if (rep.reportPolicy.includeFirstTimers &&
                                      rep.linkedFirstTimers.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    const Text(
                                      'Linked First-Timers (48-hour follow-up deadlines remain independent of report review):',
                                      style: TextStyle(fontSize: 12, color: DesignTokens.inkSecondary),
                                    ),
                                    ...rep.linkedFirstTimers.map(
                                      (ft) => ListTile(
                                        dense: true,
                                        contentPadding: EdgeInsets.zero,
                                        title: Text('Care Case ${ft.careCaseId} (${ft.status})'),
                                        subtitle: Text(
                                          '48h Deadline: ${ServiceScheduleHelper.formatInstantInZone(ft.deadlineAt, rep.timezone)}',
                                        ),
                                        trailing: const Icon(LucideIcons.chevronRight, size: 16),
                                        onTap: () => context.push('/care/${ft.careCaseId}'),
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 8),
                                  TextField(
                                    controller: _notesCtrl,
                                    enabled: rep.permissions.canEditMinistry,
                                    maxLines: 3,
                                    decoration: InputDecoration(
                                      labelText: (rep.reportPolicy.includeFirstTimers ||
                                              rep.reportPolicy.includeDecisionsForChrist)
                                          ? 'Service Notes, Testimonies & Coordination Highlights'
                                          : '${activityTypeLabel(rep.activityType)} Notes & Outcomes',
                                    ),
                                  ),
                                  if (rep.reportPolicy.includeFirstTimers)
                                    CheckboxListTile(
                                      contentPadding: EdgeInsets.zero,
                                      value: _confirmedZeroFirstTimers,
                                      onChanged: rep.permissions.canEditMinistry
                                          ? (v) => setState(() => _confirmedZeroFirstTimers = v == true)
                                          : null,
                                      title: const Text('Confirmed zero first-timers'),
                                    ),
                                  if (rep.reportPolicy.includeDecisionsForChrist)
                                    CheckboxListTile(
                                      contentPadding: EdgeInsets.zero,
                                      value: _confirmedZeroDecisions,
                                      onChanged: rep.permissions.canEditMinistry
                                          ? (v) => setState(() => _confirmedZeroDecisions = v == true)
                                          : null,
                                      title: const Text('Confirmed zero decisions for Christ'),
                                    ),
                                  if (rep.permissions.canEditMinistry) ...[
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        OutlinedButton(
                                          onPressed: _submitting
                                              ? null
                                              : () => _sendReportAction(
                                                    action: 'save_draft',
                                                    section: 'ministry',
                                                  ),
                                          child: const Text('Save Draft'),
                                        ),
                                        ElevatedButton(
                                          onPressed: _submitting
                                              ? null
                                              : () => _sendReportAction(
                                                    action: 'submit_section',
                                                    section: 'ministry',
                                                    strictZeroCheck: true,
                                                  ),
                                          child: Text(
                                            (rep.reportPolicy.includeFirstTimers ||
                                                    rep.reportPolicy.includeDecisionsForChrist)
                                                ? 'Submit Ministry'
                                                : 'Submit Notes',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                  _buildReviewControls(
                                    'ministry',
                                    rep.ministrySectionStatus,
                                    rep.permissions.canReviewAttendanceAndMinistry,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: DesignTokens.space12),
                        ],

                        // Section 3: Finance & Offerings (Policy-Gated & Confidentiality Enforced)
                        if (rep.reportPolicy.includeOfferings ||
                            rep.reportPolicy.applicableSections.contains('finance'))
                          Card(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(DesignTokens.radiusCard),
                              side: BorderSide(
                                color: _sectionBorderColor('finance'),
                                width: _sectionBorderWidth('finance'),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(DesignTokens.space16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    alignment: WrapAlignment.spaceBetween,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: [
                                      Text('3. Offerings & Finance', style: Theme.of(context).textTheme.titleMedium),
                                      ReportStatusChip(status: rep.financeConfidential.status),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  if (rep.financeConfidential.restricted) ...[
                                    Container(
                                      padding: const EdgeInsets.all(DesignTokens.space12),
                                      decoration: BoxDecoration(
                                        color: DesignTokens.surfaceAlt,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: DesignTokens.border),
                                      ),
                                      child: Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Icon(LucideIcons.lock, size: 18, color: DesignTokens.inkSecondary),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              'Confidential financial details hidden — Section status: ${rep.financeConfidential.status}. Only authorised Finance Officers or Senior Pastors can inspect offering figures.',
                                              style: const TextStyle(fontSize: 13),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ] else ...[
                                    Text(
                                      'Recorded Offerings Total: ${formatMoneyMinor(rep.financeConfidential.offeringTotalMinor ?? 0, rep.financeConfidential.offeringCurrency ?? 'GHS')}',
                                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                                    ),
                                    const SizedBox(height: 6),
                                    ...rep.financeConfidential.offeringEntries.map(
                                      (entry) => ListTile(
                                        dense: true,
                                        contentPadding: EdgeInsets.zero,
                                        title: Text(entry.description),
                                        subtitle: Text('Ledger status: ${entry.status}'),
                                        trailing: Text(
                                          formatMoneyMinor(entry.amountMinor, entry.currency),
                                          style: const TextStyle(fontWeight: FontWeight.w700),
                                        ),
                                      ),
                                    ),
                                    CheckboxListTile(
                                      contentPadding: EdgeInsets.zero,
                                      value: _confirmedZeroOffering,
                                      onChanged: rep.permissions.canEditFinance
                                          ? (v) => setState(() => _confirmedZeroOffering = v == true)
                                          : null,
                                      title: const Text('Confirmed zero offering recorded'),
                                    ),
                                    if (rep.permissions.canEditFinance) ...[
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          OutlinedButton(
                                            onPressed: _submitting
                                                ? null
                                                : () => _sendReportAction(
                                                      action: 'save_draft',
                                                      section: 'finance',
                                                    ),
                                            child: const Text('Save Draft'),
                                          ),
                                          ElevatedButton(
                                            onPressed: _submitting
                                                ? null
                                                : () => _sendReportAction(
                                                      action: 'submit_section',
                                                      section: 'finance',
                                                      strictZeroCheck: true,
                                                    ),
                                            child: const Text('Submit Finance'),
                                          ),
                                        ],
                                      ),
                                    ],
                                    _buildReviewControls(
                                      'finance',
                                      rep.financeSectionStatus,
                                      rep.permissions.canApproveFinance,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        if (rep.permissions.canReviewAttendanceAndMinistry &&
                            rep.overallStatus != 'complete') ...[
                          const SizedBox(height: DesignTokens.space12),
                          ElevatedButton.icon(
                            onPressed: _submitting
                                ? null
                                : () => _sendReportAction(action: 'approve_all'),
                            icon: const Icon(LucideIcons.checkCircle, size: 16),
                            label: const Text('Approve All Authorised Sections'),
                          ),
                        ],
                        if (rep.history.isNotEmpty) ...[
                          const SizedBox(height: DesignTokens.space12),
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(DesignTokens.space16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Submission & Review History', style: Theme.of(context).textTheme.titleMedium),
                                  const SizedBox(height: 8),
                                  ...rep.history.map(
                                    (h) => ListTile(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      title: Text('${h.section} · ${h.action} to ${h.newStatus}'),
                                      subtitle: Text(
                                        '${ServiceScheduleHelper.formatInstantInZone(h.createdAt, rep.timezone)}'
                                        '${h.reason != null ? ' · ${h.reason}' : ''}',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                        if (rep.reminders.isNotEmpty) ...[
                          const SizedBox(height: DesignTokens.space12),
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(DesignTokens.space16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Reminder Delivery Status', style: Theme.of(context).textTheme.titleMedium),
                                  const SizedBox(height: 8),
                                  ...rep.reminders.map(
                                    (r) => ListTile(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      title: Text('${r.section} · ${r.stageKey} (${r.kind})'),
                                      subtitle: Text(
                                        '${ServiceScheduleHelper.formatInstantInZone(r.scheduledForUtc, rep.timezone)} · ${r.status}'
                                        '${r.reasonText != null ? ' — ${r.reasonText}' : ''}',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 32),
                      ],
                    ),
    );
  }
}

/// Manages a fixed-size group of [TextEditingController] instances tied to widget disposal.
class _TextControllerGroupScope extends StatefulWidget {
  final int count;
  final Widget Function(BuildContext context, List<TextEditingController> ctrls) builder;

  const _TextControllerGroupScope({required this.count, required this.builder});

  @override
  State<_TextControllerGroupScope> createState() => _TextControllerGroupScopeState();
}

class _TextControllerGroupScopeState extends State<_TextControllerGroupScope> {
  late final List<TextEditingController> _ctrls =
      List.generate(widget.count, (_) => TextEditingController());

  @override
  void dispose() {
    for (final c in _ctrls) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _ctrls);
}

class _ActivityActionPopupDialog extends ConsumerStatefulWidget {
  final ActivityItem activity;
  final VoidCallback onSaved;

  const _ActivityActionPopupDialog({
    required this.activity,
    required this.onSaved,
  });

  @override
  ConsumerState<_ActivityActionPopupDialog> createState() =>
      _ActivityActionPopupDialogState();
}

class _ActivityActionPopupDialogState
    extends ConsumerState<_ActivityActionPopupDialog> {
  int _tabIndex = 0;
  bool _loading = true;
  bool _saving = false;
  Map<String, dynamic>? _detail;
  String? _feedback;

  // Service Attendance form controllers
  late String _selectedServiceDate =
      widget.activity.serviceDateLocal ??
      DateTime.now().toIso8601String().split('T').first;
  final _above12Ctrl = TextEditingController();
  final _below12Ctrl = TextEditingController();
  final _totalAttCtrl = TextEditingController();
  final _newConvertCtrl = TextEditingController();
  final _firstTimersCtrl = TextEditingController();
  final _titheCtrl = TextEditingController();
  final _offeringCtrl = TextEditingController();

  // Activity Report form controllers
  final _reportHeadcountCtrl = TextEditingController();
  final _reportNotesCtrl = TextEditingController();

  // Edit Schedule form controllers
  late final TextEditingController _schedTitleCtrl =
      TextEditingController(text: widget.activity.title);
  late final TextEditingController _schedDateCtrl =
      TextEditingController(text: widget.activity.serviceDateLocal ?? '');
  late final TextEditingController _schedStartCtrl =
      TextEditingController(text: widget.activity.localStartTime ?? '');
  late final TextEditingController _schedEndCtrl =
      TextEditingController(text: widget.activity.localClosingTime ?? '');
  late final TextEditingController _schedVenueCtrl =
      TextEditingController(text: widget.activity.venueOrRoom ?? '');

  // Record Actual Times form controllers
  late final TextEditingController _actualStartCtrl =
      TextEditingController(text: widget.activity.localStartTime ?? '');
  late final TextEditingController _actualEndCtrl =
      TextEditingController(text: widget.activity.localClosingTime ?? '');

  // Mark Not Held / Cancel reason controller
  final _reasonCtrl = TextEditingController();

  // Member Roster state
  final _rosterSearchCtrl = TextEditingController();
  List<({String id, String name, String? phone})> _rosterMembers = const [];
  final Map<String, String> _rosterStatus = {};
  final Map<String, TextEditingController> _rosterExcuseCtrls = {};
  List<LocalServiceStatsRecord> _savedStats = const [];
  String? _statsError;

  @override
  void initState() {
    super.initState();
    _above12Ctrl.addListener(_recalcTotalAttendance);
    _below12Ctrl.addListener(_recalcTotalAttendance);
    Future.microtask(_loadDetail);
  }

  @override
  void dispose() {
    _above12Ctrl.dispose();
    _below12Ctrl.dispose();
    _totalAttCtrl.dispose();
    _newConvertCtrl.dispose();
    _firstTimersCtrl.dispose();
    _titheCtrl.dispose();
    _offeringCtrl.dispose();
    _reportHeadcountCtrl.dispose();
    _reportNotesCtrl.dispose();
    _schedTitleCtrl.dispose();
    _schedDateCtrl.dispose();
    _schedStartCtrl.dispose();
    _schedEndCtrl.dispose();
    _schedVenueCtrl.dispose();
    _actualStartCtrl.dispose();
    _actualEndCtrl.dispose();
    _reasonCtrl.dispose();
    _rosterSearchCtrl.dispose();
    for (final c in _rosterExcuseCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _recalcTotalAttendance() {
    final above = int.tryParse(_above12Ctrl.text.trim()) ?? 0;
    final below = int.tryParse(_below12Ctrl.text.trim()) ?? 0;
    if (_above12Ctrl.text.trim().isNotEmpty || _below12Ctrl.text.trim().isNotEmpty) {
      final sum = '${above + below}';
      if (_totalAttCtrl.text != sum) {
        _totalAttCtrl.text = sum;
      }
    }
  }

  Future<void> _loadSavedStats() async {
    final tid = ref.read(authSessionProvider).activeTenantId;
    if (tid == null) return;
    final list = await ref.read(localDatabaseProvider).listLocalServiceStats(
          tenantId: tid,
          activityId: widget.activity.id,
        );
    if (mounted) {
      setState(() => _savedStats = list);
    }
  }

  void _applyStatsRecordToForm(LocalServiceStatsRecord r) {
    setState(() {
      _selectedServiceDate = r.serviceDate;
      _above12Ctrl.text = '${r.attendeesAbove12}';
      _below12Ctrl.text = '${r.attendeesBelow12}';
      _totalAttCtrl.text = '${r.totalAttendance}';
      _newConvertCtrl.text = '${r.newConverts}';
      _firstTimersCtrl.text = '${r.firstTimers}';
      _titheCtrl.text = r.titheAmount.toStringAsFixed(2);
      _offeringCtrl.text = r.offeringAmount.toStringAsFixed(2);
      _statsError = null;
    });
  }

  Future<void> _importStatsSpreadsheet() async {
    setState(() {
      _statsError = null;
      _feedback = null;
    });
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['xlsx', 'csv'],
      );
      if (files.isEmpty) return;
      final file = files.first;
      final bytes = await file.xFile.readAsBytes();
      if (bytes.isEmpty) {
        setState(() {
          _statsError = 'Could not read the selected file. Please choose a valid .xlsx or .csv file.';
        });
        return;
      }

      final rows = ServiceStatsImporter.parseBytes(
        bytes: bytes,
        fileName: file.name,
      );
      final tid = ref.read(authSessionProvider).activeTenantId ?? 'local-workspace';
      final db = ref.read(localDatabaseProvider);

      final bulkRows = <Map<String, dynamic>>[];
      for (final row in rows) {
        final date = row.serviceDate ?? _selectedServiceDate;
        final above = row.attendeesAbove12 ?? 0;
        final below = row.attendeesBelow12 ?? 0;
        final total = row.totalAttendance ?? (above + below);
        final newConverts = row.newConverts ?? 0;
        final firstTimers = row.firstTimers ?? 0;
        final tithe = row.titheAmount ?? 0.0;
        final offering = row.offeringAmount ?? 0.0;
        await db.saveLocalServiceStats(
          tenantId: tid,
          activityId: widget.activity.id,
          serviceDate: date,
          attendeesAbove12: above,
          attendeesBelow12: below,
          totalAttendance: total,
          newConverts: newConverts,
          firstTimers: firstTimers,
          titheAmount: tithe,
          offeringAmount: offering,
        );
        bulkRows.add({
          'activityId': widget.activity.id,
          'branchId': widget.activity.branchId,
          'serviceDateLocal': date,
          'activityType': widget.activity.activityType,
          'totalAttendance': total,
          'attendeesAbove12': above,
          'attendeesBelow12': below,
          'newConvertsCount': newConverts,
          'firstTimersCount': firstTimers,
          'titheAmount': tithe,
          'offeringAmount': offering,
        });
      }

      final bulkPayload = <String, dynamic>{
        'activityId': widget.activity.id,
        'branchId': widget.activity.branchId,
        'rows': bulkRows,
      };
      try {
        await ref
            .read(apiClientProvider)
            .postJson('/activities/attendance/bulk', tenantId: tid, body: bulkPayload);
      } catch (_) {
        try {
          await ref.read(syncOutboxProvider.notifier).submitOrQueue(
            actionType: 'attendance_bulk',
            endpointPath: '/activities/attendance/bulk',
            payload: bulkPayload,
          );
        } catch (_) {
          // Local database rows are already saved; outbox/network errors will retry on sync.
        }
      }

      final first = rows.first;
      await _loadSavedStats();
      if (!mounted) return;
      setState(() {
        if (first.serviceDate != null) _selectedServiceDate = first.serviceDate!;
        if (first.attendeesAbove12 != null) _above12Ctrl.text = '${first.attendeesAbove12}';
        if (first.attendeesBelow12 != null) _below12Ctrl.text = '${first.attendeesBelow12}';
        if (first.totalAttendance != null) _totalAttCtrl.text = '${first.totalAttendance}';
        if (first.newConverts != null) _newConvertCtrl.text = '${first.newConverts}';
        if (first.firstTimers != null) _firstTimersCtrl.text = '${first.firstTimers}';
        if (first.titheAmount != null) _titheCtrl.text = first.titheAmount!.toStringAsFixed(2);
        if (first.offeringAmount != null) _offeringCtrl.text = first.offeringAmount!.toStringAsFixed(2);
        _feedback = rows.length == 1
            ? 'Imported "${file.name}" and saved to database.'
            : 'Imported ${rows.length} rows from "${file.name}" and saved to database.';
      });
      widget.onSaved();
    } catch (e) {
      if (mounted) {
        setState(() {
          _statsError = e.toString().replaceFirst('FormatException: ', '');
        });
      }
    }
  }

  Future<void> _loadDetail() async {
    if (!mounted) return;
    setState(() => _loading = true);
    await _loadSavedStats();
    if (!mounted) return;
    try {
      final tid = ref.read(authSessionProvider).activeTenantId;
      final res = await ref.read(apiClientProvider).getJson(
            '/activities/${widget.activity.id}',
            tenantId: tid,
          );
      var roster = <({String id, String name, String? phone})>[];
      try {
        final peopleRes = await ref.read(apiClientProvider).getJson(
              '/people',
              tenantId: tid,
              query: {'branchId': widget.activity.branchId},
            );
        final rawPeople = peopleRes['people'] as List<dynamic>? ?? const [];
        roster = rawPeople
            .whereType<Map<String, dynamic>>()
            .map((m) => (
                  id: m['id']?.toString() ?? '',
                  name: m['fullName']?.toString() ?? 'Member',
                  phone: m['phoneE164']?.toString(),
                ))
            .where((m) => m.id.isNotEmpty)
            .toList();
      } catch (_) {}
      if (mounted) {
        setState(() {
          _detail = res;
          _rosterMembers = roster;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _formattedServiceDate(String? raw) {
    final dt = raw != null ? DateTime.tryParse(raw) : null;
    if (dt == null) return raw ?? 'Service Date';
    const days = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    final dd = dt.day.toString().padLeft(2, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    return '${days[dt.weekday - 1]} $dd/$mm/${dt.year}';
  }

  Future<void> _pickServiceDate() async {
    final initial = DateTime.tryParse(_selectedServiceDate) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null && mounted) {
      final yyyy = picked.year.toString().padLeft(4, '0');
      final mm = picked.month.toString().padLeft(2, '0');
      final dd = picked.day.toString().padLeft(2, '0');
      setState(() {
        _selectedServiceDate = '$yyyy-$mm-$dd';
      });
    }
  }

  Future<void> _saveMemberRoster() async {
    // Validate that every excused member has a reason
    for (final m in _rosterMembers) {
      if (_rosterStatus[m.id] == 'excused') {
        final reason = _rosterExcuseCtrls[m.id]?.text.trim() ?? '';
        if (reason.isEmpty) {
          setState(() {
            _feedback =
                'Please enter the reason why ${m.name} was excused from church.';
          });
          return;
        }
      }
    }

    final marked = _rosterMembers.where((m) => _rosterStatus.containsKey(m.id)).toList();
    if (marked.isEmpty) {
      setState(() {
        _feedback = 'Tick at least one member as Present, Absent, or Excused.';
      });
      return;
    }

    setState(() {
      _saving = true;
      _feedback = null;
    });

    final followUpCount = marked.where((m) {
      if (_rosterStatus[m.id] != 'absent') return false;
      final reason = _rosterExcuseCtrls[m.id]?.text.trim() ?? '';
      return reason.isEmpty;
    }).length;

    final ts = DateTime.now().millisecondsSinceEpoch;
    final entries = marked.map((m) {
      final st = _rosterStatus[m.id]!;
      final reason = _rosterExcuseCtrls[m.id]?.text.trim() ?? '';
      return {
        'personId': m.id,
        'status': st,
        'attendeeType': 'member',
        if (st == 'excused' && reason.isNotEmpty) 'absenceReason': reason,
        'clientActionId': '${widget.activity.id}-${m.id}-$ts',
      };
    }).toList();

    try {
      await ref.read(syncOutboxProvider.notifier).submitOrQueue(
        actionType: 'attendance_batch',
        endpointPath: '/activities/attendance',
        payload: {
          'activityId': widget.activity.id,
          'serviceDateLocal': _selectedServiceDate,
          'entries': entries,
        },
      );
      if (mounted) {
        setState(() {
          _saving = false;
          _feedback = followUpCount > 0
              ? 'Roster saved (${entries.length} members). $followUpCount absent member(s) queued for 48h Follow-Up (visit & call within 48 hours).'
              : 'Roster saved (${entries.length} members).';
        });
      }
      widget.onSaved();
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _feedback = 'Could not save roster: $e';
        });
      }
    }
  }

  Future<void> _saveServiceAttendance() async {
    setState(() {
      _saving = true;
      _feedback = null;
      _statsError = null;
    });
    final above12 = int.tryParse(_above12Ctrl.text.trim()) ?? 0;
    final below12 = int.tryParse(_below12Ctrl.text.trim()) ?? 0;
    final totalAtt = int.tryParse(_totalAttCtrl.text.trim()) ?? (above12 + below12);
    final newConverts = int.tryParse(_newConvertCtrl.text.trim()) ?? 0;
    final firstTimers = int.tryParse(_firstTimersCtrl.text.trim()) ?? 0;
    final tithe = double.tryParse(_titheCtrl.text.trim()) ?? 0.0;
    final offering = double.tryParse(_offeringCtrl.text.trim()) ?? 0.0;

    final tid = ref.read(authSessionProvider).activeTenantId ?? 'local-workspace';
    await ref.read(localDatabaseProvider).saveLocalServiceStats(
          tenantId: tid,
          activityId: widget.activity.id,
          serviceDate: _selectedServiceDate,
          attendeesAbove12: above12,
          attendeesBelow12: below12,
          totalAttendance: totalAtt,
          newConverts: newConverts,
          firstTimers: firstTimers,
          titheAmount: tithe,
          offeringAmount: offering,
        );
    await _loadSavedStats();

    try {
      await ref.read(syncOutboxProvider.notifier).submitOrQueue(
        actionType: 'attendance_batch',
        endpointPath: '/activities/attendance',
        payload: {
          'activityId': widget.activity.id,
          'serviceDateLocal': _selectedServiceDate,
          'anonymousHeadcount': totalAtt,
          'attendeesAbove12': above12,
          'attendeesBelow12': below12,
          'newConvertsCount': newConverts,
          'firstTimersCount': firstTimers,
          'titheAmount': tithe,
          'offeringAmount': offering,
          'entries': const [],
        },
      );
      if (mounted) {
        setState(() {
          _saving = false;
          _feedback = 'Service attendance saved.';
        });
      }
      widget.onSaved();
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _feedback = 'Could not save attendance: $e';
        });
      }
    }
  }

  Future<void> _submitReport(String action) async {
    setState(() {
      _saving = true;
      _feedback = null;
    });
    try {
      await ref.read(syncOutboxProvider.notifier).submitOrQueue(
        actionType: action == 'save_draft'
            ? 'save_service_report_draft'
            : 'submit_service_report_section',
        endpointPath: '/activities/${widget.activity.id}/sunday-report',
        payload: {
          'action': action,
          'anonymousHeadcount': int.tryParse(_reportHeadcountCtrl.text.trim()) ?? 0,
          'serviceNotes': _reportNotesCtrl.text.trim(),
        },
      );
      if (mounted) {
        setState(() {
          _saving = false;
          _feedback = action == 'save_draft'
              ? 'Report draft saved.'
              : 'Activity report submitted.';
        });
      }
      widget.onSaved();
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _feedback = 'Failed: $e';
        });
      }
    }
  }

  Future<void> _saveScheduleAction(String action, Map<String, dynamic> body) async {
    setState(() {
      _saving = true;
      _feedback = null;
    });
    try {
      await ref.read(syncOutboxProvider.notifier).submitOrQueue(
        actionType: 'activity_schedule_update',
        endpointPath: '/activities/${widget.activity.id}/schedule',
        payload: {'action': action, ...body},
      );
      if (mounted) {
        setState(() {
          _saving = false;
          _feedback = 'Saved ($action).';
        });
      }
      widget.onSaved();
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _feedback = 'Failed: $e';
        });
      }
    }
  }

  Future<void> _finalizeRegister() async {
    setState(() {
      _saving = true;
      _feedback = null;
    });
    try {
      final tid = ref.read(authSessionProvider).activeTenantId;
      await ref.read(apiClientProvider).postJson(
        '/activities/finalize',
        tenantId: tid,
        body: {'activityId': widget.activity.id},
      );
      if (mounted) {
        setState(() {
          _saving = false;
          _feedback = 'Register finalized.';
        });
      }
      widget.onSaved();
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _feedback = 'Failed: $e';
        });
      }
    }
  }

  Future<void> _reconcileOnline() async {
    setState(() {
      _saving = true;
      _feedback = null;
    });
    try {
      final tid = ref.read(authSessionProvider).activeTenantId;
      await ref.read(apiClientProvider).postJson(
        '/activities/${widget.activity.id}/reconcile-online',
        tenantId: tid,
        body: const {},
      );
      await _loadDetail();
      if (mounted) {
        setState(() {
          _saving = false;
          _feedback = 'Online participants reconciled.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _feedback = 'Failed: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.activity;
    final onlineSummary = _detail?['onlineSummary'] as Map<String, dynamic>?;
    final summary = _detail?['summary'] as Map<String, dynamic>?;
    final isOnline = a.mode != 'in_person';

    final tabs = <(int, String, IconData, Color?)>[
      (0, 'Record Service Stats', LucideIcons.checkCircle, null),
      (10, 'Member Roster', LucideIcons.users, null),
      (1, 'Activity Report', LucideIcons.fileBarChart, null),
      (2, 'Edit Schedule', LucideIcons.pencil, null),
      (3, 'Record Actual Times', LucideIcons.clock, null),
      if (isOnline) (4, 'Join Online Meeting', LucideIcons.video, null),
      if (isOnline)
        (
          5,
          'Reconcile Online (${onlineSummary?['distinctMatchedPeople'] ?? 0})',
          LucideIcons.refreshCw,
          null,
        ),
      (6, 'Meeting Summary', LucideIcons.barChart2, null),
      (7, 'Finalize Register', LucideIcons.checkCheck, const Color(0xFF60A5FA)),
      (8, 'Mark Not Held', LucideIcons.alertTriangle, DesignTokens.warning),
      (9, 'Cancel Activity', LucideIcons.xCircle, DesignTokens.danger),
    ];

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 680,
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        child: Builder(
          builder: (context) {
            final isDark = Theme.of(context).brightness == Brightness.dark;
            final modalBg = DesignTokens.surfaceFor(context);
            final modalBorder = DesignTokens.borderFor(context);
            final ink = DesignTokens.ink(context);
            final inkSecondary = DesignTokens.inkMutedFor(context);
            final mutedBg = isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9);

            return Container(
              decoration: BoxDecoration(
                color: modalBg,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: modalBorder),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.55 : 0.16),
                    blurRadius: 32,
                    offset: const Offset(0, 16),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 14, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                a.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  color: ink,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${_formattedServiceDate(a.serviceDateLocal)} · ${a.venueOrRoom ?? a.mode}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: inkSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: Icon(LucideIcons.x, color: inkSecondary),
                        ),
                      ],
                    ),
                  ),

                  // Action Tab Strip
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: MotionTokens.carouselPhysics,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        for (final t in tabs) ...[
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(999),
                              onTap: () => setState(() {
                                _tabIndex = t.$1;
                                _feedback = null;
                              }),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                                decoration: BoxDecoration(
                                  color: _tabIndex == t.$1
                                      ? DesignTokens.primary
                                      : mutedBg,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: _tabIndex == t.$1
                                        ? DesignTokens.primary
                                        : modalBorder,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      t.$3,
                                      size: 14,
                                      color: _tabIndex == t.$1
                                          ? Colors.white
                                          : (t.$4 ?? inkSecondary),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      t.$2,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: _tabIndex == t.$1
                                            ? Colors.white
                                            : (t.$4 ?? ink),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Divider(height: 1, color: modalBorder),

                  // Scrollable Tab Form Body
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_feedback != null) ...[
                            Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFF10B981).withValues(alpha: isDark ? 0.16 : 0.12),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: const Color(0xFF10B981).withValues(alpha: 0.45),
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Padding(
                                    padding: EdgeInsets.only(top: 1),
                                    child: Icon(
                                      LucideIcons.database,
                                      size: 15,
                                      color: Color(0xFF10B981),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _feedback!,
                                      style: TextStyle(fontSize: 12.5, color: ink),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          if (_tabIndex == 0) ...[
                            if (_statsError != null) ...[
                              TypedErrorBanner(error: _statsError!),
                              const SizedBox(height: 12),
                            ],
                            // Service Date Picker + Upload Excel / CSV row
                            Row(
                              children: [
                                Expanded(
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(10),
                                    onTap: _pickServiceDate,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                      decoration: BoxDecoration(
                                        color: DesignTokens.primary.withValues(alpha: isDark ? 0.16 : 0.08),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: DesignTokens.primary.withValues(alpha: 0.35),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(LucideIcons.calendar, size: 16, color: DesignTokens.primary),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              _formattedServiceDate(_selectedServiceDate),
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w700,
                                                color: ink,
                                              ),
                                            ),
                                          ),
                                          const Text(
                                            'Pick Date',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                              color: DesignTokens.primary,
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          const Icon(LucideIcons.chevronDown, size: 15, color: DesignTokens.primary),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                OutlinedButton.icon(
                                  onPressed: _saving ? null : _importStatsSpreadsheet,
                                  icon: const Icon(LucideIcons.fileSpreadsheet, size: 16),
                                  label: const Text('Upload Excel/CSV'),
                                ),
                              ],
                            ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _above12Ctrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Attendees Above 12yrs',
                                  hintText: '0',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _below12Ctrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Attendees Below',
                                  hintText: '0',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _totalAttCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Total attendance',
                            hintText: 'Auto-calculated or enter total',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _newConvertCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'New convert',
                                  hintText: '0',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _firstTimersCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'First timers',
                                  hintText: '0',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _titheCtrl,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                decoration: const InputDecoration(
                                  labelText: 'Tithe',
                                  prefixText: 'Ghc ',
                                  hintText: '0.00',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _offeringCtrl,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                decoration: const InputDecoration(
                                  labelText: 'Offering (Ghc)',
                                  prefixText: 'Ghc ',
                                  hintText: '24.40',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Align(
                          alignment: Alignment.centerRight,
                          child: FilledButton.icon(
                            onPressed: _saving ? null : _saveServiceAttendance,
                            icon: const Icon(LucideIcons.check, size: 15),
                            label: Text(_saving ? 'Saving...' : 'Save Service Stats'),
                          ),
                        ),
                        if (_savedStats.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: mutedBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: modalBorder),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(
                                      LucideIcons.database,
                                      size: 14,
                                      color: DesignTokens.primary,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Saved in Database (${_savedStats.length})',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: ink,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                for (final r in _savedStats.take(5))
                                  InkWell(
                                    onTap: () => _applyStatsRecordToForm(r),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 4),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              '${r.serviceDate} · Total ${r.totalAttendance} · Tithe Ghc ${r.titheAmount.toStringAsFixed(2)} · Offering Ghc ${r.offeringAmount.toStringAsFixed(2)}',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                color: inkSecondary,
                                              ),
                                            ),
                                          ),
                                          const Icon(
                                            LucideIcons.pencil,
                                            size: 12,
                                            color: DesignTokens.primary,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ] else if (_tabIndex == 10) ...[
                        // Dedicated Member Roster tab (Present / Absent / Excused + 48h Follow-Up)
                        TextField(
                          controller: _rosterSearchCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            hintText: 'Search member by name...',
                            prefixIcon: Icon(LucideIcons.search, size: 16),
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (_loading)
                          const Center(child: CircularProgressIndicator())
                        else ...[
                          for (final m in _rosterMembers.where((x) {
                            final q = _rosterSearchCtrl.text.trim().toLowerCase();
                            return q.isEmpty || x.name.toLowerCase().contains(q);
                          })) ...[
                            Builder(
                              builder: (context) {
                                final st = _rosterStatus[m.id];
                                final excuseCtrl = _rosterExcuseCtrls.putIfAbsent(
                                  m.id,
                                  () => TextEditingController(),
                                );
                                final isFollowUp =
                                    st == 'absent' && excuseCtrl.text.trim().isEmpty;
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.04),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isFollowUp
                                          ? DesignTokens.warning.withValues(alpha: 0.55)
                                          : Colors.white.withValues(alpha: 0.08),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        alignment: WrapAlignment.spaceBetween,
                                        crossAxisAlignment: WrapCrossAlignment.center,
                                        children: [
                                          Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                m.name,
                                                style: const TextStyle(
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: Colors.white,
                                                ),
                                              ),
                                              if (m.phone != null && m.phone!.isNotEmpty)
                                                Text(
                                                  m.phone!,
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    color: DesignTokens.inkSecondary,
                                                  ),
                                                ),
                                            ],
                                          ),
                                          Wrap(
                                            spacing: 6,
                                            children: [
                                              for (final opt in const [
                                                ('present', 'Present', DesignTokens.success),
                                                ('absent', 'Absent', DesignTokens.danger),
                                                ('excused', 'Excused', DesignTokens.warning),
                                              ])
                                                ChoiceChip(
                                                  visualDensity: VisualDensity.compact,
                                                  label: Text(
                                                    opt.$2,
                                                    style: TextStyle(
                                                      fontSize: 11.5,
                                                      fontWeight: FontWeight.w700,
                                                      color: st == opt.$1
                                                          ? Colors.white
                                                          : opt.$3,
                                                    ),
                                                  ),
                                                  selected: st == opt.$1,
                                                  selectedColor: opt.$3.withValues(alpha: 0.85),
                                                  onSelected: (_) => setState(() {
                                                    _rosterStatus[m.id] = opt.$1;
                                                    _feedback = null;
                                                  }),
                                                ),
                                            ],
                                          ),
                                        ],
                                      ),
                                      if (st == 'excused') ...[
                                        const SizedBox(height: 8),
                                        TextField(
                                          controller: excuseCtrl,
                                          onChanged: (_) => setState(() {}),
                                          decoration: const InputDecoration(
                                            labelText: 'Excuse Reason (required)',
                                            hintText: 'Why they could not attend (e.g. travelling, unwell)',
                                            border: OutlineInputBorder(),
                                            isDense: true,
                                          ),
                                        ),
                                      ] else if (isFollowUp) ...[
                                        const SizedBox(height: 6),
                                        const Row(
                                          children: [
                                            Icon(
                                              LucideIcons.bellRing,
                                              size: 13,
                                              color: DesignTokens.warning,
                                            ),
                                            SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                'Added to 48h Follow-Up List · Visit & call within 48 hours',
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: DesignTokens.warning,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ],
                                  ),
                                );
                              },
                            ),
                          ],
                          // Live 48h Follow-Up List for unexcused absent members
                          if (_rosterMembers.any((m) =>
                              _rosterStatus[m.id] == 'absent' &&
                              (_rosterExcuseCtrls[m.id]?.text.trim().isEmpty ?? true))) ...[
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: DesignTokens.warning.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: DesignTokens.warning.withValues(alpha: 0.45),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Row(
                                    children: [
                                      Icon(
                                        LucideIcons.phoneCall,
                                        size: 15,
                                        color: DesignTokens.warning,
                                      ),
                                      SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          '48h Follow-Up List (Visit & Call within 48 hours)',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  for (final fu in _rosterMembers.where((m) =>
                                      _rosterStatus[m.id] == 'absent' &&
                                      (_rosterExcuseCtrls[m.id]?.text.trim().isEmpty ?? true)))
                                    Padding(
                                      padding: const EdgeInsets.only(top: 3),
                                      child: Text(
                                        '• ${fu.name}${fu.phone != null ? ' (${fu.phone})' : ''} — Visit & call within 48h',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: DesignTokens.inkSecondary,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          Align(
                            alignment: Alignment.centerRight,
                            child: FilledButton.icon(
                              onPressed: _saving ? null : _saveMemberRoster,
                              icon: const Icon(LucideIcons.check, size: 15),
                              label: Text(_saving ? 'Saving...' : 'Save Member Roster'),
                            ),
                          ),
                        ],
                      ] else if (_tabIndex == 1) ...[
                        TextField(
                          controller: _reportHeadcountCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Headcount',
                            hintText: 'Enter total headcount',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _reportNotesCtrl,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            labelText: 'Service Notes',
                            hintText: 'Key highlights, sermon notes, or follow-ups...',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          children: [
                            OutlinedButton(
                              onPressed: _saving ? null : () => _submitReport('save_draft'),
                              child: const Text('Save Draft'),
                            ),
                            FilledButton(
                              onPressed: _saving ? null : () => _submitReport('submit'),
                              child: Text(_saving ? 'Submitting...' : 'Submit Activity Report'),
                            ),
                          ],
                        ),
                      ] else if (_tabIndex == 2) ...[
                        TextField(
                          controller: _schedTitleCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Activity Title',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _schedDateCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Service Date (YYYY-MM-DD)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _schedStartCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Start Time',
                                  hintText: '09:00',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _schedEndCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Closing Time',
                                  hintText: '11:30',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _schedVenueCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Venue / Room',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: _saving
                              ? null
                              : () => _saveScheduleAction('update_schedule', {
                                    'title': _schedTitleCtrl.text.trim(),
                                    'serviceDateLocal': _schedDateCtrl.text.trim(),
                                    'startTimeLocal': _schedStartCtrl.text.trim(),
                                    'endTimeLocal': _schedEndCtrl.text.trim(),
                                    'venueOrRoom': _schedVenueCtrl.text.trim(),
                                  }),
                          child: Text(_saving ? 'Saving...' : 'Save Schedule'),
                        ),
                      ] else if (_tabIndex == 3) ...[
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _actualStartCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Actual Start Time',
                                  hintText: '09:05',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _actualEndCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Actual End Time',
                                  hintText: '11:40',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: _saving
                              ? null
                              : () => _saveScheduleAction('record_actual_times', {
                                    'actualStartTime': _actualStartCtrl.text.trim(),
                                    'actualEndTime': _actualEndCtrl.text.trim(),
                                  }),
                          child: Text(_saving ? 'Saving...' : 'Save Actual Times'),
                        ),
                      ] else if (_tabIndex == 4) ...[
                        const Text(
                          'Join the live online meeting lobby for this activity.',
                          style: TextStyle(fontSize: 13, color: DesignTokens.inkSecondary),
                        ),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed: () {
                            Navigator.of(context).pop();
                            context.push('/meetings/${a.id}/lobby');
                          },
                          icon: const Icon(LucideIcons.video, size: 16),
                          label: const Text('Join Online Meeting'),
                        ),
                      ] else if (_tabIndex == 5) ...[
                        Text(
                          'Matched online participants: ${onlineSummary?['distinctMatchedPeople'] ?? 0}',
                          style: const TextStyle(fontSize: 13, color: Colors.white),
                        ),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed: _saving ? null : _reconcileOnline,
                          icon: const Icon(LucideIcons.refreshCw, size: 15),
                          label: Text(_saving ? 'Reconciling...' : 'Reconcile Online Attendance'),
                        ),
                      ] else if (_tabIndex == 6) ...[
                        if (_loading)
                          const Center(child: CircularProgressIndicator())
                        else
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              Chip(label: Text('Present: ${summary?['presentCount'] ?? 0}')),
                              Chip(label: Text('Absent: ${summary?['absentCount'] ?? 0}')),
                              Chip(label: Text('Excused: ${summary?['excusedCount'] ?? 0}')),
                            ],
                          ),
                        const SizedBox(height: 14),
                        OutlinedButton(
                          onPressed: () {
                            Navigator.of(context).pop();
                            context.push('/meetings/${a.id}/summary');
                          },
                          child: const Text('Open Meeting Summary'),
                        ),
                      ] else if (_tabIndex == 7) ...[
                        const Text(
                          'Finalize the attendance register to lock attendance counts for reporting.',
                          style: TextStyle(fontSize: 13, color: DesignTokens.inkSecondary),
                        ),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed: _saving ? null : _finalizeRegister,
                          icon: const Icon(LucideIcons.checkCheck, size: 16),
                          label: Text(_saving ? 'Finalizing...' : 'Finalize Register'),
                        ),
                      ] else if (_tabIndex == 8) ...[
                        TextField(
                          controller: _reasonCtrl,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            labelText: 'Reason Not Held',
                            hintText: 'e.g. Public holiday or combined branch service',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 14),
                        FilledButton(
                          style: FilledButton.styleFrom(backgroundColor: DesignTokens.warning),
                          onPressed: _saving
                              ? null
                              : () => _saveScheduleAction('mark_not_held', {
                                    'reason': _reasonCtrl.text.trim(),
                                  }),
                          child: Text(_saving ? 'Saving...' : 'Confirm Mark Not Held'),
                        ),
                      ] else ...[
                        TextField(
                          controller: _reasonCtrl,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            labelText: 'Cancellation Reason',
                            hintText: 'Provide reason for cancelling this activity',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 14),
                        FilledButton(
                          style: FilledButton.styleFrom(backgroundColor: DesignTokens.danger),
                          onPressed: _saving
                              ? null
                              : () => _saveScheduleAction('cancel', {
                                    'reason': _reasonCtrl.text.trim(),
                                  }),
                          child: Text(_saving ? 'Cancelling...' : 'Confirm Cancel Activity'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
          },
        ),
      ),
    );
  }
}

class _NewActivityFlyoutCard extends ConsumerStatefulWidget {
  final VoidCallback onCreated;

  const _NewActivityFlyoutCard({required this.onCreated});

  @override
  ConsumerState<_NewActivityFlyoutCard> createState() =>
      _NewActivityFlyoutCardState();
}

class _NewActivityFlyoutCardState
    extends ConsumerState<_NewActivityFlyoutCard> {
  final _titleCtrl = TextEditingController();
  final _venueCtrl = TextEditingController();
  String _activityType = 'sunday_service';
  String _mode = 'in_person';
  String _recurrence = 'none';
  late String _serviceDate = DateTime.now().toIso8601String().split('T').first;
  String _startTime = '09:00';
  String _closingTime = '11:30';
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _venueCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final init = DateTime.tryParse(_serviceDate) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: init,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null && mounted) {
      setState(() {
        _serviceDate =
            '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
      });
    }
  }

  Future<void> _pickTime({required bool isStart}) async {
    final current = isStart ? _startTime : _closingTime;
    final parts = current.split(':');
    final init = TimeOfDay(
      hour: parts.length == 2 ? (int.tryParse(parts[0]) ?? 9) : 9,
      minute: parts.length == 2 ? (int.tryParse(parts[1]) ?? 0) : 0,
    );
    final picked = await showTimePicker(context: context, initialTime: init);
    if (picked != null && mounted) {
      final hh = picked.hour.toString().padLeft(2, '0');
      final mm = picked.minute.toString().padLeft(2, '0');
      setState(() {
        if (isStart) {
          _startTime = '$hh:$mm';
        } else {
          _closingTime = '$hh:$mm';
        }
      });
    }
  }

  Future<void> _submit() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'Please enter an activity title.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final session = ref.read(authSessionProvider);
      final branchId = session.selectedBranchId ??
          session.tenantContext?.branches.firstOrNull?.id;
      await ref.read(syncOutboxProvider.notifier).submitOrQueue(
        actionType: 'create_activity',
        endpointPath: '/activities',
        payload: {
          'branchId': ?branchId,
          'title': title,
          'venueOrRoom': _venueCtrl.text.trim().isEmpty ? null : _venueCtrl.text.trim(),
          'activityType': _activityType,
          'mode': _mode,
          'serviceDate': _serviceDate,
          'startTime': _startTime,
          'closingTime': _closingTime,
          'recurrencePattern': _recurrence,
          'recurrenceCount': 1,
          'scheduleStatus': 'scheduled',
        },
      );
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Created "$title"')),
        );
      }
      widget.onCreated();
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Could not create activity: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 460,
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF141824),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.65),
                blurRadius: 32,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: DesignTokens.primary.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(LucideIcons.calendarPlus, size: 17, color: DesignTokens.primary),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'New Activity',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(LucideIcons.x, size: 18, color: DesignTokens.inkSecondary),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (_error != null) ...[
                  TypedErrorBanner(
                    error: _error!,
                    onRetry: _submit,
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: _titleCtrl,
                  autofocus: true,
                  onChanged: (_) => setState(() => _error = null),
                  decoration: InputDecoration(
                    labelText: 'Activity Title *',
                    hintText: 'e.g. Sunday Worship Service',
                    border: const OutlineInputBorder(),
                    isDense: true,
                    errorText: _titleCtrl.text.isNotEmpty && _titleCtrl.text.trim().length < 2
                        ? 'Enter at least 2 characters'
                        : null,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Activity Type',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: DesignTokens.inkSecondary),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final item in const [
                      ('sunday_service', 'Sunday Service'),
                      ('midweek_service', 'Midweek Service'),
                      ('prayer_meeting', 'Prayer Meeting'),
                      ('cell_group', 'Cell / Group'),
                      ('outreach', 'Outreach'),
                      ('other', 'Other'),
                    ])
                      ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(item.$2, style: const TextStyle(fontSize: 11.5)),
                        selected: _activityType == item.$1,
                        onSelected: (_) => setState(() => _activityType = item.$1),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final m in const [
                      ('in_person', 'In-Person'),
                      ('online', 'Online'),
                      ('hybrid', 'Hybrid'),
                    ])
                      ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(m.$2, style: const TextStyle(fontSize: 11.5)),
                        selected: _mode == m.$1,
                        onSelected: (_) => setState(() => _mode = m.$1),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: _pickDate,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: DesignTokens.border),
                    ),
                    child: Row(
                      children: [
                        const Icon(LucideIcons.calendar, size: 15, color: DesignTokens.inkSecondary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Date: $_serviceDate',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                          ),
                        ),
                        const Icon(LucideIcons.chevronDown, size: 15, color: DesignTokens.inkSecondary),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => _pickTime(isStart: true),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: DesignTokens.border),
                          ),
                          child: Row(
                            children: [
                              const Icon(LucideIcons.clock, size: 14, color: DesignTokens.inkSecondary),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'Start: $_startTime',
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12.5, color: Colors.white),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => _pickTime(isStart: false),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: DesignTokens.border),
                          ),
                          child: Row(
                            children: [
                              const Icon(LucideIcons.clock, size: 14, color: DesignTokens.inkSecondary),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'End: $_closingTime',
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12.5, color: Colors.white),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _venueCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Venue / Room (optional)',
                    hintText: 'e.g. Main Auditorium',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final r in const [
                      ('none', 'One-time'),
                      ('weekly', 'Weekly'),
                      ('monthly', 'Monthly'),
                    ])
                      ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(r.$2, style: const TextStyle(fontSize: 11.5)),
                        selected: _recurrence == r.$1,
                        onSelected: (_) => setState(() => _recurrence = r.$1),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: (_saving || _titleCtrl.text.trim().length < 2)
                          ? null
                          : _submit,
                      icon: _saving
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(LucideIcons.check, size: 15),
                      label: Text(_saving ? 'Saving to database...' : 'Create Activity'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
