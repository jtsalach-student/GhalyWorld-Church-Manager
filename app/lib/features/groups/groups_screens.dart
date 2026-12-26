import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/models/app_models.dart';
import '../../core/models/oversight_models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/design_tokens.dart';
import '../../shared/widgets/common_widgets.dart';
import '../../shared/widgets/spatial_widgets.dart';

class _GroupStatusBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _GroupStatusBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(DesignTokens.radiusChip),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color),
      ),
    );
  }
}

/// G01: Ministry & Fellowship Groups List + Pending Requests Entry
class GroupsListScreen extends ConsumerStatefulWidget {
  const GroupsListScreen({super.key});

  @override
  ConsumerState<GroupsListScreen> createState() => _GroupsListScreenState();
}

class _GroupsListScreenState extends ConsumerState<GroupsListScreen> {
  bool _loading = true;
  String? _error;
  List<GroupItem> _groups = const [];
  int _pendingRequestsCount = 0;
  String _statusFilter = 'active';
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final session = ref.read(authSessionProvider);
      final api = ref.read(apiClientProvider);
      final query = <String, String>{
        if (session.selectedBranchId != null) 'branchId': session.selectedBranchId!,
        if (_statusFilter != 'all') 'status': _statusFilter,
      };
      final results = await Future.wait([
        api.getJson('/groups', tenantId: session.activeTenantId, query: query),
        api.getJson(
          '/groups/membership-requests',
          tenantId: session.activeTenantId,
          query: {'status': 'pending', if (session.selectedBranchId != null) 'branchId': session.selectedBranchId!},
        ),
      ]);
      final raw = results[0]['groups'] as List<dynamic>? ?? const [];
      final reqs = results[1]['requests'] as List<dynamic>? ?? const [];
      if (mounted) {
        setState(() {
          _groups = raw.map((e) => GroupItem.fromJson(e as Map<String, dynamic>)).toList();
          _pendingRequestsCount = reqs.length;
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

  @override
  Widget build(BuildContext context) {
    final q = _searchQuery.trim().toLowerCase();
    final visible = _groups.where((g) {
      if (_statusFilter != 'all' && g.status != _statusFilter) return false;
      if (q.isNotEmpty) {
        final hay = '${g.name} ${g.category} ${g.purpose ?? ''}'.toLowerCase();
        return hay.contains(q);
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ministry & Fellowship Groups'),
        actions: [
          IconButton(
            tooltip: 'Pending Membership Requests',
            icon: Badge.count(
              count: _pendingRequestsCount,
              isLabelVisible: _pendingRequestsCount > 0,
              child: const Icon(LucideIcons.userCheck),
            ),
            onPressed: () => context.push('/groups/requests').then((_) => _load()),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/groups/create').then((_) => _load()),
        backgroundColor: DesignTokens.primary,
        foregroundColor: Colors.white,
        icon: const Icon(LucideIcons.plus),
        label: const Text('New Group'),
      ),
      body: SpatialBackdropShell(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: ErrorRetryView(message: _error!, onRetry: _load),
                  )
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 112),
                      children: [
                        Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1280),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (_pendingRequestsCount > 0) ...[
                                  SpatialGlassPanel(
                                    padding: const EdgeInsets.all(4),
                                    onTap: () => context.push('/groups/requests').then((_) => _load()),
                                    child: ListTile(
                                      leading: StatusBadgeIconTile(
                                        compact: true,
                                        icon: LucideIcons.userPlus,
                                        label: 'Requests',
                                        pendingCount: _pendingRequestsCount,
                                        doneSubtitle: '0 pending',
                                        pendingSubtitle: '$_pendingRequestsCount pending',
                                      ),
                                      title: Text(
                                        '$_pendingRequestsCount pending group membership request(s)',
                                        style: const TextStyle(fontWeight: FontWeight.w700),
                                      ),
                                      subtitle: const Text(
                                        'Attendance is already saved. Review and approve permanent group enrolment.',
                                      ),
                                      trailing: const Icon(LucideIcons.chevronRight),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                ],
                                SpatialGlassPanel(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      TextField(
                                        decoration: const InputDecoration(
                                          prefixIcon: Icon(LucideIcons.search),
                                          hintText: 'Search groups by name, category or purpose',
                                        ),
                                        onChanged: (v) => setState(() => _searchQuery = v),
                                      ),
                                      const SizedBox(height: 10),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: ['active', 'paused', 'archived', 'all'].map((st) {
                                          return ChoiceChip(
                                            label: Text(st == 'all' ? 'All' : st[0].toUpperCase() + st.substring(1)),
                                            selected: _statusFilter == st,
                                            onSelected: (_) {
                                              setState(() => _statusFilter = st);
                                              _load();
                                            },
                                          );
                                        }).toList(),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),
                                if (visible.isEmpty)
                                  const EmptyStateView(
                                    icon: LucideIcons.users,
                                    title: 'No groups match this filter',
                                    subtitle: 'Senior and branch pastors can create groups within their authorised scope.',
                                  )
                                else
                                  SpatialGlassPanel(
                                    title: 'Ministry & Fellowship Groups (${visible.length})',
                                    icon: LucideIcons.users,
                                    child: Column(
                                      children: [
                                        for (var i = 0; i < visible.length; i++) ...[
                                          if (i > 0) const Divider(height: 1),
                                          Builder(builder: (context) {
                                            final g = visible[i];
                                            return ListTile(
                                              leading: CircleAvatar(
                                                backgroundColor: DesignTokens.softSurface,
                                                child: const Icon(LucideIcons.users, color: DesignTokens.primaryPressed),
                                              ),
                                              title: Row(
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      g.name,
                                                      style: const TextStyle(fontWeight: FontWeight.w700),
                                                    ),
                                                  ),
                                                  _GroupStatusBadge(
                                                    label: g.status.toUpperCase(),
                                                    color: g.status == 'active'
                                                        ? DesignTokens.success
                                                        : g.status == 'paused'
                                                            ? DesignTokens.warning
                                                            : DesignTokens.inkMuted,
                                                  ),
                                                ],
                                              ),
                                              subtitle: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text('${g.category} - ${g.memberCount} active members - ${g.scopeType.replaceAll('_', ' ')} scope'),
                                                  if (g.purpose != null && g.purpose!.isNotEmpty)
                                                    Text(
                                                      g.purpose!,
                                                      maxLines: 2,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: const TextStyle(fontSize: 12),
                                                    ),
                                                  if (g.normalScheduleSummary != null || g.normalLocation != null)
                                                    Text(
                                                      [g.normalScheduleSummary, g.normalLocation]
                                                          .where((x) => x != null && x.isNotEmpty)
                                                          .join(' at '),
                                                      style: const TextStyle(fontSize: 12, color: DesignTokens.inkSecondary),
                                                    ),
                                                ],
                                              ),
                                              trailing: const Icon(LucideIcons.chevronRight),
                                              onTap: () => context.push('/groups/${g.id}').then((_) => _load()),
                                            );
                                          }),
                                        ],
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
    );
  }
}

/// G02: Group Detail, Searchable Member Roster, Past History & Pending Requests
class GroupDetailScreen extends ConsumerStatefulWidget {
  final String groupId;
  const GroupDetailScreen({super.key, required this.groupId});

  @override
  ConsumerState<GroupDetailScreen> createState() => _GroupDetailScreenState();
}

class _GroupDetailScreenState extends ConsumerState<GroupDetailScreen> {
  Map<String, dynamic>? _detail;
  List<PersonItem> _allPeople = const [];
  List<GroupMembershipRequestItem> _pendingRequests = const [];
  bool _loading = true;
  bool _busy = false;
  String? _error;
  String? _statusMessage;
  String? _selectedPersonId;
  String _selectedRole = 'member';
  String _memberSearch = '';

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final session = ref.read(authSessionProvider);
      final api = ref.read(apiClientProvider);
      final results = await Future.wait([
        api.getJson('/groups/${widget.groupId}', tenantId: session.activeTenantId),
        api.getJson('/people', tenantId: session.activeTenantId, query: {'limit': '250'}),
        api.getJson(
          '/groups/membership-requests',
          tenantId: session.activeTenantId,
          query: {'groupId': widget.groupId, 'status': 'pending'},
        ),
      ]);
      if (mounted) {
        setState(() {
          _detail = results[0];
          _allPeople = (results[1]['people'] as List<dynamic>? ?? const [])
              .map((e) => PersonItem.fromJson(e as Map<String, dynamic>))
              .toList();
          _pendingRequests = (results[2]['requests'] as List<dynamic>? ?? const [])
              .map((e) => GroupMembershipRequestItem.fromJson(e as Map<String, dynamic>))
              .toList();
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

  Future<void> _addMember() async {
    if (_selectedPersonId == null) return;
    setState(() {
      _busy = true;
      _statusMessage = null;
      _error = null;
    });
    try {
      await ref.read(apiClientProvider).postJson(
        '/groups/members',
        tenantId: ref.read(authSessionProvider).activeTenantId,
        body: {
          'groupId': widget.groupId,
          'personId': _selectedPersonId,
          'role': _selectedRole,
        },
      );
      setState(() {
        _selectedPersonId = null;
        _statusMessage = 'Member added without affecting existing first-timer status.';
      });
      await _load();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _removeMember(String personId, String fullName) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(apiClientProvider).postJson(
        '/groups/${widget.groupId}/members/remove',
        tenantId: ref.read(authSessionProvider).activeTenantId,
        body: {'personId': personId, 'reason': 'Removed via group roster'},
      );
      if (mounted) {
        setState(() => _statusMessage = '$fullName removed from active roster (history preserved).');
      }
      await _load();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reviewRequest(String requestId, String decision) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(apiClientProvider).postJson(
        '/groups/membership-requests/$requestId/review',
        tenantId: ref.read(authSessionProvider).activeTenantId,
        body: {'decision': decision},
      );
      if (mounted) {
        setState(() => _statusMessage = 'Request $decision.');
      }
      await _load();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final grp = _detail?['group'] as Map<String, dynamic>?;
    final memberships = _detail?['memberships'] as List<dynamic>? ?? const [];
    final pastMemberships = _detail?['pastMemberships'] as List<dynamic>? ?? const [];
    final leadershipHistory = _detail?['leadershipHistory'] as List<dynamic>? ?? const [];
    final canManageMembers = _detail?['canManageMembers'] != false;

    final activeIds = memberships.map((m) => (m as Map<String, dynamic>)['personId']?.toString()).toSet();
    final candidatePeople = _allPeople.where((p) {
      if (activeIds.contains(p.id)) return false;
      if (_memberSearch.trim().isEmpty) return true;
      final hay = '${p.fullName} ${p.phoneE164 ?? ''}'.toLowerCase();
      return hay.contains(_memberSearch.trim().toLowerCase());
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(grp?['name']?.toString() ?? 'Group Detail'),
        actions: [
          IconButton(
            tooltip: 'Edit Group Settings',
            icon: const Icon(LucideIcons.pencil),
            onPressed: () => context.push('/groups/${widget.groupId}/edit').then((_) => _load()),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Padding(
                  padding: const EdgeInsets.all(16),
                  child: ErrorRetryView(message: _error!, onRetry: _load),
                )
              : ListView(
                  padding: const EdgeInsets.all(DesignTokens.space16),
                  children: [
                    if (_statusMessage != null) ...[
                      Card(
                        color: DesignTokens.successSoft,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(_statusMessage!),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(DesignTokens.space16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    grp?['name']?.toString() ?? 'Group',
                                    style: Theme.of(context).textTheme.titleMedium,
                                  ),
                                ),
                                _GroupStatusBadge(
                                  label: (grp?['status'] ?? 'active').toString().toUpperCase(),
                                  color: grp?['status'] == 'paused'
                                      ? DesignTokens.warning
                                      : grp?['status'] == 'archived'
                                          ? DesignTokens.inkMuted
                                          : DesignTokens.success,
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Category: ${humanizeLabel(grp?['category']?.toString() ?? '')} · Scope: ${humanizeLabel(grp?['scopeType']?.toString() ?? 'branch')}',
                            ),
                            if (grp?['purpose'] != null && grp!['purpose'].toString().isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text('Purpose: ${grp['purpose']}'),
                            ],
                            if (grp?['normalScheduleSummary'] != null || grp?['normalLocation'] != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Normal schedule: ${[grp?['normalScheduleSummary'], grp?['normalLocation']].where((e) => e != null && e.toString().isNotEmpty).join(' at ')}',
                              ),
                            ],
                            const SizedBox(height: 6),
                            Text(
                              'Delegation: Leader member mgmt ${grp?['allowLeaderMemberMgmt'] != false ? 'Enabled' : 'Restricted'} | Co-leader appt ${grp?['allowLeaderCoLeaderAppointment'] == true ? 'Enabled' : 'Pastors only'}',
                              style: const TextStyle(fontSize: 12, color: DesignTokens.inkSecondary),
                            ),
                            if (_detail?['canManageMembers'] == true) ...[
                              const SizedBox(height: 12),
                              OutlinedButton.icon(
                                onPressed: () => context.push('/groups/requests?groupId=${widget.groupId}').then((_) => _load()),
                                icon: const Icon(LucideIcons.userCheck, size: 16),
                                label: Text(
                                  _pendingRequests.isEmpty
                                      ? 'Membership Requests'
                                      : 'Membership Requests (${_pendingRequests.length})',
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    if (_pendingRequests.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Card(
                        color: DesignTokens.warningSoft,
                        child: Padding(
                          padding: const EdgeInsets.all(DesignTokens.space16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Pending Membership Requests (${_pendingRequests.length})',
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 8),
                              ..._pendingRequests.map((reqItem) => Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(reqItem.personName, style: const TextStyle(fontWeight: FontWeight.w600)),
                                              if (reqItem.notes != null) Text(reqItem.notes!, style: const TextStyle(fontSize: 12)),
                                            ],
                                          ),
                                        ),
                                        TextButton(
                                          onPressed: _busy ? null : () => _reviewRequest(reqItem.id, 'reject'),
                                          child: const Text('Reject'),
                                        ),
                                        ElevatedButton(
                                          onPressed: _busy ? null : () => _reviewRequest(reqItem.id, 'approve'),
                                          child: const Text('Approve'),
                                        ),
                                      ],
                                    ),
                                  )),
                            ],
                          ),
                        ),
                      ),
                    ],
                    if (canManageMembers) ...[
                      const SizedBox(height: 12),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(DesignTokens.space16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text('Add Existing Church Member', style: Theme.of(context).textTheme.titleSmall),
                              const SizedBox(height: 8),
                              TextField(
                                decoration: const InputDecoration(
                                  prefixIcon: Icon(LucideIcons.search),
                                  labelText: 'Filter church directory by name or phone',
                                ),
                                onChanged: (v) => setState(() {
                                  _memberSearch = v;
                                  if (!candidatePeople.any((p) => p.id == _selectedPersonId)) {
                                    _selectedPersonId = null;
                                  }
                                }),
                              ),
                              const SizedBox(height: 8),
                              DropdownButtonFormField<String>(
                                initialValue: candidatePeople.any((p) => p.id == _selectedPersonId) ? _selectedPersonId : null,
                                isExpanded: true,
                                decoration: const InputDecoration(labelText: 'Select member *'),
                                items: candidatePeople
                                    .take(40)
                                    .map((p) => DropdownMenuItem(
                                          value: p.id,
                                          child: Text(
                                            '${p.fullName}${p.phoneE164 != null ? ' (${p.phoneE164})' : ''}',
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ))
                                    .toList(),
                                onChanged: (v) => setState(() => _selectedPersonId = v),
                              ),
                              const SizedBox(height: 8),
                              DropdownButtonFormField<String>(
                                initialValue: _selectedRole,
                                decoration: const InputDecoration(labelText: 'Group Role'),
                                items: const [
                                  DropdownMenuItem(value: 'member', child: Text('Member')),
                                  DropdownMenuItem(value: 'co_leader', child: Text('Co-Leader')),
                                  DropdownMenuItem(value: 'leader', child: Text('Accountable Leader')),
                                  DropdownMenuItem(value: 'acting_leader', child: Text('Acting Leader')),
                                ],
                                onChanged: (v) => setState(() => _selectedRole = v ?? 'member'),
                              ),
                              const SizedBox(height: 10),
                              ElevatedButton.icon(
                                onPressed: _busy || _selectedPersonId == null ? null : _addMember,
                                icon: const Icon(LucideIcons.userPlus),
                                label: const Text('Add Member to Group'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Text('Active Members (${memberships.length})', style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 8),
                    ...memberships.map((m) {
                      final map = m as Map<String, dynamic>;
                      final pid = (map['personId'] ?? '').toString();
                      final fullName = (map['fullName'] ?? pid).toString();
                      final role = (map['role'] ?? 'member').toString();
                      return Card(
                        child: ListTile(
                          title: Text(fullName, style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text('Role: ${role.replaceAll('_', ' ')}${map['phoneE164'] != null ? ' - ${map['phoneE164']}' : ''}'),
                          onTap: () => context.push('/people/$pid'),
                          trailing: canManageMembers && role != 'leader'
                              ? IconButton(
                                  tooltip: 'Remove from active roster (preserve history)',
                                  icon: const Icon(LucideIcons.userMinus, color: DesignTokens.danger),
                                  onPressed: _busy ? null : () => _removeMember(pid, fullName),
                                )
                              : const Icon(LucideIcons.chevronRight),
                        ),
                      );
                    }),
                    if (pastMemberships.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text('Past Membership History (${pastMemberships.length})', style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(height: 8),
                      ...pastMemberships.map((m) {
                        final map = m as Map<String, dynamic>;
                        return Card(
                          child: ListTile(
                            leading: const Icon(LucideIcons.history, color: DesignTokens.inkMuted),
                            title: Text((map['fullName'] ?? map['personId'] ?? 'Member').toString()),
                            subtitle: Text(
                              'Role: ${map['role']} - Joined ${map['joinedAt'].toString().split('T').first} - Left ${map['leftAt'].toString().split('T').first}',
                            ),
                          ),
                        );
                      }),
                    ],
                    if (leadershipHistory.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text('Leadership Audit History (${leadershipHistory.length})', style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(height: 8),
                      ...leadershipHistory.map((h) {
                        final map = h as Map<String, dynamic>;
                        return Card(
                          child: ListTile(
                            leading: const Icon(LucideIcons.shield, color: DesignTokens.primary),
                            title: Text('${map['roleCode']} (${map['userUid']})'),
                            subtitle: Text(
                              map['revokedAt'] != null
                                  ? 'Active ${map['effectiveFrom'].toString().split('T').first} to ${map['revokedAt'].toString().split('T').first}'
                                  : 'Active since ${map['effectiveFrom'].toString().split('T').first}',
                            ),
                          ),
                        );
                      }),
                    ],
                  ],
                ),
    );
  }
}

/// G03: Create or Edit Group with Purpose, Scope, Status, Schedule & Delegation
class CreateOrReassignGroupScreen extends ConsumerStatefulWidget {
  final String? editGroupId;
  const CreateOrReassignGroupScreen({super.key, this.editGroupId});

  @override
  ConsumerState<CreateOrReassignGroupScreen> createState() => _CreateOrReassignGroupScreenState();
}

class _CreateOrReassignGroupScreenState extends ConsumerState<CreateOrReassignGroupScreen> {
  final _nameCtrl = TextEditingController();
  final _purposeCtrl = TextEditingController();
  final _scheduleCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();

  String _category = 'choir';
  String _scopeType = 'branch';
  String _status = 'active';
  bool _allowLeaderMemberMgmt = true;
  bool _allowLeaderCoLeaderAppt = false;

  String? _selectedBranchId;
  final Set<String> _selectedBranchIds = {};
  String? _leaderPersonId;
  final Set<String> _coLeaderPersonIds = {};

  List<PersonItem> _people = const [];
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadInitial);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _purposeCtrl.dispose();
    _scheduleCtrl.dispose();
    _locationCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadInitial() async {
    final session = ref.read(authSessionProvider);
    final branches = session.tenantContext?.branches ?? const [];
    _selectedBranchId = session.selectedBranchId ?? (branches.isNotEmpty ? branches.first.id : null);
    if (_selectedBranchId != null) _selectedBranchIds.add(_selectedBranchId!);

    try {
      final api = ref.read(apiClientProvider);
      final res = await api.getJson('/people', tenantId: session.activeTenantId, query: {'limit': '250'});
      final loadedPeople = (res['people'] as List<dynamic>? ?? const [])
          .map((e) => PersonItem.fromJson(e as Map<String, dynamic>))
          .toList();

      if (widget.editGroupId != null) {
        final detail = await api.getJson('/groups/${widget.editGroupId}', tenantId: session.activeTenantId);
        final grp = detail['group'] as Map<String, dynamic>?;
        if (grp != null) {
          _nameCtrl.text = (grp['name'] ?? '').toString();
          _purposeCtrl.text = (grp['purpose'] ?? '').toString();
          _scheduleCtrl.text = (grp['normalScheduleSummary'] ?? '').toString();
          _locationCtrl.text = (grp['normalLocation'] ?? '').toString();
          _category = (grp['category'] ?? 'choir').toString();
          _scopeType = (grp['scopeType'] ?? 'branch').toString();
          _status = (grp['status'] ?? 'active').toString();
          _allowLeaderMemberMgmt = grp['allowLeaderMemberMgmt'] != false;
          _allowLeaderCoLeaderAppt = grp['allowLeaderCoLeaderAppointment'] == true;
          _selectedBranchId = grp['branchId'] as String? ?? _selectedBranchId;
          _selectedBranchIds
            ..clear()
            ..addAll((grp['branchIds'] as List<dynamic>? ?? const []).map((e) => e.toString()));
        }
      }

      if (mounted) {
        setState(() {
          _people = loadedPeople;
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

  Future<void> _submit() async {
    if (_nameCtrl.text.trim().length < 2) {
      setState(() => _error = 'Enter a group name.');
      return;
    }
    if (widget.editGroupId == null && (_leaderPersonId == null || _leaderPersonId!.isEmpty)) {
      setState(() => _error = 'Every active group needs an accountable leader.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final session = ref.read(authSessionProvider);
      final api = ref.read(apiClientProvider);
      if (widget.editGroupId != null) {
        await api.patchJson(
          '/groups/${widget.editGroupId}',
          tenantId: session.activeTenantId,
          body: {
            'name': _nameCtrl.text.trim(),
            'category': _category,
            'purpose': _purposeCtrl.text.trim().isEmpty ? null : _purposeCtrl.text.trim(),
            'status': _status,
            'normalScheduleSummary': _scheduleCtrl.text.trim().isEmpty ? null : _scheduleCtrl.text.trim(),
            'normalLocation': _locationCtrl.text.trim().isEmpty ? null : _locationCtrl.text.trim(),
            'allowLeaderMemberMgmt': _allowLeaderMemberMgmt,
            'allowLeaderCoLeaderAppointment': _allowLeaderCoLeaderAppt,
          },
        );
      } else {
        await api.postJson(
          '/groups',
          tenantId: session.activeTenantId,
          body: {
            'name': _nameCtrl.text.trim(),
            'category': _category,
            'purpose': _purposeCtrl.text.trim().isEmpty ? null : _purposeCtrl.text.trim(),
            'scopeType': _scopeType,
            if (_selectedBranchId != null) 'branchId': _selectedBranchId,
            if (_scopeType == 'multi_branch') 'branchIds': _selectedBranchIds.toList(),
            'status': _status,
            'normalScheduleSummary': _scheduleCtrl.text.trim().isEmpty ? null : _scheduleCtrl.text.trim(),
            'normalLocation': _locationCtrl.text.trim().isEmpty ? null : _locationCtrl.text.trim(),
            'allowLeaderMemberMgmt': _allowLeaderMemberMgmt,
            'allowLeaderCoLeaderAppointment': _allowLeaderCoLeaderAppt,
            'leaderPersonId': _leaderPersonId,
            if (_coLeaderPersonIds.isNotEmpty) 'coLeaderPersonIds': _coLeaderPersonIds.toList(),
          },
        );
      }
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final branches = ref.watch(authSessionProvider).tenantContext?.branches ?? const [];
    final isEdit = widget.editGroupId != null;

    return Scaffold(
      appBar: AppBar(title: Text(isEdit ? 'Edit Ministry Group' : 'Create Ministry Group')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(DesignTokens.space16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(DesignTokens.space16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: _nameCtrl,
                          decoration: const InputDecoration(labelText: 'Group Name *'),
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: _category,
                          decoration: const InputDecoration(labelText: 'Ministry / Category'),
                          items: const [
                            DropdownMenuItem(value: 'choir', child: Text('Choir & Worship')),
                            DropdownMenuItem(value: 'ushers', child: Text('Ushers / Hospitality')),
                            DropdownMenuItem(value: 'media', child: Text('Media & Technical')),
                            DropdownMenuItem(value: 'outreach', child: Text('Outreach & Evangelism')),
                            DropdownMenuItem(value: 'youth', child: Text('Youth Fellowship')),
                            DropdownMenuItem(value: 'bible_study', child: Text('Home Cell / Bible Study')),
                            DropdownMenuItem(value: 'prayer', child: Text('Prayer Team')),
                            DropdownMenuItem(value: 'care_team', child: Text('Care & Shepherding')),
                            DropdownMenuItem(value: 'leadership', child: Text('Leadership Council')),
                            DropdownMenuItem(value: 'other', child: Text('Other Group')),
                          ],
                          onChanged: (v) => setState(() => _category = v ?? 'choir'),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _purposeCtrl,
                          maxLines: 2,
                          decoration: const InputDecoration(labelText: 'Purpose & Ministry Mandate'),
                        ),
                        const SizedBox(height: 12),
                        if (!isEdit) ...[
                          DropdownButtonFormField<String>(
                            initialValue: _scopeType,
                            decoration: const InputDecoration(labelText: 'Branch Scope'),
                            items: const [
                              DropdownMenuItem(value: 'branch', child: Text('Single Branch')),
                              DropdownMenuItem(value: 'multi_branch', child: Text('Multiple Branches (Senior Pastor)')),
                              DropdownMenuItem(value: 'tenant', child: Text('Whole Church (Senior Pastor)')),
                            ],
                            onChanged: (v) => setState(() => _scopeType = v ?? 'branch'),
                          ),
                          const SizedBox(height: 12),
                          if (_scopeType == 'branch' && branches.isNotEmpty)
                            DropdownButtonFormField<String>(
                              initialValue: branches.any((b) => b.id == _selectedBranchId) ? _selectedBranchId : branches.first.id,
                              decoration: const InputDecoration(labelText: 'Branch'),
                              items: branches.map((b) => DropdownMenuItem(value: b.id, child: Text(b.name))).toList(),
                              onChanged: (v) => setState(() => _selectedBranchId = v),
                            ),
                          if (_scopeType == 'multi_branch' && branches.isNotEmpty) ...[
                            const Text('Participating Branches:', style: TextStyle(fontWeight: FontWeight.w600)),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              children: branches
                                  .map((b) => FilterChip(
                                        label: Text(b.name),
                                        selected: _selectedBranchIds.contains(b.id),
                                        onSelected: (sel) => setState(() {
                                          if (sel) {
                                            _selectedBranchIds.add(b.id);
                                          } else {
                                            _selectedBranchIds.remove(b.id);
                                          }
                                        }),
                                      ))
                                  .toList(),
                            ),
                          ],
                          const SizedBox(height: 12),
                        ],
                        DropdownButtonFormField<String>(
                          initialValue: _status,
                          decoration: const InputDecoration(labelText: 'Status'),
                          items: const [
                            DropdownMenuItem(value: 'active', child: Text('Active')),
                            DropdownMenuItem(value: 'paused', child: Text('Paused')),
                            DropdownMenuItem(value: 'archived', child: Text('Archived')),
                          ],
                          onChanged: (v) => setState(() => _status = v ?? 'active'),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _scheduleCtrl,
                          decoration: const InputDecoration(labelText: 'Normal Meeting Schedule (optional)', hintText: 'e.g. Tuesdays 18:30'),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _locationCtrl,
                          decoration: const InputDecoration(labelText: 'Normal Location / Room (optional)'),
                        ),
                        if (!isEdit) ...[
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            initialValue: _people.any((p) => p.id == _leaderPersonId) ? _leaderPersonId : null,
                            isExpanded: true,
                            decoration: const InputDecoration(labelText: 'Accountable Leader *'),
                            items: _people
                                .map((p) => DropdownMenuItem(
                                      value: p.id,
                                      child: Text(p.fullName, overflow: TextOverflow.ellipsis),
                                    ))
                                .toList(),
                            onChanged: (v) => setState(() => _leaderPersonId = v),
                          ),
                          const SizedBox(height: 12),
                          const Text('Authorised Co-Leaders (optional)', style: TextStyle(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: _people
                                .where((p) => p.id != _leaderPersonId)
                                .take(12)
                                .map((p) => FilterChip(
                                      label: Text(p.fullName),
                                      selected: _coLeaderPersonIds.contains(p.id),
                                      onSelected: (sel) => setState(() {
                                        if (sel) {
                                          _coLeaderPersonIds.add(p.id);
                                        } else {
                                          _coLeaderPersonIds.remove(p.id);
                                        }
                                      }),
                                    ))
                                .toList(),
                          ),
                        ],
                        const SizedBox(height: 12),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          value: _allowLeaderMemberMgmt,
                          title: const Text('Allow group leader to add/remove members'),
                          onChanged: (v) => setState(() => _allowLeaderMemberMgmt = v),
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          value: _allowLeaderCoLeaderAppt,
                          title: const Text('Allow group leader to appoint co-leaders'),
                          subtitle: const Text('Group leadership never grants financial or church-wide broadcast authority.'),
                          onChanged: (v) => setState(() => _allowLeaderCoLeaderAppt = v),
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 8),
                          Text(_error!, style: const TextStyle(color: DesignTokens.danger)),
                        ],
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: _saving ? null : _submit,
                          child: Text(_saving
                              ? 'Saving...'
                              : isEdit
                                  ? 'Save Group Changes'
                                  : 'Create Group'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

/// G04: Pending Group Membership Requests Approval Inbox
class GroupMembershipRequestsScreen extends ConsumerStatefulWidget {
  final String? groupId;
  const GroupMembershipRequestsScreen({super.key, this.groupId});

  @override
  ConsumerState<GroupMembershipRequestsScreen> createState() => _GroupMembershipRequestsScreenState();
}

class _GroupMembershipRequestsScreenState extends ConsumerState<GroupMembershipRequestsScreen> {
  bool _loading = true;
  bool _busy = false;
  String? _error;
  List<GroupMembershipRequestItem> _requests = const [];

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final session = ref.read(authSessionProvider);
      final res = await ref.read(apiClientProvider).getJson(
        '/groups/membership-requests',
        tenantId: session.activeTenantId,
        query: {
          'status': 'pending',
          if (widget.groupId != null) 'groupId': widget.groupId!,
        },
      );
      final list = res['requests'] as List<dynamic>? ?? const [];
      if (mounted) {
        setState(() {
          _requests = list
              .map((e) => GroupMembershipRequestItem.fromJson(e as Map<String, dynamic>))
              .toList();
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

  Future<void> _decide(String id, String decision) async {
    setState(() => _busy = true);
    try {
      await ref.read(apiClientProvider).postJson(
        '/groups/membership-requests/$id/review',
        tenantId: ref.read(authSessionProvider).activeTenantId,
        body: {'decision': decision},
      );
      await _load();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Group Membership Requests')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Padding(
                  padding: const EdgeInsets.all(16),
                  child: ErrorRetryView(message: _error!, onRetry: _load),
                )
              : _requests.isEmpty
                  ? const Center(
                      child: EmptyStateView(
                        icon: LucideIcons.userCheck,
                        title: 'No pending group requests',
                        subtitle: 'Requests submitted when attendance recorders mark non-members for group addition appear here.',
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(DesignTokens.space16),
                      itemCount: _requests.length,
                      itemBuilder: (context, idx) {
                        final r = _requests[idx];
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(DesignTokens.space16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(r.personName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                                const SizedBox(height: 4),
                                Text('Target group: ${r.groupName} (${r.requestedRole})'),
                                if (r.notes != null) ...[
                                  const SizedBox(height: 4),
                                  Text(r.notes!, style: const TextStyle(fontSize: 12, color: DesignTokens.inkSecondary)),
                                ],
                                const SizedBox(height: 12),
                                Wrap(
                                  alignment: WrapAlignment.end,
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    OutlinedButton(
                                      onPressed: _busy ? null : () => _decide(r.id, 'reject'),
                                      child: const Text('Reject'),
                                    ),
                                    ElevatedButton(
                                      onPressed: _busy ? null : () => _decide(r.id, 'approve'),
                                      child: const Text('Approve & Enrol'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
    );
  }
}
