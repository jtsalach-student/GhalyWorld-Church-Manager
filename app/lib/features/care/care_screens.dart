import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/models/app_models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/api_client.dart';
import '../../core/theme/design_tokens.dart';
import '../../shared/widgets/common_widgets.dart';
import '../../shared/widgets/skeletons.dart';
import '../../shared/widgets/spatial_widgets.dart';

/// C01: First-Timer 48h & Care Queue
class CareQueueScreen extends ConsumerStatefulWidget {
  const CareQueueScreen({super.key});

  @override
  ConsumerState<CareQueueScreen> createState() => _CareQueueScreenState();
}

class _CareQueueScreenState extends ConsumerState<CareQueueScreen> {
  String _bucket = 'all';
  bool _loading = true;
  String? _error;
  List<CareCaseItem> _cases = const [];

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    final session = ref.read(authSessionProvider);
    setState(() { _loading = true; _error = null; });

    final tid = session.activeTenantId;
    final uid = session.uid ?? 'anon';
    if (tid == null) {
      if (mounted) setState(() { _loading = false; _error = 'No church workspace active.'; });
      return;
    }

    final cacheKey = 'care:$tid:${session.selectedBranchId ?? "all"}:$_bucket';
    try {
      final res = await ref.read(apiClientProvider).getJson(
        '/care',
        tenantId: tid,
        query: {
          if (session.selectedBranchId != null) 'branchId': session.selectedBranchId!,
          if (_bucket != 'all') 'bucket': _bucket,
        },
      );
      await ref.read(localDatabaseProvider).putSnapshot(cacheKey: cacheKey, tenantId: tid, userUid: uid, payload: res);
      final raw = res['cases'] as List<dynamic>? ?? const [];
      if (mounted) {
        setState(() {
          _cases = raw.map((e) => CareCaseItem.fromJson(e as Map<String, dynamic>)).toList();
          _loading = false;
        });
      }
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        final cached = await ref.read(localDatabaseProvider).getSnapshot(cacheKey: cacheKey, tenantId: tid, userUid: uid);
        if (cached != null && mounted) {
          final raw = cached['cases'] as List<dynamic>? ?? const [];
          setState(() {
            _cases = raw.map((e) => CareCaseItem.fromJson(e as Map<String, dynamic>)).toList();
            _loading = false;
          });
          return;
        }
      }
      if (mounted) setState(() { _error = e.message; _loading = false; });
    }
  }

  Future<void> _evaluateAbsenceRules() async {
    final session = ref.read(authSessionProvider);
    final branches = session.tenantContext?.branches ?? const [];
    final branchId = session.selectedBranchId ?? (branches.isNotEmpty ? branches.first.id : null);
    if (session.activeTenantId == null || branchId == null) return;
    final res = await ref.read(apiClientProvider).postJson(
      '/care/absence-rules/evaluate',
      tenantId: session.activeTenantId,
      body: {'branchId': branchId},
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Absence rules evaluated: ${res['createdCases'] ?? 0} cases flagged')),
      );
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final openCallsCount = _cases.where((c) => c.status != 'completed' && c.bucket != 'completed').length;
    final overdueCallsCount = _cases.where((c) => c.bucket == 'overdue' && c.status != 'completed').length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('First-Timer & Care Queue'),
        actions: [
          IconButton(
            tooltip: 'Evaluate Absence Rules',
            onPressed: _evaluateAbsenceRules,
            icon: const Icon(LucideIcons.refreshCw),
          ),
        ],
      ),
      body: SpatialBackdropShell(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 112),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1280),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: DesignTokens.space8),
                    SpatialGlassPanel(
                      title: '48-Hour Call Follow-Up Status',
                      subtitle: openCallsCount == 0
                          ? 'All scheduled follow-up calls are complete'
                          : '$openCallsCount people waiting for call ($overdueCallsCount overdue)',
                      icon: LucideIcons.phoneCall,
                      iconColor: openCallsCount > 0 ? const Color(0xFFFF3B5C) : DesignTokens.success,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final twoCols = constraints.maxWidth >= 420;
                              final itemWidth = twoCols
                                  ? (constraints.maxWidth - 10) / 2
                                  : constraints.maxWidth;
                              return Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                children: [
                                  SizedBox(
                                    width: itemWidth,
                                    child: StatusBadgeIconTile(
                                      icon: LucideIcons.phoneCall,
                                      label: '48h Follow-Up Calls',
                                      pendingCount: openCallsCount,
                                      doneSubtitle: 'Done · 0 waiting',
                                      pendingSubtitle: '$openCallsCount people to call',
                                      onTap: () => setState(() => _bucket = 'all'),
                                    ),
                                  ),
                                  SizedBox(
                                    width: itemWidth,
                                    child: StatusBadgeIconTile(
                                      icon: LucideIcons.alertCircle,
                                      label: 'Overdue Calls',
                                      pendingCount: overdueCallsCount,
                                      doneSubtitle: 'On schedule',
                                      pendingSubtitle: '$overdueCallsCount overdue',
                                      onTap: () {
                                        setState(() => _bucket = 'overdue');
                                        _load();
                                      },
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: DesignTokens.space12),
                          ScopeSelector(onChanged: _load),
                          const SizedBox(height: DesignTokens.space8),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: ['all', 'overdue', 'due_soon', 'due', 'completed']
                                  .map(
                                    (b) => Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: ChoiceChip(
                                        label: Text(b.replaceAll('_', ' ').toUpperCase()),
                                        selected: _bucket == b,
                                        onSelected: (_) {
                                          setState(() => _bucket = b);
                                          _load();
                                        },
                                      ),
                                    ),
                                  )
                                  .toList(),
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
                          : _cases.isEmpty
                              ? const EmptyStateView(
                                  title: 'No care cases in this bucket',
                                  subtitle: 'First-timers registered at Services automatically appear here with 48h deadlines.',
                                  icon: LucideIcons.heartHandshake,
                                )
                              : SpatialGlassPanel(
                                  title: 'Follow-Up Queue (${_cases.length})',
                                  icon: LucideIcons.heartHandshake,
                                  child: Column(
                                    children: [
                                      for (var i = 0; i < _cases.length; i++) ...[
                                        if (i > 0) const Divider(height: 1),
                                        Builder(builder: (context) {
                                          final c = _cases[i];
                                          final done = c.status == 'completed' || c.bucket == 'completed';
                                          final isOverdue = c.bucket == 'overdue' && !done;
                                          final statusColor = done
                                              ? DesignTokens.success
                                              : (isOverdue
                                                  ? const Color(0xFFFF3B5C)
                                                  : DesignTokens.primaryPressed);
                                          return ListTile(
                                            leading: Container(
                                              width: 38,
                                              height: 38,
                                              decoration: BoxDecoration(
                                                color: statusColor.withValues(alpha: 0.16),
                                                borderRadius: BorderRadius.circular(11),
                                                border: Border.all(color: statusColor.withValues(alpha: 0.6)),
                                              ),
                                              child: Icon(
                                                done ? LucideIcons.phoneIncoming : LucideIcons.phoneCall,
                                                size: 18,
                                                color: statusColor,
                                              ),
                                            ),
                                            title: Text(c.personName, style: const TextStyle(fontWeight: FontWeight.w700)),
                                            subtitle: Text('${c.bucket.toUpperCase()} · Visit: ${c.visitStatus} · ${c.localDeadline}'),
                                            trailing: const Icon(LucideIcons.chevronRight),
                                            onTap: () => context.push('/care/${c.id}'),
                                          );
                                        }),
                                      ],
                                    ],
                                  ),
                                ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// C02: Care Case Detail with Live 48h Countdown & Action Links
class CareCaseDetailScreen extends ConsumerStatefulWidget {
  final String caseId;
  const CareCaseDetailScreen({super.key, required this.caseId});

  @override
  ConsumerState<CareCaseDetailScreen> createState() => _CareCaseDetailScreenState();
}

class _CareCaseDetailScreenState extends ConsumerState<CareCaseDetailScreen> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _detail;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final res = await ref.read(apiClientProvider).getJson(
        '/care/${widget.caseId}',
        tenantId: ref.read(authSessionProvider).activeTenantId,
      );
      if (mounted) setState(() { _detail = res; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  String _countdownText(String? deadlineIso) {
    final parsed = deadlineIso != null ? DateTime.tryParse(deadlineIso) : null;
    if (parsed == null) return 'Unknown deadline';
    final diff = parsed.difference(DateTime.now().toUtc());
    if (diff.isNegative) {
      final abs = diff.abs();
      return 'OVERDUE by ${abs.inHours}h ${abs.inMinutes % 60}m';
    }
    return '${diff.inHours}h ${diff.inMinutes % 60}m remaining';
  }

  @override
  Widget build(BuildContext context) {
    final careCase = _detail?['careCase'] as Map<String, dynamic>?;
    final calls = _detail?['calls'] as List<dynamic>? ?? const [];
    final visits = _detail?['visits'] as List<dynamic>? ?? const [];

    return SpatialSecondaryShell(
      title: 'Care Case & 48h Countdown',
      child: _loading
          ? const SpatialListSkeleton()
          : _error != null
              ? Padding(padding: const EdgeInsets.all(16), child: ErrorRetryView(message: _error!, onRetry: _load))
              : ListView(
                  padding: const EdgeInsets.only(bottom: 32),
                  children: [
                    SpatialGlassPanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            careCase?['personName']?.toString() ?? 'First-Timer Follow-Up',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _countdownText(careCase?['deadlineAt']?.toString()),
                            style: const TextStyle(fontWeight: FontWeight.w700, color: DesignTokens.primary),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Status: ${humanizeLabel(careCase?['status']?.toString() ?? 'open')} · Visit: ${humanizeLabel(careCase?['visitStatus']?.toString() ?? 'pending')}',
                          ),
                          Text(
                            'Owner: ${careCase?['ownerUid'] ?? 'Unassigned'}',
                            style: const TextStyle(color: DesignTokens.inkSecondary),
                          ),
                          const SizedBox(height: DesignTokens.space16),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              FilledButton.icon(
                                onPressed: () async {
                                  final saved = await showSpatialTaskPanel<bool>(
                                    context,
                                    title: 'Log Follow-Up Outcome',
                                    builder: (panelCtx) => _CareActionForm(
                                      caseId: widget.caseId,
                                      onCompleted: () => Navigator.of(panelCtx).pop(true),
                                    ),
                                  );
                                  if (saved == true && mounted) {
                                    await _load();
                                  }
                                },
                                icon: const Icon(LucideIcons.phone, size: 16),
                                label: const Text('Log Follow-Up Outcome'),
                              ),
                              if (careCase?['personId'] != null &&
                                  (ref.watch(authSessionProvider).tenantContext?.can('canViewConfidentialCareNotes') ?? false))
                                OutlinedButton.icon(
                                  onPressed: () => context.push('/care/notes/${careCase!['personId']}'),
                                  icon: const Icon(LucideIcons.shield, size: 16),
                                  label: const Text('Pastoral Notes'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: DesignTokens.space16),
                    Text('Call Attempts (${calls.length})', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: DesignTokens.space8),
                    if (calls.isEmpty)
                      const SpatialGlassPanel(
                        child: Text('No call attempts logged yet.', style: TextStyle(color: DesignTokens.inkMuted)),
                      )
                    else
                      ...calls.map((c) {
                        final m = c as Map<String, dynamic>;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: SpatialGlassPanel(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            child: ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(humanizeLabel(m['outcome']?.toString() ?? 'call')),
                              subtitle: Text('${m['notes'] ?? ''} · ${m['attemptedAtUtc'] ?? ''}'),
                            ),
                          ),
                        );
                      }),
                    const SizedBox(height: DesignTokens.space16),
                    Text('Visits & Exceptions (${visits.length})', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: DesignTokens.space8),
                    if (visits.isEmpty)
                      const SpatialGlassPanel(
                        child: Text('No visits or exceptions logged yet.', style: TextStyle(color: DesignTokens.inkMuted)),
                      )
                    else
                      ...visits.map((v) {
                        final m = v as Map<String, dynamic>;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: SpatialGlassPanel(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            child: ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(humanizeLabel(m['outcome']?.toString() ?? 'visit')),
                              subtitle: Text(m['outcomeReason']?.toString() ?? m['notes']?.toString() ?? ''),
                            ),
                          ),
                        );
                      }),
                  ],
                ),
    );
  }
}

