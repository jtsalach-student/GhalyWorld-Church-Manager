import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/models/oversight_models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/api_client.dart';
import '../../core/services/file_export_helper.dart';
import '../../core/theme/design_tokens.dart';
import '../../shared/widgets/common_widgets.dart';
import '../../shared/widgets/skeletons.dart';
import '../../shared/widgets/spatial_widgets.dart';
import '../activities/activities_screens.dart';

/// O01: Scoped Church-Wide / Branch / Group Participation, Attendance Matrix & Staff Oversight
class ParticipationOversightScreen extends ConsumerStatefulWidget {
  final String? initialGroupId;
  final String? initialBranchId;
  final int initialTabIndex;

  const ParticipationOversightScreen({
    super.key,
    this.initialGroupId,
    this.initialBranchId,
    this.initialTabIndex = 0,
  });

  @override
  ConsumerState<ParticipationOversightScreen> createState() =>
      _ParticipationOversightScreenState();
}

class _ParticipationOversightScreenState
    extends ConsumerState<ParticipationOversightScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  final _searchCtrl = TextEditingController();
  final _staffSearchCtrl = TextEditingController();
  final _matrixSearchCtrl = TextEditingController();
  String _staffRoleFilter = 'all'; // all | branch_pastor | group_leader | overdue
  String _staffSortBy = 'care'; // care | led | reports | brought
  bool _staffSortAsc = false;
  String _matrixStatusFilter = 'all'; // all | present | absent | excused
  bool _showAllMatrixRows = false;

  bool _loading = true;
  bool _exporting = false;
  String? _error;
  String? _exportMessage;
  ParticipationOversightData? _data;

  int _periodDays = 30;
  DateTime? _customStart;
  DateTime? _customEnd;
  String? _branchId;
  String? _groupId;
  String? _activityType;
  String? _leaderUid;
  String? _personId;
  String _statusFilter = 'all';

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(
      length: 4,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 3),
    );
    _branchId = widget.initialBranchId;
    _groupId = widget.initialGroupId;
    Future.microtask(_load);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _searchCtrl.dispose();
    _staffSearchCtrl.dispose();
    _matrixSearchCtrl.dispose();
    super.dispose();
  }

  (String, String) _effectiveDateRange() {
    final now = DateTime.now().toUtc();
    final end = (_customEnd ?? now).toUtc();
    final start = (_customStart ?? end.subtract(Duration(days: _periodDays))).toUtc();
    return (start.toIso8601String(), end.toIso8601String());
  }

  Map<String, String> _buildQueryParams() {
    final (startIso, endIso) = _effectiveDateRange();
    final q = <String, String>{
      'periodStart': startIso,
      'periodEnd': endIso,
      if (_branchId != null && _branchId!.isNotEmpty) 'branchId': _branchId!,
      if (_groupId != null && _groupId!.isNotEmpty) 'groupId': _groupId!,
      if (_activityType != null && _activityType!.isNotEmpty)
        'activityType': _activityType!,
      if (_leaderUid != null && _leaderUid!.isNotEmpty) 'leaderUid': _leaderUid!,
      if (_personId != null && _personId!.isNotEmpty) 'personId': _personId!,
      if (_statusFilter != 'all') 'statusFilter': _statusFilter,
      if (_searchCtrl.text.trim().isNotEmpty) 'search': _searchCtrl.text.trim(),
    };
    return q;
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    final tid = ref.read(authSessionProvider).activeTenantId;
    if (tid == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Sign in to an active church workspace to view oversight.';
        });
      }
      return;
    }

    try {
      final res = await ref.read(apiClientProvider).getJson(
            '/oversight/participation',
            tenantId: tid,
            query: _buildQueryParams(),
          );
      if (mounted) {
        setState(() {
          _data = ParticipationOversightData.fromJson(res);
          _loading = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 3),
      lastDate: DateTime(now.year + 1),
      initialDateRange: DateTimeRange(
        start: _customStart ?? now.subtract(Duration(days: _periodDays)),
        end: _customEnd ?? now,
      ),
    );
    if (range == null || !mounted) return;
    setState(() {
      _customStart = DateTime.utc(
        range.start.year,
        range.start.month,
        range.start.day,
      );
      _customEnd = DateTime.utc(
        range.end.year,
        range.end.month,
        range.end.day,
        23,
        59,
        59,
      );
    });
    await _load();
  }

  Future<void> _export(String format) async {
    setState(() {
      _exporting = true;
      _exportMessage = null;
    });

    try {
      final tid = ref.read(authSessionProvider).activeTenantId;
      final q = _buildQueryParams();
      final res = await ref.read(apiClientProvider).postJson(
            '/oversight/participation/export',
            tenantId: tid,
            body: {
              'format': format,
              'section': 'full',
              ...q,
            },
          );
      final b64 = res['contentBase64'] as String? ?? '';
      final fileName = res['fileName'] as String? ?? 'participation-oversight.$format';
      final mimeType = res['mimeType'] as String? ?? 'application/octet-stream';
      if (b64.isEmpty) {
        if (mounted) {
          setState(() {
            _exportMessage = 'Export job created (${res['status'] ?? 'completed'}) with no payload.';
            _exporting = false;
          });
        }
        return;
      }
      final saved = await saveBase64ExportFile(
        base64Content: b64,
        fileName: fileName,
        mimeType: mimeType,
      );
      if (mounted) {
        setState(() {
          _exportMessage = saved.userMessage;
          _exporting = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _exportMessage = 'Export failed: $e';
          _exporting = false;
        });
      }
    }
  }

  String _scopeTitle(String scopeMode) {
    switch (scopeMode) {
      case 'church_wide':
        return 'Church-Wide Oversight';
      case 'branch_scoped':
        return 'Branch-Scoped Oversight';
      case 'group_leader':
        return 'Leader Group Oversight';
      default:
        return 'Participation Oversight';
    }
  }

  void _showRateBreakdownSheet(ParticipationOversightData d) {
    final t = d.summaryTotals;
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(DesignTokens.space16),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Attendance Formula & Denominator Disclosure', style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(
                'Rate: ${t.confirmedAttendanceRatePercent?.toStringAsFixed(1) ?? 'N/A'}%',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
              ),
              const SizedBox(height: 6),
              Text(
                'Formula: Identified Present (${t.identifiedPresentTotal}) / '
                '(Present ${t.identifiedPresentTotal} + Confirmed Absent ${t.confirmedAbsentTotal} + Excused ${t.excusedTotal})',
              ),
              const SizedBox(height: 8),
              Text(
                '• Excluded from denominator: ${t.cancelledCount} cancelled and ${t.notHeldCount} not-held activities.',
              ),
              Text(
                '• Pending unknown marks (not counted as absent): ${t.unknownMarksTotal}.',
              ),
              Text(
                '• Guests attending: ${t.guestAttendanceTotal} · Supplemental anonymous headcount: ${t.anonymousHeadcountTotal}.',
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  void _showBroughtDrilldownSheet(OversightStaffRowItem staff) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(DesignTokens.space16),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'People Brought by ${staff.displayName} (${staff.peopleBroughtAttendedCount})',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              const Text(
                'Counted only when an invited member or guest actually attended.',
                style: TextStyle(fontSize: 12, color: DesignTokens.inkSecondary),
              ),
              const SizedBox(height: 10),
              if (staff.peopleBroughtDetails.isEmpty)
                const Text('No verified invited attendees recorded in this filter period.')
              else
                ...staff.peopleBroughtDetails.map(
                  (bp) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(LucideIcons.userCheck, color: DesignTokens.success),
                    title: Text(bp.inviteeName, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('${bp.activityTitle} · ${bp.dateLocal ?? ''} · ${bp.attendeeType}'),
                    trailing: const Icon(LucideIcons.chevronRight, size: 16),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      context.push('/people/${bp.inviteePersonId}');
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFiltersCard(ParticipationOversightData? data) {
    final branches = data?.filterBranches ?? const [];
    final groups = data?.filterGroups ?? const [];
    final leaders = data?.filterLeaders ?? const [];
    final people = data?.filterPeople ?? const [];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(DesignTokens.space12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final days in const [7, 30, 90, 180])
                  ChoiceChip(
                    label: Text('${days}d'),
                    selected: _customStart == null && _periodDays == days,
                    onSelected: (_) {
                      setState(() {
                        _customStart = null;
                        _customEnd = null;
                        _periodDays = days;
                      });
                      _load();
                    },
                  ),
                OutlinedButton.icon(
                  onPressed: _pickCustomRange,
                  icon: const Icon(LucideIcons.calendar, size: 14),
                  label: Text(_customStart != null ? 'Custom Range' : 'Dates'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                labelText: 'Search activity, member, venue, or group',
                prefixIcon: const Icon(LucideIcons.search, size: 16),
                suffixIcon: _searchCtrl.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(LucideIcons.x, size: 16),
                        onPressed: () {
                          _searchCtrl.clear();
                          _load();
                        },
                      ),
              ),
              onSubmitted: (_) => _load(),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (branches.isNotEmpty)
                  SizedBox(
                    width: 190,
                    child: DropdownButtonFormField<String?>(
                      key: ValueKey('ob-${_branchId ?? "all"}-${branches.length}'),
                      initialValue: branches.any((b) => b['id'] == _branchId) ? _branchId : null,
                      decoration: const InputDecoration(labelText: 'Branch', isDense: true),
                      isExpanded: true,
                      items: [
                        const DropdownMenuItem<String?>(value: null, child: Text('All Permitted Branches')),
                        ...branches.map(
                          (b) => DropdownMenuItem<String?>(
                            value: b['id']?.toString(),
                            child: Text(b['name']?.toString() ?? 'Branch'),
                          ),
                        ),
                      ],
                      onChanged: (v) {
                        setState(() => _branchId = v);
                        _load();
                      },
                    ),
                  ),
                if (groups.isNotEmpty)
                  SizedBox(
                    width: 190,
                    child: DropdownButtonFormField<String?>(
                      key: ValueKey('og-${_groupId ?? "all"}-${groups.length}'),
                      initialValue: groups.any((g) => g['id'] == _groupId) ? _groupId : null,
                      decoration: const InputDecoration(labelText: 'Group', isDense: true),
                      isExpanded: true,
                      items: [
                        const DropdownMenuItem<String?>(value: null, child: Text('All Groups')),
                        ...groups.map(
                          (g) => DropdownMenuItem<String?>(
                            value: g['id']?.toString(),
                            child: Text(g['name']?.toString() ?? 'Group'),
                          ),
                        ),
                      ],
                      onChanged: (v) {
                        setState(() => _groupId = v);
                        _load();
                      },
                    ),
                  ),
                SizedBox(
                  width: 190,
                  child: DropdownButtonFormField<String?>(
                    key: ValueKey('ot-${_activityType ?? "all"}'),
                    initialValue: _activityType,
                    decoration: const InputDecoration(labelText: 'Activity Type', isDense: true),
                    isExpanded: true,
                    items: [
                      const DropdownMenuItem<String?>(value: null, child: Text('All Activity Types')),
                      ...kActivityTypeLabels.entries.map(
                        (e) => DropdownMenuItem<String?>(value: e.key, child: Text(e.value)),
                      ),
                    ],
                    onChanged: (v) {
                      setState(() => _activityType = v);
                      _load();
                    },
                  ),
                ),
                if (leaders.isNotEmpty)
                  SizedBox(
                    width: 190,
                    child: DropdownButtonFormField<String?>(
                      key: ValueKey('ol-${_leaderUid ?? "all"}-${leaders.length}'),
                      initialValue: leaders.any((l) => l['uid'] == _leaderUid) ? _leaderUid : null,
                      decoration: const InputDecoration(labelText: 'Leader / Staff', isDense: true),
                      isExpanded: true,
                      items: [
                        const DropdownMenuItem<String?>(value: null, child: Text('All Leaders')),
                        ...leaders.map(
                          (l) => DropdownMenuItem<String?>(
                            value: l['uid']?.toString(),
                            child: Text(l['displayName']?.toString() ?? 'Leader'),
                          ),
                        ),
                      ],
                      onChanged: (v) {
                        setState(() => _leaderUid = v);
                        _load();
                      },
                    ),
                  ),
                if (people.isNotEmpty)
                  SizedBox(
                    width: 190,
                    child: DropdownButtonFormField<String?>(
                      key: ValueKey('op-${_personId ?? "all"}-${people.length}'),
                      initialValue: people.any((p) => p['id'] == _personId) ? _personId : null,
                      decoration: const InputDecoration(labelText: 'Person', isDense: true),
                      isExpanded: true,
                      items: [
                        const DropdownMenuItem<String?>(value: null, child: Text('All People')),
                        ...people.take(60).map(
                              (p) => DropdownMenuItem<String?>(
                                value: p['id']?.toString(),
                                child: Text(p['fullName']?.toString() ?? 'Member'),
                              ),
                            ),
                      ],
                      onChanged: (v) {
                        setState(() => _personId = v);
                        _load();
                      },
                    ),
                  ),
                SizedBox(
                  width: 170,
                  child: DropdownButtonFormField<String>(
                    key: ValueKey('os-$_statusFilter'),
                    initialValue: _statusFilter,
                    decoration: const InputDecoration(labelText: 'Status Filter', isDense: true),
                    isExpanded: true,
                    items: const [
                      DropdownMenuItem(value: 'all', child: Text('All Statuses')),
                      DropdownMenuItem(value: 'present', child: Text('Present')),
                      DropdownMenuItem(value: 'absent', child: Text('Confirmed Absent')),
                      DropdownMenuItem(value: 'excused', child: Text('Excused')),
                      DropdownMenuItem(value: 'unknown', child: Text('Not Recorded')),
                      DropdownMenuItem(value: 'not_held', child: Text('Not Held Only')),
                      DropdownMenuItem(value: 'cancelled', child: Text('Cancelled Only')),
                    ],
                    onChanged: (v) {
                      setState(() => _statusFilter = v ?? 'all');
                      _load();
                    },
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: _load,
                  icon: const Icon(LucideIcons.filter, size: 15),
                  label: const Text('Apply'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _kpiCard({
    required String label,
    required String value,
    required String subtitle,
    Color? accent,
    VoidCallback? onTap,
  }) {
    return SizedBox(
      width: 170,
      child: SpatialGlassPanel(
        onTap: onTap,
        padding: const EdgeInsets.all(14),
        borderRadius: 20,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(fontSize: 12, color: DesignTokens.inkMutedFor(context)),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: accent ?? DesignTokens.ink(context),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 11, color: DesignTokens.inkMuted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActivitiesTab(ParticipationOversightData d) {
    final items = d.activitySummaries;
    if (items.isEmpty) {
      return const EmptyStateView(
        title: 'No activities match filters',
        subtitle: 'Widen the date range or clear filters above.',
        icon: LucideIcons.calendar,
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(DesignTokens.space16),
      itemCount: items.length,
      itemBuilder: (_, idx) {
        final a = items[idx];
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: InkWell(
            borderRadius: BorderRadius.circular(DesignTokens.radiusCard),
            onTap: () => context.push('/activities/${a.activityId}'),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(a.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                      ReportStatusChip(
                        status: a.status == 'not_held'
                            ? 'not_held'
                            : a.status == 'cancelled'
                                ? 'cancelled'
                                : a.reportOverallStatus,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${activityTypeLabel(a.activityType)} · ${a.branchName} · ${a.serviceDateLocal ?? ''}'
                    '${a.venueOrRoom != null ? ' · ${a.venueOrRoom}' : ''}',
                    style: const TextStyle(fontSize: 12, color: DesignTokens.inkSecondary),
                  ),
                  Text(
                    'Organizer: ${a.organizerName}'
                    '${a.groupNames.isNotEmpty ? ' · Groups: ${a.groupNames.join(', ')}' : ''}',
                    style: const TextStyle(fontSize: 12, color: DesignTokens.inkSecondary),
                  ),
                  const SizedBox(height: 8),
                  if (a.isCancelledOrNotHeld)
                    Text(
                      'Excluded from denominators (${a.status}): ${a.cancellationOrNotHeldReason ?? 'No reason recorded'}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: DesignTokens.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    )
                  else
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        Chip(visualDensity: VisualDensity.compact, label: Text('Present: ${a.presentCount}/${a.expectedCount}')),
                        Chip(visualDensity: VisualDensity.compact, label: Text('Absent: ${a.absentCount}')),
                        Chip(visualDensity: VisualDensity.compact, label: Text('Excused: ${a.excusedCount}')),
                        Chip(visualDensity: VisualDensity.compact, label: Text('Unknown: ${a.unknownCount}')),
                        if (a.guestCount > 0)
                          Chip(visualDensity: VisualDensity.compact, label: Text('Guests: ${a.guestCount}')),
                        if (a.anonymousHeadcount > 0)
                          Chip(visualDensity: VisualDensity.compact, label: Text('Anon: ${a.anonymousHeadcount}')),
                        Chip(
                          visualDensity: VisualDensity.compact,
                          label: Text(a.attendanceFinalized ? 'Finalized' : 'Unfinalized'),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildMatrixTab(ParticipationOversightData d) {
    final cols = d.matrixColumns;
    final allRows = d.memberMatrix;

    if (allRows.isEmpty) {
      return const EmptyStateView(
        title: 'No member records in period',
        subtitle: 'Select a broader date range or group with expected activities.',
        icon: LucideIcons.users,
      );
    }

    final q = _matrixSearchCtrl.text.trim().toLowerCase();
    final filteredRows = allRows.where((m) {
      if (q.isNotEmpty) {
        final matchName = m.fullName.toLowerCase().contains(q);
        final matchBranch = m.branchName.toLowerCase().contains(q);
        final matchStage = m.membershipStage.toLowerCase().contains(q);
        if (!matchName && !matchBranch && !matchStage) return false;
      }
      if (_matrixStatusFilter == 'present') return m.presentCount > 0;
      if (_matrixStatusFilter == 'absent') return m.absentCount > 0;
      if (_matrixStatusFilter == 'excused') return m.excusedCount > 0;
      return true;
    }).toList();

    final visibleRows =
        _showAllMatrixRows ? filteredRows : filteredRows.take(6).toList();
    final activeColIndex = cols.isNotEmpty ? (cols.length ~/ 2) : -1;

    final timelineCard = SpatialGlassPanel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'People Attendance & Absences',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: DesignTokens.ink(context),
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${filteredRows.length} Members · ${cols.length} Held Activities',
                    style: TextStyle(
                      fontSize: 12,
                      color: DesignTokens.inkMutedFor(context),
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: DesignTokens.glassOverlay(context, 0.06),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: DesignTokens.borderFor(context)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(LucideIcons.calendar, size: 13, color: DesignTokens.inkMutedFor(context)),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '${d.periodStart.split('T').first} - ${d.periodEnd.split('T').first}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: DesignTokens.ink(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    initialValue: _matrixStatusFilter,
                    onSelected: (v) => setState(() => _matrixStatusFilter = v),
                    color: DesignTokens.surfaceFor(context),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'all', child: Text('All Members')),
                      PopupMenuItem(value: 'present', child: Text('Has Present')),
                      PopupMenuItem(value: 'excused', child: Text('Has Excused')),
                      PopupMenuItem(value: 'absent', child: Text('Has Absent')),
                    ],
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        color: DesignTokens.glassOverlay(context, 0.06),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: DesignTokens.borderFor(context)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(LucideIcons.slidersHorizontal, size: 13, color: DesignTokens.inkMutedFor(context)),
                          const SizedBox(width: 6),
                          Text(
                            _matrixStatusFilter == 'all'
                                ? 'Filter'
                                : 'Filter: ${_matrixStatusFilter[0].toUpperCase()}${_matrixStatusFilter.substring(1)}',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: DesignTokens.ink(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => setState(() => _showAllMatrixRows = !_showAllMatrixRows),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        color: DesignTokens.glassOverlay(context, 0.06),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: DesignTokens.borderFor(context)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _showAllMatrixRows ? LucideIcons.minimize2 : LucideIcons.arrowUpRight,
                            size: 13,
                            color: DesignTokens.inkMutedFor(context),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            _showAllMatrixRows ? 'Show less' : 'View all',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: DesignTokens.ink(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (visibleRows.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: Text(
                  'No members match the active search or filter.',
                  style: TextStyle(color: DesignTokens.inkMuted),
                ),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final isCompact = constraints.maxWidth < 600;
                final leftColWidth = isCompact ? 150.0 : 210.0;
                const cellWidth = 54.0;
                const cellGap = 6.0;
                final timelineWidth = cols.isEmpty
                    ? 220.0
                    : (cols.length * (cellWidth + cellGap));

                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: (leftColWidth + 16 + timelineWidth)
                        .clamp(constraints.maxWidth, double.infinity),
                    child: Stack(
                      children: [
                        // Dashed vertical indicator line through active date column
                        if (activeColIndex >= 0)
                          Positioned(
                            left: leftColWidth +
                                16 +
                                activeColIndex * (cellWidth + cellGap) +
                                (cellWidth / 2),
                            top: 40,
                            bottom: 0,
                            child: CustomPaint(
                              size: const Size(2, double.infinity),
                              painter: _DashedVerticalLinePainter(
                                color: const Color(0xFF3B82F6).withValues(alpha: 0.65),
                              ),
                            ),
                          ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Header Row: "Members" + Date Pills
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                SizedBox(
                                  width: leftColWidth,
                                  child: const Text(
                                    'Members',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: DesignTokens.inkSecondary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 16),
                                for (var ci = 0; ci < cols.length; ci++) ...[
                                  _TimelineDateHeader(
                                    dateLocal: '${cols[ci]['dateLocal'] ?? ''}',
                                    title: '${cols[ci]['title'] ?? ''}',
                                    width: cellWidth,
                                    isActive: ci == activeColIndex,
                                  ),
                                  if (ci < cols.length - 1) const SizedBox(width: cellGap),
                                ],
                              ],
                            ),
                            const SizedBox(height: 12),
                            // Member Rows
                            for (var ri = 0; ri < visibleRows.length; ri++) ...[
                              _MatrixTimelineMemberRow(
                                row: visibleRows[ri],
                                colCount: cols.length,
                                leftColWidth: leftColWidth,
                                cellWidth: cellWidth,
                                cellGap: cellGap,
                                onPersonTap: () =>
                                    context.push('/people/${visibleRows[ri].personId}'),
                                onCellTap: (activityId) =>
                                    context.push('/activities/$activityId'),
                              ),
                              if (ri < visibleRows.length - 1)
                                const SizedBox(height: 10),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );

    // Bottom Card 1: Upcoming & Recent Activities (matching "Future Events")
    final activitiesCard = SpatialGlassPanel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  'Activities & Services',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: DesignTokens.ink(context),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () => _tabCtrl.animateTo(0),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: DesignTokens.glassOverlay(context, 0.06),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: DesignTokens.borderFor(context)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.arrowUpRight, size: 12, color: DesignTokens.inkMutedFor(context)),
                      const SizedBox(width: 4),
                      Text(
                        'View all',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: DesignTokens.ink(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (d.activitySummaries.isEmpty)
            const Text(
              'No activities recorded in this period.',
              style: TextStyle(fontSize: 12.5, color: DesignTokens.inkMuted),
            )
          else
            for (var i = 0; i < d.activitySummaries.take(3).length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              _ActivityHighlightCard(
                activity: d.activitySummaries[i],
                highlighted: i == 0,
                onTap: () =>
                    context.push('/activities/${d.activitySummaries[i].activityId}'),
              ),
            ],
        ],
      ),
    );

    // Bottom Card 2: Member Engagement 2x2 Grid (matching "Onboarding")
    final onboardingMembers = allRows.take(4).toList();
    final engagementCard = SpatialGlassPanel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  'Member Engagement',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: DesignTokens.ink(context),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () => context.push('/people'),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: DesignTokens.glassOverlay(context, 0.06),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: DesignTokens.borderFor(context)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.arrowUpRight, size: 12, color: DesignTokens.inkMutedFor(context)),
                      const SizedBox(width: 4),
                      Text(
                        'View all',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: DesignTokens.ink(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (var r = 0; r < onboardingMembers.length; r += 2) ...[
            if (r > 0) const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _OnboardingMemberTile(
                    member: onboardingMembers[r],
                    onTap: () =>
                        context.push('/people/${onboardingMembers[r].personId}'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: r + 1 < onboardingMembers.length
                      ? _OnboardingMemberTile(
                          member: onboardingMembers[r + 1],
                          onTap: () => context
                              .push('/people/${onboardingMembers[r + 1].personId}'),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ],
        ],
      ),
    );

    // Bottom Card 3: Attendance Overview Orb & Quick Filter/Actions (matching AI Assistant card)
    final overallRate = d.summaryTotals.confirmedAttendanceRatePercent;
    final assistantCard = SpatialGlassPanel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 6),
          const Center(child: _GlowingAttendanceOrb()),
          const SizedBox(height: 14),
          Text(
            overallRate == null
                ? 'Attendance Overview'
                : '${overallRate.toStringAsFixed(0)}% Attendance Rate',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: DesignTokens.ink(context),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${d.summaryTotals.identifiedPresentTotal} present · ${d.summaryTotals.confirmedAbsentTotal} absent · ${d.summaryTotals.excusedTotal} excused',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: DesignTokens.inkMutedFor(context),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              _QuickActionPill(
                icon: LucideIcons.userPlus,
                label: 'People',
                onTap: () => context.push('/people'),
              ),
              _QuickActionPill(
                icon: LucideIcons.heartHandshake,
                label: 'Care Queue',
                onTap: () => context.push('/care'),
              ),
              _QuickActionPill(
                icon: LucideIcons.calendarCheck,
                label: 'Activities',
                onTap: () => context.push('/activities'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: DesignTokens.glassOverlay(context, 0.04),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: DesignTokens.borderFor(context)),
            ),
            child: Row(
              children: [
                const Icon(LucideIcons.search, size: 15, color: DesignTokens.inkMuted),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _matrixSearchCtrl,
                    onChanged: (_) => setState(() {}),
                    style: TextStyle(fontSize: 12.5, color: DesignTokens.ink(context)),
                    decoration: const InputDecoration(
                      hintText: 'Filter member by name or branch...',
                      hintStyle: TextStyle(fontSize: 12, color: DesignTokens.inkMuted),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 6),
                    ),
                  ),
                ),
                if (_matrixSearchCtrl.text.isNotEmpty)
                  InkWell(
                    onTap: () {
                      _matrixSearchCtrl.clear();
                      setState(() {});
                    },
                    child: const Icon(LucideIcons.x, size: 15, color: DesignTokens.inkSecondary),
                  ),
              ],
            ),
          ),
        ],
      ),
    );

    return ListView(
      padding: const EdgeInsets.all(DesignTokens.space16),
      children: [
        timelineCard,
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= 900) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: activitiesCard),
                  const SizedBox(width: 14),
                  Expanded(child: engagementCard),
                  const SizedBox(width: 14),
                  Expanded(child: assistantCard),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                activitiesCard,
                const SizedBox(height: 14),
                engagementCard,
                const SizedBox(height: 14),
                assistantCard,
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildAbsencesTab(ParticipationOversightData d) {
    return ListView(
      padding: const EdgeInsets.all(DesignTokens.space16),
      children: [
        Text(
          'Repeated Confirmed Absences (${d.repeatedConfirmedAbsences.length})',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 6),
        if (d.repeatedConfirmedAbsences.isEmpty)
          const Card(
            child: ListTile(title: Text('No members with repeated confirmed absences in this period.')),
          )
        else
          ...d.repeatedConfirmedAbsences.map(
            (a) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const Icon(LucideIcons.alertTriangle, color: DesignTokens.danger),
                title: Text('${a.fullName} · ${a.confirmedAbsentCount} confirmed absent', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(
                  '${a.branchName} · Present ${a.presentCount}/${a.expectedHeldCount} · Pending Unknown: ${a.unknownCount}\n'
                  '${a.missedActivities.map((m) => '${m['title']} (${m['dateLocal']}${m['absenceReason'] != null ? ' - ${m['absenceReason']}' : ''})').join('; ')}',
                ),
                isThreeLine: true,
                trailing: const Icon(LucideIcons.chevronRight),
                onTap: () => context.push('/people/${a.personId}'),
              ),
            ),
          ),
        const SizedBox(height: DesignTokens.space16),
        Text(
          'Zero Attendance in Period (${d.zeroAttendanceInPeriod.length})',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 6),
        if (d.zeroAttendanceInPeriod.isEmpty)
          const Card(child: ListTile(title: Text('Every expected member attended at least once.')))
        else
          ...d.zeroAttendanceInPeriod.map(
            (a) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const Icon(LucideIcons.userX, color: DesignTokens.warning),
                title: Text(a.fullName, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(
                  '${a.groupNames.join(', ')} · Expected: ${a.expectedHeldCount}, Confirmed Absent: ${a.confirmedAbsentCount}, Unknown: ${a.unknownCount}',
                ),
                trailing: const Icon(LucideIcons.chevronRight),
                onTap: () => context.push('/people/${a.personId}'),
              ),
            ),
          ),
        const SizedBox(height: DesignTokens.space16),
        Text(
          'No Attendance Since Joining Group (${d.noAttendanceSinceJoining.length})',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 6),
        if (d.noAttendanceSinceJoining.isEmpty)
          const Card(child: ListTile(title: Text('No unengaged new group members detected.')))
        else
          ...d.noAttendanceSinceJoining.map(
            (j) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const Icon(LucideIcons.userCheck, color: DesignTokens.inkSecondary),
                title: Text('${j.fullName} · ${j.groupName}', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(
                  'Joined ${j.joinedAt.split('T').first} · ${j.heldGroupActivitiesSinceJoin} held activities since joining (${j.unknownCount} pending unknown)',
                ),
                trailing: const Icon(LucideIcons.chevronRight),
                onTap: () => context.push('/people/${j.personId}'),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildStaffTab(ParticipationOversightData d) {
    final allRows = d.staffResponsibility;
    if (allRows.isEmpty) {
      return const EmptyStateView(
        title: 'No staff or leaders in scope',
        subtitle: 'Verify filters above.',
        icon: LucideIcons.award,
      );
    }

    final q = _staffSearchCtrl.text.trim().toLowerCase();
    final filtered = allRows.where((s) {
      if (_staffRoleFilter == 'overdue' && s.careTasksOverdue == 0) return false;
      if (_staffRoleFilter == 'branch_pastor' && !s.roles.contains('branch_pastor')) return false;
      if (_staffRoleFilter == 'sunday_school_pastor' && !s.roles.contains('sunday_school_pastor')) return false;
      if (_staffRoleFilter == 'group_leader' &&
          !s.roles.contains('group_leader') &&
          !s.roles.contains('co_leader')) {
        return false;
      }
      if (q.isNotEmpty &&
          !'${s.displayName} ${s.roles.join(" ")} ${s.dutiesSummary}'.toLowerCase().contains(q)) {
        return false;
      }
      return true;
    }).toList();

    filtered.sort((a, b) {
      final cmp = switch (_staffSortBy) {
        'led' => a.activitiesLedCount.compareTo(b.activitiesLedCount),
        'reports' => a.reportSectionsSubmitted.compareTo(b.reportSectionsSubmitted),
        'brought' => a.peopleBroughtAttendedCount.compareTo(b.peopleBroughtAttendedCount),
        _ => a.careTasksCompletedTotal.compareTo(b.careTasksCompletedTotal),
      };
      return _staffSortAsc ? cmp : -cmp;
    });

    final maxCare = allRows.fold<int>(
        1, (m, s) => s.careTasksDueTotal > m ? s.careTasksDueTotal : m);
    final maxLed = allRows.fold<int>(
        1, (m, s) => s.activitiesLedCount > m ? s.activitiesLedCount : m);
    final maxReports = allRows.fold<int>(1, (m, s) {
      final tot = s.reportSectionsSubmitted + s.reportSectionsPending;
      return tot > m ? tot : m;
    });
    final maxBrought = allRows.fold<int>(
        1, (m, s) => s.peopleBroughtAttendedCount > m ? s.peopleBroughtAttendedCount : m);

    return ListView(
      padding: const EdgeInsets.all(DesignTokens.space16),
      children: [
        // Top Header + Role/Status Quick Filter Chips matching reference image
        Wrap(
          spacing: 10,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Leaders & Staff Performance Comparison',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: DesignTokens.ink(context)),
            ),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final item in const [
                  ('all', 'All Leaders'),
                  ('branch_pastor', 'Branch Pastors'),
                  ('sunday_school_pastor', 'Sunday School Pastors'),
                  ('group_leader', 'Group Leaders'),
                  ('overdue', 'Has Overdue'),
                ])
                  ChoiceChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(item.$2, style: const TextStyle(fontSize: 11.5)),
                    selected: _staffRoleFilter == item.$1,
                    onSelected: (_) => setState(() => _staffRoleFilter = item.$1),
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Toolbar row: Search by name + Sort By dropdown + Count badge
        Wrap(
          spacing: 10,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 220,
              height: 36,
              child: TextField(
                controller: _staffSearchCtrl,
                onChanged: (_) => setState(() {}),
                style: TextStyle(fontSize: 12.5, color: DesignTokens.ink(context)),
                decoration: InputDecoration(
                  hintText: 'Search by name',
                  hintStyle: const TextStyle(fontSize: 12, color: DesignTokens.inkMuted),
                  prefixIcon: const Icon(LucideIcons.search, size: 15),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                  filled: true,
                  fillColor: DesignTokens.glassOverlay(context, 0.05),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: DesignTokens.borderFor(context)),
                  ),
                ),
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 250),
              child: Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: DesignTokens.glassOverlay(context, 0.05),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: DesignTokens.borderFor(context)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _staffSortBy,
                    isDense: true,
                    isExpanded: true,
                    dropdownColor: DesignTokens.surfaceFor(context),
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: DesignTokens.ink(context)),
                    items: const [
                      DropdownMenuItem(
                        value: 'care',
                        child: Text('Sort By: Care Tasks', maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                      DropdownMenuItem(
                        value: 'led',
                        child: Text('Sort By: Activities Led', maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                      DropdownMenuItem(
                        value: 'reports',
                        child: Text('Sort By: Reports Done', maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                      DropdownMenuItem(
                        value: 'brought',
                        child: Text('Sort By: Brought Attended', maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _staffSortBy = v);
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // 4 Metric Category Strip Tabs matching reference image
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _StaffMetricCategoryTab(
              label: 'Care Tasks',
              icon: LucideIcons.checkCircle2,
              color: DesignTokens.success,
              selected: _staffSortBy == 'care',
              onTap: () => setState(() {
                _staffSortAsc = _staffSortBy == 'care' ? !_staffSortAsc : false;
                _staffSortBy = 'care';
              }),
            ),
            _StaffMetricCategoryTab(
              label: 'Activities Led',
              icon: LucideIcons.calendarCheck,
              color: const Color(0xFF818CF8),
              selected: _staffSortBy == 'led',
              onTap: () => setState(() {
                _staffSortAsc = _staffSortBy == 'led' ? !_staffSortAsc : false;
                _staffSortBy = 'led';
              }),
            ),
            _StaffMetricCategoryTab(
              label: 'Reports Done',
              icon: LucideIcons.fileCheck,
              color: const Color(0xFF38BDF8),
              selected: _staffSortBy == 'reports',
              onTap: () => setState(() {
                _staffSortAsc = _staffSortBy == 'reports' ? !_staffSortAsc : false;
                _staffSortBy = 'reports';
              }),
            ),
            _StaffMetricCategoryTab(
              label: 'People Brought',
              icon: LucideIcons.userPlus,
              color: const Color(0xFF34D399),
              selected: _staffSortBy == 'brought',
              onTap: () => setState(() {
                _staffSortAsc = _staffSortBy == 'brought' ? !_staffSortAsc : false;
                _staffSortBy = 'brought';
              }),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Leaderboard Table Card
        SpatialGlassPanel(
          padding: EdgeInsets.zero,
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 720) {
                return Column(
                  children: [
                    for (var i = 0; i < filtered.length; i++) ...[
                      if (i > 0) Divider(height: 1, color: DesignTokens.glassOverlay(context, 0.08)),
                      _MobileStaffLeaderboardCard(
                        rank: i + 1,
                        staff: filtered[i],
                        onBroughtTap: () => _showBroughtDrilldownSheet(filtered[i]),
                      ),
                    ],
                  ],
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    decoration: BoxDecoration(
                      color: DesignTokens.glassOverlay(context, 0.03),
                      border: Border(
                        bottom: BorderSide(color: DesignTokens.glassOverlay(context, 0.10)),
                      ),
                    ),
                    child: const Row(
                      children: [
                        SizedBox(
                          width: 30,
                          child: Text('#', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: DesignTokens.inkMuted)),
                        ),
                        Expanded(
                          flex: 3,
                          child: Text('Leader Name', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: DesignTokens.inkMuted)),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text('Role', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: DesignTokens.inkMuted)),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text('Care Tasks', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: DesignTokens.inkMuted)),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text('Activities Led', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: DesignTokens.inkMuted)),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text('Reports', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: DesignTokens.inkMuted)),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text('Brought Attended', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: DesignTokens.inkMuted)),
                        ),
                      ],
                    ),
                  ),
                  for (var i = 0; i < filtered.length; i++) ...[
                    if (i > 0) Divider(height: 1, color: DesignTokens.glassOverlay(context, 0.08)),
                    _DesktopStaffLeaderboardRow(
                      rank: i + 1,
                      staff: filtered[i],
                      maxCare: maxCare,
                      maxLed: maxLed,
                      maxReports: maxReports,
                      maxBrought: maxBrought,
                      onBroughtTap: () => _showBroughtDrilldownSheet(filtered[i]),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final t = data?.summaryTotals;

    return Scaffold(
      appBar: AppBar(
        title: Text(data != null ? _scopeTitle(data.scopeMode) : 'Participation Oversight'),
        actions: [
          IconButton(
            tooltip: 'Export PDF',
            onPressed: _exporting ? null : () => _export('pdf'),
            icon: const Icon(LucideIcons.fileText),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: _load,
            icon: const Icon(LucideIcons.refreshCw),
          ),
        ],
      ),
      body: SpatialBackdropShell(
        child: DelayedSkeletonWrapper(
          isLoading: _loading && data == null,
          skeleton: const SkeletonCardList(),
          onRetry: _load,
          child: _error != null && data == null
              ? Padding(
                  padding: const EdgeInsets.all(16),
                  child: ErrorRetryView(message: _error!, onRetry: _load),
                )
              : NestedScrollView(
                  headerSliverBuilder: (context, _) => [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1280),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (data != null && data.disclosureNotes.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: DesignTokens.warningSoft,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: DesignTokens.warning.withValues(alpha: 0.45)),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: data.disclosureNotes
                                          .map(
                                            (n) => Text(
                                              '• $n',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: DesignTokens.warning,
                                              ),
                                            ),
                                          )
                                          .toList(),
                                    ),
                                  ),
                                ],
                                if (t != null) ...[
                                  const SizedBox(height: 10),
                                  SpatialGlassPanel(
                                    title: 'Oversight Telemetry',
                                    subtitle: 'Attendance, absences & outreach impact in one panel',
                                    icon: LucideIcons.barChart3,
                                    child: Wrap(
                                      spacing: 12,
                                      runSpacing: 12,
                                      crossAxisAlignment: WrapCrossAlignment.center,
                                      children: [
                                        InkWell(
                                          onTap: () => _showRateBreakdownSheet(data!),
                                          borderRadius: BorderRadius.circular(999),
                                          child: SpatialCircularGauge(
                                            size: 150,
                                            progress: ((t.confirmedAttendanceRatePercent ?? 0) / 100.0).clamp(0.0, 1.0),
                                            valueText: t.confirmedAttendanceRatePercent == null
                                                ? 'N/A'
                                                : '${t.confirmedAttendanceRatePercent!.toStringAsFixed(1)}%',
                                            label: 'Attendance',
                                            sublabel: 'Tap breakdown',
                                            activeColor: t.confirmedAttendanceRatePercent == null
                                                ? DesignTokens.warning
                                                : DesignTokens.primary,
                                          ),
                                        ),
                                        _kpiCard(
                                          label: 'Held Activities',
                                          value: '${t.heldActivitiesCount}',
                                          subtitle: '${t.cancelledCount} cancelled · ${t.notHeldCount} not held',
                                          onTap: () => _tabCtrl.animateTo(0),
                                        ),
                                        _kpiCard(
                                          label: 'Attendance Rate',
                                          value: t.confirmedAttendanceRatePercent == null
                                              ? 'N/A'
                                              : '${t.confirmedAttendanceRatePercent!.toStringAsFixed(1)}%',
                                          subtitle: 'Tap for formula & unknowns',
                                          accent: DesignTokens.primaryPressed,
                                          onTap: () => _showRateBreakdownSheet(data!),
                                        ),
                                        _kpiCard(
                                          label: 'Unique Attendees',
                                          value: '${t.uniqueAttendeesTotal}',
                                          subtitle: '+${t.guestAttendanceTotal} guests · ${t.anonymousHeadcountTotal} anon',
                                          accent: DesignTokens.success,
                                          onTap: () => _tabCtrl.animateTo(1),
                                        ),
                                        _kpiCard(
                                          label: 'Confirmed Absent',
                                          value: '${t.confirmedAbsentTotal}',
                                          subtitle: '${t.unknownMarksTotal} unknown marks',
                                          accent: t.confirmedAbsentTotal > 0
                                              ? const Color(0xFFFF3B5C)
                                              : DesignTokens.success,
                                          onTap: () => _tabCtrl.animateTo(2),
                                        ),
                                        _kpiCard(
                                          label: 'People Brought',
                                          value: '${t.peopleBroughtAttendedTotal}',
                                          subtitle: 'Invited attendees verified',
                                          accent: DesignTokens.primaryPressed,
                                          onTap: () => _tabCtrl.animateTo(3),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    ElevatedButton.icon(
                                      onPressed: _exporting ? null : () => _export('pdf'),
                                      icon: const Icon(LucideIcons.download, size: 15),
                                      label: const Text('Export PDF'),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: _exporting ? null : () => _export('xlsx'),
                                      icon: const Icon(LucideIcons.download, size: 15),
                                      label: const Text('Export XLSX'),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: _exporting ? null : () => _export('csv'),
                                      icon: const Icon(LucideIcons.download, size: 15),
                                      label: const Text('Export CSV'),
                                    ),
                                  ],
                                ),
                                if (_exportMessage != null) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    _exportMessage!,
                                    style: const TextStyle(
                                      color: DesignTokens.success,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 10),
                                _buildFiltersCard(data),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: _TabHeaderDelegate(
                        TabBar(
                          controller: _tabCtrl,
                          isScrollable: true,
                          tabs: const [
                            Tab(text: 'Activities'),
                            Tab(text: 'Member Matrix'),
                            Tab(text: 'Absences'),
                            Tab(text: 'Leaders & Staff'),
                          ],
                        ),
                      ),
                    ),
                  ],
                  body: data == null
                      ? const SizedBox.shrink()
                      : TabBarView(
                          controller: _tabCtrl,
                          children: [
                            _buildActivitiesTab(data),
                            _buildMatrixTab(data),
                            _buildAbsencesTab(data),
                            _buildStaffTab(data),
                          ],
                        ),
                ),
        ),
      ),
    );
  }
}

class _TabHeaderDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;
  const _TabHeaderDelegate(this.tabBar);

  @override
  double get minExtent => tabBar.preferredSize.height;

  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: tabBar,
    );
  }

  @override
  bool shouldRebuild(covariant _TabHeaderDelegate oldDelegate) =>
      oldDelegate.tabBar != tabBar;
}

class _StaffMetricCategoryTab extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _StaffMetricCategoryTab({
    required this.label,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? DesignTokens.accentGreen : DesignTokens.glassOverlay(context, 0.04),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? DesignTokens.accentGreenStrong : DesignTokens.borderFor(context),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: selected ? DesignTokens.accentGreenInk : color),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: selected ? DesignTokens.accentGreenInk : DesignTokens.inkMutedFor(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DesktopStaffLeaderboardRow extends StatelessWidget {
  final int rank;
  final OversightStaffRowItem staff;
  final int maxCare;
  final int maxLed;
  final int maxReports;
  final int maxBrought;
  final VoidCallback onBroughtTap;

  const _DesktopStaffLeaderboardRow({
    required this.rank,
    required this.staff,
    required this.maxCare,
    required this.maxLed,
    required this.maxReports,
    required this.maxBrought,
    required this.onBroughtTap,
  });

  @override
  Widget build(BuildContext context) {
    final initials = staff.displayName
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();
    final roleLabel = staff.roles.isEmpty
        ? 'Leader'
        : humanizeLabel(staff.roles.first);

    final carePct = staff.careTasksDueTotal > 0
        ? ((staff.careTasksCompletedTotal * 100) / staff.careTasksDueTotal).round()
        : 100;
    final carePositive = staff.careTasksOverdue == 0;

    final repTotal = staff.reportSectionsSubmitted + staff.reportSectionsPending;
    final repPct = repTotal > 0 ? ((staff.reportSectionsSubmitted * 100) / repTotal).round() : 100;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          SizedBox(
            width: 30,
            child: Text(
              '$rank',
              style: DesignTokens.tabularStyle.copyWith(fontSize: 12.5, color: DesignTokens.inkMutedFor(context)),
            ),
          ),
          Expanded(
            flex: 3,
            child: Row(
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: DesignTokens.accentGreen,
                  child: Text(
                    initials.isEmpty ? 'L' : initials,
                    style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: DesignTokens.accentGreenInk),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    staff.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: DesignTokens.ink(context)),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: DesignTokens.glassOverlay(context, 0.06),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: DesignTokens.borderFor(context)),
                ),
                child: Text(
                  roleLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: DesignTokens.ink(context)),
                ),
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: _LeaderboardMetricCell(
              deltaText: '$carePct%',
              isPositive: carePositive,
              valueText: '${staff.careTasksCompletedTotal}/${staff.careTasksDueTotal}',
              ratio: staff.careTasksDueTotal > 0 ? staff.careTasksCompletedTotal / maxCare : 1.0,
              barColor: carePositive ? DesignTokens.success : DesignTokens.danger,
            ),
          ),
          Expanded(
            flex: 2,
            child: _LeaderboardMetricCell(
              deltaText: '${staff.activitiesLedCount}',
              isPositive: true,
              valueText: '${staff.activitiesLedCount} led',
              ratio: staff.activitiesLedCount / maxLed,
              barColor: const Color(0xFF818CF8),
            ),
          ),
          Expanded(
            flex: 2,
            child: _LeaderboardMetricCell(
              deltaText: '$repPct%',
              isPositive: staff.reportSectionsPending == 0,
              valueText: '${staff.reportSectionsSubmitted}/$repTotal',
              ratio: repTotal > 0 ? staff.reportSectionsSubmitted / maxReports : 1.0,
              barColor: const Color(0xFF38BDF8),
            ),
          ),
          Expanded(
            flex: 2,
            child: InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: onBroughtTap,
              child: _LeaderboardMetricCell(
                deltaText: 'Brought',
                isPositive: staff.peopleBroughtAttendedCount > 0,
                valueText: 'Brought Attended: ${staff.peopleBroughtAttendedCount}',
                ratio: staff.peopleBroughtAttendedCount / maxBrought,
                barColor: DesignTokens.accentGreenStrong,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LeaderboardMetricCell extends StatelessWidget {
  final String deltaText;
  final bool isPositive;
  final String valueText;
  final double ratio;
  final Color barColor;

  const _LeaderboardMetricCell({
    required this.deltaText,
    required this.isPositive,
    required this.valueText,
    required this.ratio,
    required this.barColor,
  });

  @override
  Widget build(BuildContext context) {
    final arrowColor = isPositive ? DesignTokens.success : DesignTokens.danger;
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isPositive ? LucideIcons.arrowUp : LucideIcons.arrowDown,
                    size: 11,
                    color: arrowColor,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    deltaText,
                    style: DesignTokens.tabularStyle.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: arrowColor,
                    ),
                  ),
                ],
              ),
              Flexible(
                child: Text(
                  valueText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DesignTokens.tabularStyle.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: DesignTokens.ink(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: ratio.clamp(0.08, 1.0),
              minHeight: 3.5,
              backgroundColor: DesignTokens.glassOverlay(context, 0.08),
              valueColor: AlwaysStoppedAnimation<Color>(barColor),
            ),
          ),
        ],
      ),
    );
  }
}

class _MobileStaffLeaderboardCard extends StatelessWidget {
  final int rank;
  final OversightStaffRowItem staff;
  final VoidCallback onBroughtTap;

  const _MobileStaffLeaderboardCard({
    required this.rank,
    required this.staff,
    required this.onBroughtTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                '#$rank',
                style: DesignTokens.tabularStyle.copyWith(fontSize: 12, color: DesignTokens.inkMuted),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  staff.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: DesignTokens.ink(context)),
                ),
              ),
            ],
          ),
          if (staff.dutiesSummary.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              staff.dutiesSummary,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: DesignTokens.inkMutedFor(context)),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              Text('Led: ${staff.activitiesLedCount}', style: TextStyle(fontSize: 12, color: DesignTokens.inkMutedFor(context))),
              Text(
                'Care: ${staff.careTasksCompletedTotal}/${staff.careTasksDueTotal}',
                style: TextStyle(fontSize: 12, color: DesignTokens.inkMutedFor(context)),
              ),
              Text(
                'Reports: ${staff.reportSectionsSubmitted} done',
                style: TextStyle(fontSize: 12, color: DesignTokens.inkMutedFor(context)),
              ),
              InkWell(
                onTap: onBroughtTap,
                child: Text(
                  'Brought Attended: ${staff.peopleBroughtAttendedCount}',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: DesignTokens.accentGreenStrong),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TimelineDateHeader extends StatelessWidget {
  final String dateLocal;
  final String title;
  final double width;
  final bool isActive;

  const _TimelineDateHeader({
    required this.dateLocal,
    required this.title,
    required this.width,
    required this.isActive,
  });

  @override
  Widget build(BuildContext context) {
    final parsed = DateTime.tryParse(dateLocal);
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final dayLabel = parsed != null ? weekdays[parsed.weekday - 1] : 'Act';
    final numLabel = parsed != null
        ? '${parsed.day}'
        : (dateLocal.length >= 2 ? dateLocal.substring(dateLocal.length - 2) : '-');

    return Tooltip(
      message: '$dateLocal · $title',
      child: Container(
        width: width,
        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
        decoration: BoxDecoration(
          color: isActive ? DesignTokens.accentGreen : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              dayLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: isActive ? DesignTokens.accentGreenInk : DesignTokens.inkMuted,
              ),
            ),
            Text(
              numLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: isActive ? DesignTokens.accentGreenInk : DesignTokens.ink(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MatrixTimelineMemberRow extends StatelessWidget {
  final OversightMemberMatrixRowItem row;
  final int colCount;
  final double leftColWidth;
  final double cellWidth;
  final double cellGap;
  final VoidCallback onPersonTap;
  final void Function(String activityId) onCellTap;

  const _MatrixTimelineMemberRow({
    required this.row,
    required this.colCount,
    required this.leftColWidth,
    required this.cellWidth,
    required this.cellGap,
    required this.onPersonTap,
    required this.onCellTap,
  });

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final cells = row.cells;
    final segments = <Widget>[];
    var i = 0;
    while (i < colCount) {
      if (i >= cells.length) {
        segments.add(
          _NeutralHatchedCell(width: cellWidth),
        );
        if (i < colCount - 1) segments.add(SizedBox(width: cellGap));
        i++;
        continue;
      }

      final cell = cells[i];
      final status = cell.status.toLowerCase();
      final isRecorded = status == 'present' || status == 'absent' || status == 'excused';
      if (!isRecorded) {
        segments.add(
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => onCellTap(cell.activityId),
            child: _NeutralHatchedCell(width: cellWidth),
          ),
        );
        if (i < colCount - 1) segments.add(SizedBox(width: cellGap));
        i++;
        continue;
      }

      // Group consecutive cells with the same recorded status into a spanning Gantt pill
      var span = 1;
      while (i + span < colCount &&
          i + span < cells.length &&
          cells[i + span].status.toLowerCase() == status) {
        span++;
      }

      final spanWidth = span * cellWidth + (span - 1) * cellGap;
      segments.add(
        _TimelineStatusSpanPill(
          status: status,
          width: spanWidth,
          spanCount: span,
          ratePercent: row.attendanceRatePercent,
          onTap: () => onCellTap(cell.activityId),
        ),
      );
      i += span;
      if (i < colCount) segments.add(SizedBox(width: cellGap));
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: leftColWidth,
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: onPersonTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 17,
                      backgroundColor: DesignTokens.accentGreen,
                      child: Text(
                        _initials(row.fullName),
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: DesignTokens.accentGreenInk,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            row.fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: DesignTokens.ink(context),
                            ),
                          ),
                          Text(
                            '${row.membershipStage} · ${row.branchName}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: DesignTokens.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          ...segments,
        ],
      ),
    );
  }
}

class _NeutralHatchedCell extends StatelessWidget {
  final double width;

  const _NeutralHatchedCell({required this.width});

  @override
  Widget build(BuildContext context) {
    final isDark = DesignTokens.isDark(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: CustomPaint(
        size: Size(width, 40),
        painter: _DiagonalStripeCellPainter(isDark: isDark),
      ),
    );
  }
}

class _TimelineStatusSpanPill extends StatelessWidget {
  final String status;
  final double width;
  final int spanCount;
  final double? ratePercent;
  final VoidCallback onTap;

  const _TimelineStatusSpanPill({
    required this.status,
    required this.width,
    required this.spanCount,
    required this.ratePercent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isPresent = status == 'present';
    final isExcused = status == 'excused';
    final List<Color> gradientColors;
    final IconData icon;
    final String label;
    final String badgeText;

    if (isPresent) {
      gradientColors = const [Color(0xFF10B981), Color(0xFF059669)];
      icon = LucideIcons.checkCircle2;
      label = 'Present';
      badgeText = ratePercent != null ? '${ratePercent!.toStringAsFixed(0)}%' : 'Present';
    } else if (isExcused) {
      gradientColors = const [Color(0xFF8B5CF6), Color(0xFF7C3AED)];
      icon = LucideIcons.calendarCheck2;
      label = 'Excused';
      badgeText = 'Approved';
    } else {
      gradientColors = const [Color(0xFF60A5FA), Color(0xFF3B82F6)];
      icon = LucideIcons.heartHandshake;
      label = 'Absent';
      badgeText = 'Care';
    }

    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final showLabel = spanCount >= 2 && width >= 95 * textScale;
    final showBadge = spanCount >= 3 && width >= 155 * textScale;

    return InkWell(
      borderRadius: BorderRadius.circular(11),
      onTap: onTap,
      child: Container(
        width: width,
        height: 40,
        padding: EdgeInsets.symmetric(horizontal: showLabel ? 10 : 6),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: gradientColors),
          borderRadius: BorderRadius.circular(11),
          boxShadow: [
            BoxShadow(
              color: gradientColors.last.withValues(alpha: 0.30),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment:
              showBadge ? MainAxisAlignment.spaceBetween : MainAxisAlignment.center,
          children: [
            Flexible(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 14, color: Colors.white),
                  if (showLabel) ...[
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (showBadge) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '• $badgeText',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: gradientColors.last,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DiagonalStripeCellPainter extends CustomPainter {
  final bool isDark;

  const _DiagonalStripeCellPainter({this.isDark = true});

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()
      ..color = isDark
          ? Colors.white.withValues(alpha: 0.045)
          : const Color(0xFF0F172A).withValues(alpha: 0.045);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(10)),
      bgPaint,
    );

    final stripePaint = Paint()
      ..color = isDark
          ? Colors.white.withValues(alpha: 0.06)
          : const Color(0xFF0F172A).withValues(alpha: 0.08)
      ..strokeWidth = 1.5;

    for (double x = -size.height; x < size.width + size.height; x += 8) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        stripePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DiagonalStripeCellPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

class _DashedVerticalLinePainter extends CustomPainter {
  final Color color;

  _DashedVerticalLinePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.8;
    const dash = 5.0;
    const gap = 4.0;
    var y = 0.0;
    while (y < size.height) {
      canvas.drawLine(Offset(0, y), Offset(0, (y + dash).clamp(0, size.height)), paint);
      y += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedVerticalLinePainter oldDelegate) =>
      oldDelegate.color != color;
}

class _ActivityHighlightCard extends StatelessWidget {
  final OversightActivitySummaryItem activity;
  final bool highlighted;
  final VoidCallback onTap;

  const _ActivityHighlightCard({
    required this.activity,
    required this.highlighted,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = highlighted
        ? DesignTokens.accentGreen
        : DesignTokens.glassOverlay(context, 0.05);
    final fgPrimary = highlighted ? DesignTokens.accentGreenInk : DesignTokens.ink(context);
    final fgMuted = highlighted ? DesignTokens.accentGreenInk.withValues(alpha: 0.8) : DesignTokens.inkMutedFor(context);
    final pillBg = highlighted
        ? Colors.black.withValues(alpha: 0.10)
        : DesignTokens.glassOverlay(context, 0.08);

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(16),
          border: highlighted
              ? null
              : Border.all(color: DesignTokens.borderFor(context)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    activity.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: fgPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: highlighted ? Colors.white : pillBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '• ${activity.presentCount}/${activity.expectedCount}',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: highlighted ? DesignTokens.accentGreenInk : DesignTokens.ink(context),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              '${activity.branchName} · ${activity.activityType}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: fgMuted),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: pillBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.calendar, size: 12, color: fgPrimary),
                      const SizedBox(width: 4),
                      Text(
                        activity.serviceDateLocal ?? 'Scheduled',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: fgPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: pillBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.users, size: 12, color: fgPrimary),
                      const SizedBox(width: 4),
                      Text(
                        '${activity.presentCount} present',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: fgPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingMemberTile extends StatelessWidget {
  final OversightMemberMatrixRowItem member;
  final VoidCallback onTap;

  const _OnboardingMemberTile({
    required this.member,
    required this.onTap,
  });

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
        decoration: BoxDecoration(
          color: DesignTokens.glassOverlay(context, 0.045),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: DesignTokens.borderFor(context)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: DesignTokens.accentGreen,
              child: Text(
                _initials(member.fullName),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: DesignTokens.accentGreenInk,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              member.fullName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: DesignTokens.ink(context),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              member.membershipStage,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11,
                color: DesignTokens.inkMuted,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: DesignTokens.glassOverlay(context, 0.07),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '${member.presentCount}/${member.cells.length} attended',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: DesignTokens.inkMutedFor(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlowingAttendanceOrb extends StatelessWidget {
  const _GlowingAttendanceOrb();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 68,
      height: 68,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const RadialGradient(
          center: Alignment(-0.25, -0.25),
          radius: 0.85,
          colors: [
            Color(0xFFDCFCE7),
            DesignTokens.accentGreen,
            DesignTokens.accentGreenStrong,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: DesignTokens.accentGreenStrong.withValues(alpha: 0.45),
            blurRadius: 24,
            spreadRadius: 2,
          ),
        ],
      ),
    );
  }
}

class _QuickActionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _QuickActionPill({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: DesignTokens.glassOverlay(context, 0.06),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: DesignTokens.borderFor(context)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12.5, color: DesignTokens.inkMutedFor(context)),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: DesignTokens.ink(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