/// C03: Log Call Outcome & Plan/Decline Visit
class CareActionScreen extends StatelessWidget {
  final String caseId;
  const CareActionScreen({super.key, required this.caseId});

  @override
  Widget build(BuildContext context) {
    return SpatialSecondaryShell(
      title: 'Log Follow-Up Call or Visit',
      child: ListView(
        padding: const EdgeInsets.all(DesignTokens.space16),
        children: [
          SpatialGlassPanel(
            child: _CareActionForm(
              caseId: caseId,
              onCompleted: () => context.pop(),
            ),
          ),
        ],
      ),
    );
  }
}

class _CareActionForm extends ConsumerStatefulWidget {
  final String caseId;
  final VoidCallback onCompleted;

  const _CareActionForm({
    required this.caseId,
    required this.onCompleted,
  });

  @override
  ConsumerState<_CareActionForm> createState() => _CareActionFormState();
}

class _CareActionFormState extends ConsumerState<_CareActionForm> {
  String _mode = 'call'; // call | visit
  String _callOutcome = 'attempted';
  String _visitOutcome = 'planned';
  bool _visitorAgreed = true;
  final _notesCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _notesCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() { _saving = true; _error = null; });
    try {
      final isCall = _mode == 'call';
      final res = await ref.read(syncOutboxProvider.notifier).submitOrQueue(
        actionType: isCall ? 'care_call' : 'care_visit',
        endpointPath: isCall ? '/care/calls' : '/care/visits',
        payload: isCall
            ? {
                'careCaseId': widget.caseId,
                'outcome': _callOutcome,
                if (_notesCtrl.text.trim().isNotEmpty) 'notes': _notesCtrl.text.trim(),
              }
            : {
                'careCaseId': widget.caseId,
                'visitorAgreed': _visitorAgreed,
                'outcome': _visitOutcome,
                if (_reasonCtrl.text.trim().isNotEmpty) 'outcomeReason': _reasonCtrl.text.trim(),
                if (_notesCtrl.text.trim().isNotEmpty) 'notes': _notesCtrl.text.trim(),
              },
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res?['queuedOffline'] == true ? 'Saved offline — queued for sync' : 'Care update recorded')),
        );
        widget.onCompleted();
      }
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _saving = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final needsReason = _mode == 'visit' &&
        (_visitOutcome == 'declined' || _visitOutcome == 'unavailable' || _visitOutcome == 'postponed');

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'call', label: Text('Log Call')),
            ButtonSegment(value: 'visit', label: Text('Plan / Exception Visit')),
          ],
          selected: {_mode},
          onSelectionChanged: (s) => setState(() => _mode = s.first),
        ),
        const SizedBox(height: DesignTokens.space16),
        if (_mode == 'call')
          DropdownButtonFormField<String>(
            initialValue: _callOutcome,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Call Outcome *'),
            items: const [
              DropdownMenuItem(value: 'attempted', child: Text('Call Attempted')),
              DropdownMenuItem(value: 'no_answer', child: Text('No Answer')),
              DropdownMenuItem(value: 'unreachable', child: Text('Unreachable / Wrong Number')),
              DropdownMenuItem(value: 'reached', child: Text('Contact Made (Reached)')),
              DropdownMenuItem(value: 'callback_requested', child: Text('Callback Requested')),
              DropdownMenuItem(value: 'needs_support', child: Text('Further Support Required')),
            ],
            onChanged: (v) => setState(() => _callOutcome = v ?? 'attempted'),
          )
        else ...[
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Visitor Agreed to Visit'),
            value: _visitorAgreed,
            onChanged: (v) => setState(() => _visitorAgreed = v),
          ),
          const SizedBox(height: DesignTokens.space8),
          DropdownButtonFormField<String>(
            initialValue: _visitOutcome,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Visit Outcome / Exception'),
            items: const [
              DropdownMenuItem(value: 'planned', child: Text('Planned Within 48h')),
              DropdownMenuItem(value: 'completed', child: Text('Visit Completed')),
              DropdownMenuItem(value: 'declined', child: Text('Declined (Exception Reason Required)')),
              DropdownMenuItem(value: 'unavailable', child: Text('Unavailable (Exception Reason Required)')),
              DropdownMenuItem(value: 'postponed', child: Text('Postponed (Exception Reason Required)')),
            ],
            onChanged: (v) => setState(() => _visitOutcome = v ?? 'planned'),
          ),
          if (needsReason) ...[
            const SizedBox(height: DesignTokens.space12),
            TextField(
              controller: _reasonCtrl,
              decoration: const InputDecoration(labelText: 'Exception Reason * (never counted as done silently)'),
            ),
          ],
        ],
        const SizedBox(height: DesignTokens.space12),
        TextField(
          controller: _notesCtrl,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Follow-Up Notes'),
        ),
        if (_error != null) ...[
          const SizedBox(height: DesignTokens.space12),
          Text(_error!, style: const TextStyle(color: DesignTokens.danger)),
        ],
        const SizedBox(height: DesignTokens.space16),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: Text(_saving ? 'Saving...' : 'Save Follow-Up Action'),
        ),
      ],
    );
  }
}

/// C04: Confidential Pastoral Notes (Role-Restricted)
class PastoralNotesAndRulesScreen extends ConsumerStatefulWidget {
  final String personId;
  const PastoralNotesAndRulesScreen({super.key, required this.personId});

  @override
  ConsumerState<PastoralNotesAndRulesScreen> createState() => _PastoralNotesAndRulesScreenState();
}

class _PastoralNotesAndRulesScreenState extends ConsumerState<PastoralNotesAndRulesScreen> {
  final _noteCtrl = TextEditingController();
  bool _loading = true;
  String? _error;
  List<dynamic> _notes = const [];

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final res = await ref.read(apiClientProvider).postJson(
        '/care/notes',
        tenantId: ref.read(authSessionProvider).activeTenantId,
        body: {'action': 'list', 'personId': widget.personId},
      );
      if (mounted) setState(() { _notes = res['notes'] as List<dynamic>? ?? const []; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<void> _addNote() async {
    if (_noteCtrl.text.trim().isEmpty) return;
    await ref.read(apiClientProvider).postJson(
      '/care/notes',
      tenantId: ref.read(authSessionProvider).activeTenantId,
      body: {
        'action': 'create',
        'personId': widget.personId,
        'sensitivity': 'pastoral_private',
        'contentText': _noteCtrl.text.trim(),
      },
    );
    _noteCtrl.clear();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Restricted Pastoral Notes')),
      body: _loading
          ? const SpatialListSkeleton()
          : _error != null
              ? Padding(padding: const EdgeInsets.all(16), child: ErrorRetryView(message: _error!, onRetry: _load))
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
                              controller: _noteCtrl,
                              maxLines: 3,
                              decoration: const InputDecoration(labelText: 'Confidential Pastoral Note'),
                            ),
                            const SizedBox(height: DesignTokens.space12),
                            ElevatedButton(onPressed: _addNote, child: const Text('Save Confidential Note')),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: DesignTokens.space12),
                    ..._notes.map((n) {
                      final m = n as Map<String, dynamic>;
                      return Card(
                        child: ListTile(
                          leading: const Icon(LucideIcons.shield, color: DesignTokens.primary),
                          title: Text(m['contentText']?.toString() ?? ''),
                          subtitle: Text('${m['sensitivity']} · ${m['createdAt'] ?? ''}'),
                        ),
                      );
                    }),
                  ],
                ),
    );
  }
}
