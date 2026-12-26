import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/domain/service_schedule_helper.dart';
import '../../core/models/app_models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/api_client.dart';
import '../../core/theme/design_tokens.dart';
import '../../shared/widgets/common_widgets.dart';
import '../../shared/widgets/spatial_widgets.dart';

/// More Tab Hub (5th fixed destination on Floating Glass Bottom Navigation)
class MoreHubScreen extends ConsumerWidget {
  const MoreHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctx = ref.watch(authSessionProvider).tenantContext;
    final width = MediaQuery.sizeOf(context).width;
    final twoCols = width >= 920;

    final canOversight = ctx?.can('canViewOversight') ?? false;
    final canReports =
        (ctx?.can('canViewOperationalReports') ?? false) ||
        (ctx?.can('canAccessFinance') ?? false);
    final canFinance = ctx?.can('canAccessFinance') ?? false;
    final canViewBranches =
        (ctx?.can('canViewBranches') ?? false) ||
        (ctx?.can('canManageBranches') ?? false) ||
        (ctx?.isSeniorPastor ?? false);
    final canLeadership =
        (ctx?.can('canAppointLeaders') ?? false) || canOversight;
    final canGroupRequests =
        (ctx?.can('canManageGroups') ?? false) ||
        (ctx?.can('canManageActivities') ?? false);
    final isPlatformOnly =
        (ctx?.isPlatformAdmin ?? false) && !(ctx?.isSeniorPastor ?? false);

    final ministryOps = [
      if (canOversight)
        (
          LucideIcons.barChart3,
          'Participation & Attendance Oversight',
          'Member matrix, absences, brought count & PDF/XLSX/CSV',
          '/oversight',
        ),
      if (canReports)
        (
          LucideIcons.fileBarChart,
          'Reports & Church Metrics',
          'REP-01 through REP-13, snapshots & CSV/XLSX/PDF',
          '/reports',
        ),
      if (!isPlatformOnly)
        (
          LucideIcons.users,
          'Ministry & Fellowship Groups',
          'Choirs, ushers, home cells & accountable leadership',
          '/groups',
        ),
      if (canGroupRequests)
        (
          LucideIcons.userCheck,
          'Group Membership Requests',
          'Approve pending additions from attendance registers',
          '/groups/requests',
        ),
    ];
    final stewardshipAdmin = [
      if (canFinance)
        (
          LucideIcons.wallet,
          'Finance & Ledger',
          'Double-entry journals, approvals & Ghana MoMo/Paystack',
          '/finance',
        ),
      if (canViewBranches)
        (
          LucideIcons.building2,
          'Branches & Church Settings',
          'Branch overview, hours policy & schedule settings',
          '/branches',
        ),
      if (canLeadership)
        (
          LucideIcons.heartHandshake,
          'Leadership & Workload',
          'Invites, fair workload & role handover preview',
          '/leadership',
        ),
      if (!isPlatformOnly)
        (
          LucideIcons.layoutGrid,
          'Optional Modules (P2)',
          'Child check-in, discipleship, welfare, assets, forms & sermons',
          '/modules',
        ),
    ];
    final settingsSupport = [
      if ((ctx?.isPlatformAdmin ?? false) ||
          (ctx?.can('canViewPlatformOps') ?? false))
        (
          LucideIcons.shield,
          'Platform Operations',
          'Internal telemetry across tenants',
          '/platform-ops',
        ),
    ];

    Widget buildCategoryCard(
      String title,
      IconData icon,
      List<(IconData, String, String, String)> rows,
    ) {
      return SpatialGlassPanel(
        title: title,
        icon: icon,
        child: Column(
          children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) const Divider(height: 1),
              ListTile(
                leading: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: DesignTokens.softSurface,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    rows[i].$1,
                    size: 18,
                    color: DesignTokens.primaryPressed,
                  ),
                ),
                title: Text(
                  rows[i].$2,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                subtitle: Text(
                  rows[i].$3,
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: const Icon(LucideIcons.chevronRight, size: 18),
                onTap: () => context.push(rows[i].$4),
              ),
            ],
          ],
        ),
      );
    }

    final hideTopBar = width >= 840;
    final isDesktop = width >= 960;

    final bodyContent = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 10),
        if (twoCols)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  children: [
                    if (ministryOps.isNotEmpty) ...[
                      buildCategoryCard(
                        'Ministry & Operations',
                        LucideIcons.users,
                        ministryOps,
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (settingsSupport.isNotEmpty)
                      buildCategoryCard(
                        'Preferences & Governance',
                        LucideIcons.settings,
                        settingsSupport,
                      ),
                  ],
                ),
              ),
              if (stewardshipAdmin.isNotEmpty) ...[
                const SizedBox(width: 16),
                Expanded(
                  child: buildCategoryCard(
                    'Finance & Church Administration',
                    LucideIcons.building2,
                    stewardshipAdmin,
                  ),
                ),
              ],
            ],
          )
        else ...[
          if (ministryOps.isNotEmpty) ...[
            buildCategoryCard(
              'Ministry & Operations',
              LucideIcons.users,
              ministryOps,
            ),
            const SizedBox(height: 16),
          ],
          if (stewardshipAdmin.isNotEmpty) ...[
            buildCategoryCard(
              'Finance & Church Administration',
              LucideIcons.building2,
              stewardshipAdmin,
            ),
            const SizedBox(height: 16),
          ],
          if (settingsSupport.isNotEmpty)
            buildCategoryCard(
              'Preferences & Governance',
              LucideIcons.settings,
              settingsSupport,
            ),
        ],
      ],
    );

    return Scaffold(
      appBar: hideTopBar
          ? null
          : AppBar(
              title: const Text('More'),
              actions: [
                IconButton(
                  tooltip: 'Settings',
                  onPressed: () => context.push('/settings'),
                  icon: const Icon(LucideIcons.settings),
                ),
                IconButton(
                  tooltip: 'Log Out',
                  onPressed: () async {
                    final router = GoRouter.of(context);
                    await ref.read(authSessionProvider.notifier).signOut();
                    router.go('/');
                  },
                  icon: const Icon(LucideIcons.logOut),
                ),
              ],
            ),
      body: SpatialBackdropShell(
        child: isDesktop
            ? SpatialDesktopPageFrame(
                onQuickAdd: () => context.go('/activities'),
                child: bodyContent,
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 112),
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

/// B01: Branches Overview
class BranchesOverviewScreen extends ConsumerWidget {
  const BranchesOverviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authSessionProvider);
    final ctx = session.tenantContext;
    final allBranches = ctx?.branches ?? const [];
    final authorized = ctx?.authorizedBranchIds ?? const [];
    final isSenior = ctx?.isSeniorPastor ?? false;
    final canFinance = ctx?.can('canAccessFinance') ?? false;
    final branches = (ctx == null || isSenior)
        ? allBranches
        : allBranches.where((b) => authorized.contains(b.id)).toList();
    final canCreateBranches = isSenior;
    final branchComparisonList = const <dynamic>[];

    return SpatialSecondaryShell(
      title: 'Branches',
      actions: [
        IconButton(
          tooltip: 'Branch & Church Settings',
          onPressed: () => context.push('/branches/settings'),
          icon: const Icon(LucideIcons.settings),
        ),
      ],
      child: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          FilledButton.icon(
            onPressed: () => context.push('/branches/settings'),
            icon: Icon(
              canCreateBranches ? LucideIcons.plus : LucideIcons.settings,
              size: 16,
            ),
            label: Text(
              canCreateBranches
                  ? 'Create Branch / Update Policies'
                  : 'Configure My Branch Settings',
            ),
          ),
          const SizedBox(height: 16),
          if (isSenior && branchComparisonList.isNotEmpty) ...[
            // 1. Branch Attendance Comparison
            SpatialGlassPanel(
              title: '1. Branch Attendance Comparison',
              subtitle: 'Comparing branch attendances & responsible leaders',
              icon: LucideIcons.users,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: branchComparisonList.map((raw) {
                  final b = raw as Map<String, dynamic>;
                  final curr = (b['attendanceCurrent'] as num? ?? 0).toInt();
                  final prev = (b['attendancePrevious'] as num? ?? 0).toInt();
                  final delta = b['attendanceDeltaPercent'] as num?;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            '${b['branchName']} · ${b['responsiblePastorName']}',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: DesignTokens.ink(context),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '$curr attendees (${delta != null && delta >= 0 ? '+' : ''}${delta ?? 0}% vs $prev)',
                          style: DesignTokens.tabularStyle.copyWith(
                            fontSize: 12,
                            color: DesignTokens.inkMutedFor(context),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 12),
            // 2. Branch Offerings Comparison
            if (canFinance) ...[
              SpatialGlassPanel(
                title: '2. Branch Offerings Comparison',
                subtitle:
                    'Comparing posted & pending offerings across branches',
                icon: LucideIcons.landmark,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: branchComparisonList.map((raw) {
                    final b = raw as Map<String, dynamic>;
                    final currency = b['currency']?.toString() ?? 'GHS';
                    final posted =
                        (int.tryParse(
                              '${b['financePostedIncomeMinor'] ?? 0}',
                            ) ??
                            0) ~/
                        100;
                    final pending =
                        (int.tryParse(
                              '${b['financePendingIncomeMinor'] ?? 0}',
                            ) ??
                            0) ~/
                        100;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              '${b['branchName']} · ${b['responsiblePastorName']}',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: DesignTokens.ink(context),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '$currency $posted posted · $currency $pending pending',
                            style: DesignTokens.tabularStyle.copyWith(
                              fontSize: 12,
                              color: DesignTokens.inkMutedFor(context),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 12),
            ],
            // 3. Branch Leaders Performance Comparison
            SpatialGlassPanel(
              title: '3. Branch Leaders Performance Comparison',
              subtitle: 'Comparing task completion, overdue items & service reporting by leader',
              icon: LucideIcons.award,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: branchComparisonList.map((raw) {
                  final b = raw as Map<String, dynamic>;
                  final assigned = (b['workAssignedCount'] as num? ?? 0)
                      .toInt();
                  final completed = (b['workCompletedCount'] as num? ?? 0)
                      .toInt();
                  final overdue = (b['workOverdueCount'] as num? ?? 0).toInt();
                  final pct = assigned > 0
                      ? ((completed * 100) / assigned).round()
                      : 100;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            '${b['responsiblePastorName']} (${b['branchName']})',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: DesignTokens.ink(context),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '$completed/$assigned done ($pct%) · $overdue overdue',
                          style: DesignTokens.tabularStyle.copyWith(
                            fontSize: 12,
                            color: DesignTokens.inkMutedFor(context),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 16),
          ],
          ...branches.map((b) {
            final recName = b.defaultServiceRecorderUid == null
                ? 'Unassigned'
                : (ref
                          .read(authSessionProvider)
                          .tenantContext
                          ?.staffDirectory
                          .where((s) => s.uid == b.defaultServiceRecorderUid)
                          .map((s) => s.displayName)
                          .firstOrNull ??
                      b.defaultServiceRecorderUid!);
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SpatialGlassPanel(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    LucideIcons.building2,
                    color: DesignTokens.primary,
                  ),
                  title: Text(
                    '${b.name} (${b.code})',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    'TZ: ${b.timezone} · Currency: ${b.currency}${b.isPrimary ? ' · HQ' : ''}\nRecorder: $recName',
                  ),
                  isThreeLine: true,
                  trailing: const Icon(LucideIcons.chevronRight),
                  onTap: () => context.push('/branches/settings'),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

/// B02: Church Administration, Branch Schedules, Service Recorders & Modules
class BranchSettingsScreen extends ConsumerStatefulWidget {
  const BranchSettingsScreen({super.key});

  @override
  ConsumerState<BranchSettingsScreen> createState() =>
      _BranchSettingsScreenState();
}

class _BranchSettingsScreenState extends ConsumerState<BranchSettingsScreen> {
  final _nameCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  final _tzCtrl = TextEditingController(text: 'Africa/Accra');
  final _curCtrl = TextEditingController(text: 'GHS');

  final _churchDelaysCtrl = TextEditingController(text: '15, 120, 300');
  final _churchDeadlineCtrl = TextEditingController(text: '360');
  bool _churchUseActualClosing = false;

  String? _selectedBranchId;
  final _branchTzCtrl = TextEditingController();
  final _branchDelaysCtrl = TextEditingController();
  final _branchDeadlineCtrl = TextEditingController();
  final _tplStartCtrl = TextEditingController();
  final _tplCloseCtrl = TextEditingController();
  bool _tplOvernight = false;
  bool _branchUseActualClosing = false;

  String? _serviceRecorderUid;
  String? _actingRecorderUid;
  bool _applyRecorderToUpcoming = true;

  bool _saving = false;
  String? _status;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(_syncFromContext);
  }

  void _syncFromContext() {
    final ctx = ref.read(authSessionProvider).tenantContext;
    if (ctx == null) return;
    _churchDelaysCtrl.text = ctx.defaultReportReminderDelaysMinutes.join(', ');
    _churchDeadlineCtrl.text = ctx.defaultReportDeadlineMinutes.toString();
    _churchUseActualClosing = ctx.useActualClosingForReminders;

    final preferredBranchId =
        _selectedBranchId ??
        ref.read(authSessionProvider).selectedBranchId ??
        (ctx.branches.isNotEmpty ? ctx.branches.first.id : null);
    if (preferredBranchId != null) {
      _loadBranchIntoForm(ctx, preferredBranchId);
    }
    if (mounted) setState(() {});
  }

  void _loadBranchIntoForm(TenantContextModel ctx, String branchId) {
    final b = ctx.branches.where((x) => x.id == branchId).firstOrNull;
    if (b == null) return;
    _selectedBranchId = b.id;
    _branchTzCtrl.text = b.timezone;
    _branchDelaysCtrl.text =
        b.defaultReportReminderDelaysMinutes?.join(', ') ?? '';
    _branchDeadlineCtrl.text = b.defaultReportDeadlineMinutes?.toString() ?? '';
    _branchUseActualClosing =
        b.useActualClosingForReminders ?? ctx.useActualClosingForReminders;
    _serviceRecorderUid = b.defaultServiceRecorderUid;
    _actingRecorderUid = b.actingServiceRecorderUid;

    final sundayTpl = ctx.weeklyTemplates
        .where(
          (t) =>
              t.activityType == 'sunday_service' &&
              (t.branchId == null || t.branchId == b.id),
        )
        .firstOrNull;
    _tplStartCtrl.text = sundayTpl?.localStartTime ?? '';
    _tplCloseCtrl.text = sundayTpl?.localClosingTime ?? '';
    _tplOvernight = sundayTpl?.overnightEndsNextDay ?? false;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    _tzCtrl.dispose();
    _curCtrl.dispose();
    _churchDelaysCtrl.dispose();
    _churchDeadlineCtrl.dispose();
    _branchTzCtrl.dispose();
    _branchDelaysCtrl.dispose();
    _branchDeadlineCtrl.dispose();
    _tplStartCtrl.dispose();
    _tplCloseCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveChurchDefaults() async {
    final ctx = ref.read(authSessionProvider).tenantContext;
    if (ctx == null) return;
    final delays = ServiceScheduleHelper.parseDelaysCsv(_churchDelaysCtrl.text);
    final deadline = int.tryParse(_churchDeadlineCtrl.text.trim()) ?? 360;
    setState(() {
      _saving = true;
      _status = null;
      _error = null;
    });
    try {
      await ref
          .read(apiClientProvider)
          .patchJson(
            '/tenant/settings',
            tenantId: ctx.tenantId,
            body: {
              'defaultReportReminderDelaysMinutes': delays,
              'defaultReportDeadlineMinutes': deadline,
              'useActualClosingForReminders': _churchUseActualClosing,
            },
          );
      await ref.read(authSessionProvider.notifier).reloadTenantContext();
      if (mounted) {
        setState(() => _status = 'Church-wide reminder delays & policy saved.');
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveBranchSchedule() async {
    final ctx = ref.read(authSessionProvider).tenantContext;
    final branchId = _selectedBranchId;
    if (ctx == null || branchId == null) return;
    final tzName = _branchTzCtrl.text.trim();
    if (!ServiceScheduleHelper.isValidTimezone(tzName)) {
      setState(
        () => _error =
            'Enter a valid IANA timezone (e.g. Africa/Accra, Europe/London).',
      );
      return;
    }

    final customDelays = _branchDelaysCtrl.text.trim().isEmpty
        ? null
        : ServiceScheduleHelper.parseDelaysCsv(_branchDelaysCtrl.text);
    final customDeadline = _branchDeadlineCtrl.text.trim().isEmpty
        ? null
        : int.tryParse(_branchDeadlineCtrl.text.trim());

    setState(() {
      _saving = true;
      _status = null;
      _error = null;
    });
    try {
      await ref
          .read(apiClientProvider)
          .patchJson(
            '/tenant/branches/$branchId/settings',
            tenantId: ctx.tenantId,
            body: {
              'timezone': tzName,
              'defaultReportReminderDelaysMinutes': customDelays,
              'defaultReportDeadlineMinutes': customDeadline,
              'useActualClosingForReminders': _branchUseActualClosing,
              if (_tplStartCtrl.text.trim().isNotEmpty)
                'sundayTemplateStartTime': _tplStartCtrl.text.trim()
              else
                'sundayTemplateStartTime': null,
              if (_tplCloseCtrl.text.trim().isNotEmpty)
                'sundayTemplateClosingTime': _tplCloseCtrl.text.trim()
              else
                'sundayTemplateClosingTime': null,
              'sundayTemplateOvernightEndsNextDay': _tplOvernight,
            },
          );
      await ref.read(authSessionProvider.notifier).reloadTenantContext();
      if (mounted) {
        setState(() => _status = 'Branch schedule & timezone settings saved.');
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _appointRecorder() async {
    final ctx = ref.read(authSessionProvider).tenantContext;
    final branchId = _selectedBranchId;
    if (ctx == null || branchId == null) return;
    if ((_serviceRecorderUid ?? '').isEmpty) {
      setState(() => _error = 'Select a primary Service Recorder first.');
      return;
    }

    setState(() {
      _saving = true;
      _status = null;
      _error = null;
    });
    try {
      await ref
          .read(apiClientProvider)
          .postJson(
            '/tenant/branches/$branchId/recorder',
            tenantId: ctx.tenantId,
            body: {
              'serviceRecorderUid': _serviceRecorderUid,
              'actingServiceRecorderUid': _actingRecorderUid,
              'applyToUpcomingServices': _applyRecorderToUpcoming,
            },
          );
      await ref.read(authSessionProvider.notifier).reloadTenantContext();
      if (mounted) {
        setState(() => _status = 'Service Recorder assignment updated.');
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _createBranch() async {
    final tid = ref.read(authSessionProvider).activeTenantId;
    if (tid == null) return;
    await ref
        .read(apiClientProvider)
        .postJson(
          '/tenant/branches',
          tenantId: tid,
          body: {
            'name': _nameCtrl.text.trim(),
            'code': _codeCtrl.text.trim(),
            'timezone': _tzCtrl.text.trim(),
            'currency': _curCtrl.text.trim().toUpperCase(),
          },
        );
    await ref.read(authSessionProvider.notifier).reloadTenantContext();
    if (mounted)
      setState(() => _status = 'Branch created & workspace refreshed.');
  }

  Future<void> _toggleModule(String key, bool val) async {
    await ref
        .read(apiClientProvider)
        .patchJson(
          '/tenant/modules',
          tenantId: ref.read(authSessionProvider).activeTenantId,
          body: {'moduleKey': key, 'isEnabled': val},
        );
    await ref.read(authSessionProvider.notifier).reloadTenantContext();
  }

  @override
  Widget build(BuildContext context) {
    final ctx = ref.watch(authSessionProvider).tenantContext;
    final mods = ctx?.enabledModules ?? const {};
    final branches = ctx?.branches ?? const <BranchModel>[];
    final staff = ctx?.staffDirectory ?? const <StaffMemberModel>[];
    final canEditChurch = ctx?.canConfigureChurchDefaults ?? false;

    final effectiveBranchId =
        _selectedBranchId ?? (branches.isNotEmpty ? branches.first.id : null);
    final effectiveDelays = _branchDelaysCtrl.text.trim().isNotEmpty
        ? ServiceScheduleHelper.parseDelaysCsv(_branchDelaysCtrl.text)
        : ServiceScheduleHelper.parseDelaysCsv(_churchDelaysCtrl.text);
    final effectiveDeadline =
        int.tryParse(_branchDeadlineCtrl.text.trim()) ??
        int.tryParse(_churchDeadlineCtrl.text.trim()) ??
        360;
    final preview = ServiceScheduleHelper.computePreview(
      timezone: _branchTzCtrl.text.trim().isNotEmpty
          ? _branchTzCtrl.text.trim()
          : (ctx?.defaultTimezone ?? 'Africa/Accra'),
      serviceDate: '2026-11-15',
      startTime: _tplStartCtrl.text.trim().isEmpty
          ? null
          : _tplStartCtrl.text.trim(),
      closingTime: _tplCloseCtrl.text.trim().isEmpty
          ? null
          : _tplCloseCtrl.text.trim(),
      overnightEndsNextDay: _tplOvernight,
      scheduleStatus:
          (_tplStartCtrl.text.trim().isNotEmpty &&
              _tplCloseCtrl.text.trim().isNotEmpty)
          ? 'published'
          : 'draft',
      reminderDelaysMinutes: effectiveDelays,
      reportDeadlineMinutes: effectiveDeadline,
      useActualClosingForReminders: _branchUseActualClosing,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Church & Branch Administration')),
      body: ListView(
        padding: const EdgeInsets.all(DesignTokens.space16),
        children: [
          if (_error != null) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: DesignTokens.dangerSoft,
                borderRadius: BorderRadius.circular(DesignTokens.radiusCard),
              ),
              child: Text(
                _error!,
                style: const TextStyle(color: DesignTokens.danger),
              ),
            ),
          ],
          if (_status != null) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: DesignTokens.successSoft,
                borderRadius: BorderRadius.circular(DesignTokens.radiusCard),
              ),
              child: Text(
                _status!,
                style: const TextStyle(color: DesignTokens.success),
              ),
            ),
          ],
          Card(
            child: Padding(
              padding: const EdgeInsets.all(DesignTokens.space16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Church-Wide Report Reminder Defaults',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      if (!canEditChurch)
                        const ReportStatusChip(status: 'draft'),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    canEditChurch
                        ? 'Suggested defaults (15, 120, 300 min and 360 min deadline) can be customized per church or overridden per branch/service. Other churches never inherit 12:00 automatically.'
                        : 'Only the Senior Pastor can edit church-wide defaults.',
                    style: const TextStyle(
                      fontSize: 12,
                      color: DesignTokens.inkSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _churchDelaysCtrl,
                    enabled: canEditChurch,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Default Reminder Delays (min CSV)',
                      helperText:
                          'e.g. 15, 120, 300 (15m, 2h, 5h after closing)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _churchDeadlineCtrl,
                    enabled: canEditChurch,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText:
                          'Default Submission Deadline (minutes after closing)',
                      helperText:
                          'Default suggestion: 360 (6 hours after closing)',
                    ),
                  ),
                  const SizedBox(height: 6),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Use recorded actual closing time as reminder basis',
                    ),
                    subtitle: const Text(
                      'Off by default. Requires explicit church policy before overriding scheduled closing times.',
                    ),
                    value: _churchUseActualClosing,
                    onChanged: canEditChurch
                        ? (v) => setState(() => _churchUseActualClosing = v)
                        : null,
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed: (!canEditChurch || _saving)
                        ? null
                        : _saveChurchDefaults,
                    child: const Text('Save Church-Wide Defaults'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (branches.isNotEmpty) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(DesignTokens.space16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Branch Service Times & Reminder Override',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: effectiveBranchId,
                      decoration: const InputDecoration(
                        labelText: 'Select Branch',
                      ),
                      isExpanded: true,
                      items: branches
                          .map(
                            (b) => DropdownMenuItem(
                              value: b.id,
                              child: Text('${b.name} (${b.timezone})'),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null && ctx != null) {
                          setState(() => _loadBranchIntoForm(ctx, v));
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _branchTzCtrl,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Branch Timezone (IANA)',
                        helperText: 'e.g. Africa/Accra, Europe/London, America/New_York',
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _tplStartCtrl,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              labelText: 'Sunday Start (HH:MM)',
                              hintText: 'Leave blank if varies',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _tplCloseCtrl,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              labelText: 'Sunday Closing (HH:MM)',
                              hintText: 'Leave blank if varies',
                            ),
                          ),
                        ),
                      ],
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Template spans overnight to next date',
                      ),
                      value: _tplOvernight,
                      onChanged: (v) => setState(() => _tplOvernight = v),
                    ),
                    TextField(
                      controller: _branchDelaysCtrl,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Branch Delay Override (CSV, optional)',
                        hintText: 'Blank inherits church default',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _branchDeadlineCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText:
                            'Branch Deadline Override (minutes, optional)',
                        hintText: 'Blank inherits church default',
                      ),
                    ),
                    const SizedBox(height: 12),
                    ScheduleReminderPreviewCard(
                      preview: preview,
                      heading: 'Resulting Local Reminder Preview (Before Save)',
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: _saving ? null : _saveBranchSchedule,
                      child: const Text('Save Branch Schedule Settings'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(DesignTokens.space16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Service Recorder / Church Secretary',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      canEditChurch
                          ? 'Senior Pastor appoints primary and acting Service Recorders per branch.'
                          : 'Only the Senior Pastor can appoint or change branch Service Recorders.',
                      style: const TextStyle(
                        fontSize: 12,
                        color: DesignTokens.inkSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String?>(
                      initialValue:
                          staff.any((s) => s.uid == _serviceRecorderUid)
                          ? _serviceRecorderUid
                          : null,
                      decoration: const InputDecoration(
                        labelText: 'Primary Service Recorder',
                      ),
                      isExpanded: true,
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Unassigned'),
                        ),
                        ...staff.map(
                          (s) => DropdownMenuItem<String?>(
                            value: s.uid,
                            child: Text(s.displayName),
                          ),
                        ),
                      ],
                      onChanged: canEditChurch
                          ? (v) => setState(() => _serviceRecorderUid = v)
                          : null,
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String?>(
                      initialValue:
                          staff.any((s) => s.uid == _actingRecorderUid)
                          ? _actingRecorderUid
                          : null,
                      decoration: const InputDecoration(
                        labelText: 'Acting Replacement (Optional)',
                      ),
                      isExpanded: true,
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('None (Primary active)'),
                        ),
                        ...staff.map(
                          (s) => DropdownMenuItem<String?>(
                            value: s.uid,
                            child: Text(s.displayName),
                          ),
                        ),
                      ],
                      onChanged: canEditChurch
                          ? (v) => setState(() => _actingRecorderUid = v)
                          : null,
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Apply to upcoming services in this branch',
                      ),
                      value: _applyRecorderToUpcoming,
                      onChanged: canEditChurch
                          ? (v) => setState(() => _applyRecorderToUpcoming = v)
                          : null,
                    ),
                    ElevatedButton(
                      onPressed: (!canEditChurch || _saving)
                          ? null
                          : _appointRecorder,
                      child: const Text('Appoint Service Recorder'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          Card(
            child: Padding(
              padding: const EdgeInsets.all(DesignTokens.space16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Add Church Branch',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Branch Name *',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _codeCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Short Code (e.g. KUM) *',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _tzCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Timezone (IANA)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _curCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Currency Code',
                    ),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: _createBranch,
                    child: const Text('Create Branch'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: mods.entries
                  .map(
                    (e) => SwitchListTile(
                      title: Text(e.key.replaceAll('_', ' ').toUpperCase()),
                      value: e.value,
                      onChanged: (v) => _toggleModule(e.key, v),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }
}

/// W01: Leadership Workload & Invitations
class LeadershipDirectoryScreen extends ConsumerStatefulWidget {
  const LeadershipDirectoryScreen({super.key});

  @override
  ConsumerState<LeadershipDirectoryScreen> createState() =>
      _LeadershipDirectoryScreenState();
}

class _LeadershipDirectoryScreenState
    extends ConsumerState<LeadershipDirectoryScreen> {
  final _inviteEmailCtrl = TextEditingController();
  String _role = 'branch_pastor';
  List<dynamic> _leaders = const [];
  String? _inviteTokenMsg;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  @override
  void dispose() {
    _inviteEmailCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .getJson(
            '/leadership/workload',
            tenantId: ref.read(authSessionProvider).activeTenantId,
          );
      if (mounted)
        setState(() => _leaders = res['leaders'] as List<dynamic>? ?? const []);
    } catch (_) {}
  }

  Future<void> _invite() async {
    final session = ref.read(authSessionProvider);
    final branches = session.tenantContext?.branches ?? const [];
    final branchId =
        session.selectedBranchId ??
        (branches.isNotEmpty ? branches.first.id : null);
    if (session.activeTenantId == null || branchId == null) return;
    final res = await ref
        .read(apiClientProvider)
        .postJson(
          '/tenant/invitations',
          tenantId: session.activeTenantId,
          body: {
            'email': _inviteEmailCtrl.text.trim(),
            'roleCode': _role,
            'scopeType': 'branch',
            'branchId': branchId,
          },
        );
    if (mounted)
      setState(
        () => _inviteTokenMsg = 'Invite token generated: ${res['inviteToken']}',
      );
  }

  @override
  Widget build(BuildContext context) {
    return SpatialSecondaryShell(
      title: 'Leadership & Workload',
      child: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          SpatialGlassPanel(
            title: 'Manage Leadership & Handover',
            subtitle: 'Appoint leaders, add roles, assign acting replacements, or remove a leadership role safely.',
            icon: LucideIcons.userCog,
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                FilledButton.icon(
                  onPressed: () => context.push('/leadership/transfer'),
                  icon: const Icon(LucideIcons.arrowLeftRight, size: 16),
                  label: const Text('Appoint, Reassign or Remove Role'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SpatialGlassPanel(
            title: 'Invite Church Leader / Worker',
            icon: LucideIcons.mailPlus,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _inviteEmailCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Email Address *',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _role,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Role'),
                  items: const [
                    DropdownMenuItem(
                      value: 'branch_pastor',
                      child: Text('Branch Pastor'),
                    ),
                    DropdownMenuItem(
                      value: 'sunday_school_pastor',
                      child: Text('Sunday School Pastor'),
                    ),
                    DropdownMenuItem(
                      value: 'service_recorder',
                      child: Text('Service Recorder / Church Secretary'),
                    ),
                    DropdownMenuItem(
                      value: 'group_leader',
                      child: Text('Group Leader'),
                    ),
                    DropdownMenuItem(
                      value: 'co_leader',
                      child: Text('Co-Leader / Care Volunteer'),
                    ),
                    DropdownMenuItem(
                      value: 'finance_officer',
                      child: Text('Finance Officer'),
                    ),
                    DropdownMenuItem(
                      value: 'church_admin',
                      child: Text('Church Admin'),
                    ),
                    DropdownMenuItem(
                      value: 'attendance_volunteer',
                      child: Text('Attendance Volunteer'),
                    ),
                  ],
                  onChanged: (v) =>
                      setState(() => _role = v ?? 'branch_pastor'),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _invite,
                  child: const Text('Create Role Invitation'),
                ),
                if (_inviteTokenMsg != null) ...[
                  const SizedBox(height: 8),
                  SelectableText(
                    _inviteTokenMsg!,
                    style: const TextStyle(
                      color: DesignTokens.success,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          ..._leaders.map((l) {
            final m = l as Map<String, dynamic>;
            final cases = m['activeCareCases'] ?? 0;
            final calls = m['callsCompleted'] ?? 0;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SpatialGlassPanel(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    m['displayName']?.toString() ?? m['uid']?.toString() ?? '',
                  ),
                  subtitle: Text(
                    (cases == 0 && calls == 0)
                        ? 'No active assignments'
                        : 'Active Care Cases: $cases · Calls Logged: $calls',
                  ),
                  trailing: OutlinedButton(
                    onPressed: () => context.push('/leadership/transfer'),
                    child: const Text('Manage'),
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

/// W02: Role Change Impact Preview & Atomic Handover
class RoleTransferScreen extends ConsumerStatefulWidget {
  const RoleTransferScreen({super.key});

  @override
  ConsumerState<RoleTransferScreen> createState() => _RoleTransferScreenState();
}

class _RoleTransferScreenState extends ConsumerState<RoleTransferScreen> {
  final _uidCtrl = TextEditingController();
  final _replacementUidCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();
  String _action = 'revoke';
  String _roleCode = 'branch_pastor';
  String _scopeType = 'branch';
  bool _isActing = false;
  bool _busy = false;
  Map<String, dynamic>? _preview;
  String? _statusMsg;
  String? _error;

  @override
  void dispose() {
    _uidCtrl.dispose();
    _replacementUidCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _previewImpact() async {
    if (_uidCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Please enter the target leader UID.');
      return;
    }
    setState(() {
      _error = null;
      _statusMsg = null;
      _busy = true;
    });
    try {
      final res = await ref
          .read(apiClientProvider)
          .postJson(
            '/leadership/preview',
            tenantId: ref.read(authSessionProvider).activeTenantId,
            body: {
              'targetUid': _uidCtrl.text.trim(),
              'roleCode': _roleCode,
              'operation': _action,
            },
          );
      if (mounted)
        setState(() {
          _preview = res;
          _busy = false;
        });
    } on ApiException catch (e) {
      if (mounted)
        setState(() {
          _error = e.message;
          _busy = false;
        });
    }
  }

  Future<void> _confirmChange() async {
    if (_uidCtrl.text.trim().isEmpty || _reasonCtrl.text.trim().length < 2) {
      setState(() => _error = 'Target UID and reason are required.');
      return;
    }
    final session = ref.read(authSessionProvider);
    final branchId =
        session.selectedBranchId ??
        (session.tenantContext?.branches.firstOrNull?.id);
    setState(() {
      _error = null;
      _statusMsg = null;
      _busy = true;
    });
    try {
      await ref
          .read(apiClientProvider)
          .postJson(
            '/leadership/change',
            tenantId: session.activeTenantId,
            body: {
              'targetUid': _uidCtrl.text.trim(),
              'action': _action,
              'roleCode': _roleCode,
              'scopeType': _scopeType,
              if (_scopeType == 'branch' && branchId != null)
                'branchId': branchId,
              if (_replacementUidCtrl.text.trim().isNotEmpty)
                'replacementUid': _replacementUidCtrl.text.trim(),
              'isActing': _isActing,
              'reason': _reasonCtrl.text.trim(),
            },
          );
      await ref.read(authSessionProvider.notifier).reloadTenantContext();
      if (mounted) {
        setState(() {
          _busy = false;
          _statusMsg = 'Leadership change saved and audit log recorded.';
        });
      }
    } on ApiException catch (e) {
      if (mounted)
        setState(() {
          _error = e.message;
          _busy = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final perms =
        (_preview?['permissionsAffected'] as List<dynamic>?) ?? const [];
    final affectedCounts =
        (_preview?['affectedCounts'] as Map<String, dynamic>?) ?? const {};

    return SpatialSecondaryShell(
      title: 'Manage Leadership & Handover',
      child: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          SpatialGlassPanel(
            title: 'Appointment & Handover Details',
            subtitle: 'Removing a leadership role preserves church membership, account, and historical records. The last active Senior Pastor cannot be removed.',
            icon: LucideIcons.shieldCheck,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'grant',
                      label: Text('Appoint / Add Role'),
                    ),
                    ButtonSegment(value: 'replace', label: Text('Reassign')),
                    ButtonSegment(
                      value: 'revoke',
                      label: Text('Remove leadership role'),
                    ),
                  ],
                  selected: {_action},
                  onSelectionChanged: (s) => setState(() => _action = s.first),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _uidCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Target Leader UID *',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _roleCode,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Leadership Role',
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'branch_pastor',
                      child: Text('Branch Pastor'),
                    ),
                    DropdownMenuItem(
                      value: 'sunday_school_pastor',
                      child: Text('Sunday School Pastor'),
                    ),
                    DropdownMenuItem(
                      value: 'group_leader',
                      child: Text('Group / Ministry Leader'),
                    ),
                    DropdownMenuItem(
                      value: 'co_leader',
                      child: Text('Co-Leader / Acting Leader'),
                    ),
                    DropdownMenuItem(
                      value: 'service_recorder',
                      child: Text('Service Recorder'),
                    ),
                    DropdownMenuItem(
                      value: 'finance_officer',
                      child: Text('Finance Officer'),
                    ),
                    DropdownMenuItem(
                      value: 'church_admin',
                      child: Text('Church Administrator'),
                    ),
                    DropdownMenuItem(
                      value: 'attendance_volunteer',
                      child: Text('Attendance Volunteer'),
                    ),
                    DropdownMenuItem(
                      value: 'sermon_publisher',
                      child: Text('Sermon Publisher'),
                    ),
                  ],
                  onChanged: (v) =>
                      setState(() => _roleCode = v ?? 'branch_pastor'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _scopeType,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Scope'),
                  items: const [
                    DropdownMenuItem(
                      value: 'tenant',
                      child: Text('Whole Church'),
                    ),
                    DropdownMenuItem(
                      value: 'branch',
                      child: Text('Selected Branch'),
                    ),
                    DropdownMenuItem(value: 'group', child: Text('Group')),
                  ],
                  onChanged: (v) => setState(() => _scopeType = v ?? 'branch'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Temporary / Acting Appointment'),
                  value: _isActing,
                  onChanged: (v) => setState(() => _isActing = v),
                ),
                TextField(
                  controller: _replacementUidCtrl,
                  decoration: const InputDecoration(
                    labelText:
                        'Replacement / Handover UID (for Reassign or Remove)',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _reasonCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Reason & Audit Note *',
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    OutlinedButton(
                      onPressed: _busy ? null : _previewImpact,
                      child: const Text('Preview Impact & Handover'),
                    ),
                    FilledButton(
                      onPressed: _busy ? null : _confirmChange,
                      child: Text(
                        _action == 'revoke'
                            ? 'Confirm Remove Leadership Role'
                            : 'Confirm Appointment',
                      ),
                    ),
                  ],
                ),
                if (_preview != null) ...[
                  const SizedBox(height: 14),
                  const Divider(),
                  const SizedBox(height: 8),
                  Text(
                    'Impact Preview (${humanizeLabel(_preview!['affectedRoleCode']?.toString() ?? '')})',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Open Care Cases: ${affectedCounts['openCareCases'] ?? 0} · Open Care Tasks: ${affectedCounts['openCareTasks'] ?? _preview!['openCareTasksCount'] ?? 0}',
                  ),
                  Text(
                    'Shepherded People: ${affectedCounts['shepherdedPeople'] ?? 0} · Active Groups Led: ${affectedCounts['groupLeaderships'] ?? _preview!['ledGroupsCount'] ?? 0}',
                  ),
                  Text(
                    'Proposed Handover: ${_replacementUidCtrl.text.trim().isEmpty ? 'None specified (care deadlines preserved)' : _replacementUidCtrl.text.trim()}',
                  ),
                  if (perms.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Permissions affected: ${perms.take(6).map((p) => humanizeLabel(p.toString())).join(', ')}${perms.length > 6 ? ' (+${perms.length - 6} more)' : ''}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: DesignTokens.inkSecondary,
                      ),
                    ),
                  ],
                ],
                if (_statusMsg != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _statusMsg!,
                    style: const TextStyle(color: DesignTokens.success),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _error!,
                    style: const TextStyle(color: DesignTokens.danger),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// S01: Accessibility, Preferences & Offline Cache Management (Preserves Pending Outbox!)
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  String? _statusMsg;

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(appPreferencesProvider);
    final prefsNotifier = ref.read(appPreferencesProvider.notifier);
    final sync = ref.watch(syncOutboxProvider);
    final session = ref.watch(authSessionProvider);
    final canSupportGrants =
        session.tenantContext?.can('canManageSupportGrants') ?? false;

    final width = MediaQuery.sizeOf(context).width;
    final hideTopBar = width >= 840;
    final isDesktop = width >= 960;

    final bodyContent = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hideTopBar) ...[
          Row(
            children: [
              IconButton(
                tooltip: 'Back',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(LucideIcons.arrowLeft),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  'Settings & Accessibility',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: DesignTokens.ink(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        SpatialGlassPanel(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: ListTile(
            leading: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: DesignTokens.softSurface,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                LucideIcons.lifeBuoy,
                size: 18,
                color: DesignTokens.primaryPressed,
              ),
            ),
            title: Text(
              canSupportGrants
                  ? 'Support & Time-Limited Grants'
                  : 'Support Requests',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
            subtitle: Text(
              canSupportGrants
                  ? 'Support tickets & temporary access grants'
                  : 'Submit and track your own support tickets',
              style: const TextStyle(fontSize: 12),
            ),
            trailing: const Icon(LucideIcons.chevronRight, size: 18),
            onTap: () => context.push('/support'),
          ),
        ),
        const SizedBox(height: 12),
        SpatialGlassPanel(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              SwitchListTile(
                title: const Text('Dark Mode'),
                subtitle: const Text(
                  'Switch between Light (default) and Dark appearance.',
                ),
                value: prefs.darkMode,
                onChanged: prefsNotifier.setDarkMode,
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: const Text('Reduce Motion'),
                subtitle: const Text(
                  'Disables Floating Glass nav bounce and transitions.',
                ),
                value: prefs.reduceMotion,
                onChanged: prefsNotifier.setReduceMotion,
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: const Text('Reduce Transparency / Glass Effects'),
                subtitle: const Text(
                  'Replaces translucent blur capsules with crisp opaque surfaces.',
                ),
                value: prefs.reduceVisualEffects,
                onChanged: prefsNotifier.setReduceVisualEffects,
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: const Text('High Contrast Borders'),
                value: prefs.highContrast,
                onChanged: prefsNotifier.setHighContrast,
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: const Text('Subtle Interaction Sounds'),
                subtitle: const Text(
                  'Optional quiet audio feedback for confirmed actions (off by default).',
                ),
                value: prefs.soundEnabled,
                onChanged: prefsNotifier.setSoundEnabled,
              ),
              ListTile(
                title: Text(
                  'Text Scale Factor (${prefs.textScalePref.toStringAsFixed(2)}x)',
                ),
                subtitle: Slider(
                  value: prefs.textScalePref,
                  min: 0.85,
                  max: 1.5,
                  divisions: 13,
                  onChanged: prefsNotifier.setTextScale,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SpatialGlassPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Offline Storage & Pending Sync Queue (${sync.pendingItems.length})',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: () async {
                  if (session.activeTenantId == null || session.uid == null)
                    return;
                  await ref
                      .read(localDatabaseProvider)
                      .clearCachedDataPreservingOutbox(
                        tenantId: session.activeTenantId!,
                        userUid: session.uid!,
                      );
                  await ref.read(syncOutboxProvider.notifier).refreshOutbox();
                  if (mounted)
                    setState(
                      () => _statusMsg = 'Cached snapshots cleared while preserving pending offline sync queue.',
                    );
                },
                child: const Text('Clear Cached Data (Keep Pending Queue)'),
              ),
              if (sync.pendingItems.isNotEmpty) ...[
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () =>
                      ref.read(syncOutboxProvider.notifier).syncNow(),
                  child: const Text('Retry Sync Now'),
                ),
                ...sync.pendingItems.map(
                  (i) => ListTile(
                    title: Text('${i.actionType} (${i.status})'),
                    subtitle: Text(i.lastError ?? i.endpointPath),
                    trailing: i.status == 'conflict' || i.status == 'failed'
                        ? TextButton(
                            onPressed: () => ref
                                .read(syncOutboxProvider.notifier)
                                .discardConflictItem(i.clientActionId),
                            child: const Text('Discard'),
                          )
                        : null,
                  ),
                ),
              ],
              if (_statusMsg != null) ...[
                const SizedBox(height: 8),
                Text(
                  _statusMsg!,
                  style: const TextStyle(color: DesignTokens.success),
                ),
              ],
            ],
          ),
        ),
      ],
    );

    return Scaffold(
      appBar: hideTopBar
          ? null
          : AppBar(title: const Text('Settings & Accessibility')),
      body: SpatialBackdropShell(
        child: isDesktop
            ? SpatialDesktopPageFrame(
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

/// S02: Support Tickets & Time-Limited Support Access Grants
class SupportAndGrantsScreen extends ConsumerStatefulWidget {
  const SupportAndGrantsScreen({super.key});

  @override
  ConsumerState<SupportAndGrantsScreen> createState() =>
      _SupportAndGrantsScreenState();
}

class _SupportAndGrantsScreenState
    extends ConsumerState<SupportAndGrantsScreen> {
  final _subjCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _grantUidCtrl = TextEditingController();
  final _grantReasonCtrl = TextEditingController();
  List<dynamic> _tickets = const [];
  List<dynamic> _grants = const [];

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  @override
  void dispose() {
    _subjCtrl.dispose();
    _descCtrl.dispose();
    _grantUidCtrl.dispose();
    _grantReasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .getJson(
            '/support/tickets',
            tenantId: ref.read(authSessionProvider).activeTenantId,
          );
      if (mounted) {
        setState(() {
          _tickets =
              (res['supportTickets'] ?? res['tickets']) as List<dynamic>? ??
              const [];
          _grants = res['platformSupportGrants'] as List<dynamic>? ?? const [];
        });
      }
    } catch (_) {}
  }

  Future<void> _submitTicket() async {
    if (_subjCtrl.text.trim().isEmpty) return;
    await ref
        .read(apiClientProvider)
        .postJson(
          '/support/tickets',
          tenantId: ref.read(authSessionProvider).activeTenantId,
          body: {
            'subject': _subjCtrl.text.trim(),
            'description': _descCtrl.text.trim(),
            'category': 'bug',
          },
        );
    _subjCtrl.clear();
    _descCtrl.clear();
    await _load();
  }

  Future<void> _issueGrant() async {
    if (_grantUidCtrl.text.trim().isEmpty ||
        _grantReasonCtrl.text.trim().isEmpty)
      return;
    await ref
        .read(apiClientProvider)
        .postJson(
          '/support/grants',
          tenantId: ref.read(authSessionProvider).activeTenantId,
          body: {
            'action': 'grant',
            'supportUid': _grantUidCtrl.text.trim(),
            'reason': _grantReasonCtrl.text.trim(),
            'scopeType': 'tenant',
            'permittedActions': ['support_tickets_read', 'platform_ops_read'],
            'hoursValid': 24,
          },
        );
    _grantUidCtrl.clear();
    _grantReasonCtrl.clear();
    await _load();
  }

  Future<void> _revokeGrant(String grantId) async {
    await ref
        .read(apiClientProvider)
        .postJson(
          '/support/grants',
          tenantId: ref.read(authSessionProvider).activeTenantId,
          body: {'action': 'revoke', 'grantId': grantId},
        );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final canManageGrants =
        ref
            .watch(authSessionProvider)
            .tenantContext
            ?.can('canManageSupportGrants') ??
        false;

    return SpatialSecondaryShell(
      title: canManageGrants
          ? 'Support & Access Grants'
          : 'My Support Requests',
      child: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          SpatialGlassPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Open Support Ticket',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _subjCtrl,
                  decoration: const InputDecoration(labelText: 'Subject *'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _descCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Details *'),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _submitTicket,
                  child: const Text('Submit Support Ticket'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ..._tickets.map((t) {
            final m = t as Map<String, dynamic>;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SpatialGlassPanel(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(m['subject']?.toString() ?? ''),
                  subtitle: Text(
                    '${humanizeLabel(m['status']?.toString() ?? 'open')} · ${humanizeLabel(m['category']?.toString() ?? 'general')}',
                  ),
                ),
              ),
            );
          }),
          if (canManageGrants) ...[
            const SizedBox(height: 16),
            SpatialGlassPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Time-Limited Platform Support Grants (Senior Pastor Only)',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _grantUidCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Support Operator UID *',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _grantReasonCtrl,
                    decoration: const InputDecoration(labelText: 'Reason *'),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _issueGrant,
                    child: const Text('Approve 24h Support Grant'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            ..._grants.map((g) {
              final m = g as Map<String, dynamic>;
              final revoked = m['revokedAt'] != null;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SpatialGlassPanel(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      '${m['supportUid']} · ${revoked ? 'Revoked' : 'Active'}',
                    ),
                    subtitle: Text(
                      '${m['reasonText'] ?? m['reason']} · Expires ${m['expiresAt']}',
                    ),
                    trailing: revoked
                        ? null
                        : TextButton(
                            onPressed: () => _revokeGrant(m['id'].toString()),
                            child: const Text('Revoke'),
                          ),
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

/// S03: Platform Admin Telemetry View
class PlatformAdminScreen extends ConsumerStatefulWidget {
  const PlatformAdminScreen({super.key});

  @override
  ConsumerState<PlatformAdminScreen> createState() =>
      _PlatformAdminScreenState();
}

class _PlatformAdminScreenState extends ConsumerState<PlatformAdminScreen> {
  Map<String, dynamic>? _ops;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .getJson(
            '/platform/ops',
            tenantId: ref.read(authSessionProvider).activeTenantId,
          );
      if (mounted) setState(() => _ops = res);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Platform Operations Telemetry')),
      body: Padding(
        padding: const EdgeInsets.all(DesignTokens.space16),
        child: _error != null
            ? ErrorRetryView(message: _error!, onRetry: _load)
            : Text(_ops?.toString() ?? 'Loading telemetry...'),
      ),
    );
  }
}

/// Workspace & Account Dashboard matching the bento profile & workspace overview design
class WorkspaceAccountScreen extends ConsumerWidget {
  const WorkspaceAccountScreen({super.key});

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'GW';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authSessionProvider);
    final ctx = session.tenantContext;
    final displayName = session.displayName ?? ctx?.primaryRole ?? 'Pastor';
    final email = session.email ?? 'admin@ghalyworld.org';
    final churchName = ctx?.name ?? 'GhalyWorld Church';
    final roleLabel = humanizeLabel(ctx?.primaryRole ?? 'member');
    final allBranches = ctx?.branches ?? const [];
    final isSenior = ctx?.isSeniorPastor ?? false;
    final authorizedIds = ctx?.authorizedBranchIds ?? const [];
    final branches = isSenior
        ? allBranches
        : allBranches.where((b) => authorizedIds.contains(b.id)).toList();
    final activeBranchName = session.selectedBranchId != null
        ? (branches
                  .where((b) => b.id == session.selectedBranchId)
                  .firstOrNull
                  ?.name ??
              'Selected Branch')
        : (branches.isNotEmpty ? branches.first.name : 'All Branches');

    final people = const <PersonItem>[];
    final totalMembers = people.length;
    final memberCount = people
        .where((p) => p.membershipStage == 'member')
        .length;
    final visitorCount = people
        .where((p) => p.membershipStage == 'returning_visitor')
        .length;
    final firstTimerCount = people
        .where((p) => p.membershipStage == 'first_timer')
        .length;

    final profileCard = SpatialGlassPanel(
      padding: EdgeInsets.zero,
      child: SizedBox(
        height: 270,
        child: Stack(
          children: [
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF1E3A5F), Color(0xFF141C2F)],
                  ),
                ),
                child: Center(
                  child: CircleAvatar(
                    radius: 44,
                    backgroundColor: const Color(0xFF10B981)
                        .withValues(alpha: 0.22),
                    child: Text(
                      _initials(displayName),
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 14,
              right: 14,
              bottom: 58,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.14),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        roleLabel,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 14,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          activeBranchName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: DesignTokens.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  InkWell(
                    onTap: () => context.push('/people'),
                    customBorder: const CircleBorder(),
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.14),
                      ),
                      child: const Icon(
                        LucideIcons.phone,
                        size: 15,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: () => context.push('/messages'),
                    customBorder: const CircleBorder(),
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.black.withValues(alpha: 0.55),
                      ),
                      child: const Icon(
                        LucideIcons.mail,
                        size: 15,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    final isDark = DesignTokens.isDark(context);

    final weeklyEngagementCard = SpatialGlassPanel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Weekly ministry hours',
            style: TextStyle(
              fontSize: 12,
              color: DesignTokens.inkMutedFor(context),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Text(
                '46 hours',
                style: DesignTokens.tabularStyle.copyWith(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: DesignTokens.ink(context),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF4ADE80).withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  '+0.5%',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: DesignTokens.accentGreenStrong,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 78,
            width: double.infinity,
            child: CustomPaint(painter: _SparklineTrendPainter()),
          ),
          const SizedBox(height: 8),
          const Text(
            'Includes Sunday, midweek & pastoral care hours',
            style: TextStyle(fontSize: 11, color: DesignTokens.inkMuted),
          ),
        ],
      ),
    );

    final dotMatrixCard = SpatialGlassPanel(
      padding: const EdgeInsets.all(16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stackSplit = constraints.maxWidth < 460;
          final leftChart = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: const Color(0xFF334155),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Icon(
                      LucideIcons.hourglass,
                      size: 15,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '86.5%',
                    style: DesignTokens.tabularStyle.copyWith(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: DesignTokens.ink(context),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF4ADE80).withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      '+4.2%',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: DesignTokens.accentGreenStrong,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                'avg attendance / week',
                style: TextStyle(
                  fontSize: 11.5,
                  color: DesignTokens.inkMutedFor(context),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 82,
                width: double.infinity,
                child: CustomPaint(
                  painter: _DotMatrixBarPainter(isDark: isDark),
                ),
              ),
              const SizedBox(height: 8),
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Wk 1',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: DesignTokens.inkMuted,
                    ),
                  ),
                  Text(
                    'Wk 12',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: DesignTokens.inkMuted,
                    ),
                  ),
                ],
              ),
            ],
          );

          final rightSplit = Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: const Color(0xFF1E3A5F).withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E3A5F),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Icon(
                            LucideIcons.church,
                            size: 15,
                            color: Colors.white70,
                          ),
                          Text(
                            '+2.6%',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF4ADE80),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 8),
                      Text(
                        '80%',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        'In-person',
                        style: TextStyle(fontSize: 11.5, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Icon(
                            LucideIcons.globe,
                            size: 15,
                            color: Color(0xFF0F172A),
                          ),
                          Text(
                            '+2.6%',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF16A34A),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 8),
                      Text(
                        '20%',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      Text(
                        'Online stream',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF334155),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );

          if (stackSplit) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [leftChart, const SizedBox(height: 14), rightSplit],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(flex: 6, child: leftChart),
              const SizedBox(width: 14),
              Expanded(flex: 4, child: rightSplit),
            ],
          );
        },
      ),
    );

    final trackPeopleCard = SpatialGlassPanel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total people',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: DesignTokens.inkMutedFor(context),
                      ),
                    ),
                    Text(
                      'Track your church',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: DesignTokens.ink(context),
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: () => context.push('/people'),
                customBorder: const CircleBorder(),
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: DesignTokens.glassOverlay(context, 0.08),
                  ),
                  child: Icon(
                    LucideIcons.chevronRight,
                    size: 16,
                    color: DesignTokens.ink(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 116,
            child: CustomPaint(
              painter: _SemiCircleGaugePainter(isDark: isDark),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.only(top: 32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$totalMembers',
                        style: DesignTokens.tabularStyle.copyWith(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: DesignTokens.ink(context),
                        ),
                      ),
                      Text(
                        'Directory records',
                        style: TextStyle(
                          fontSize: 11,
                          color: DesignTokens.inkMutedFor(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          _LegendCountRow(
            color: const Color(0xFF4ADE80),
            label: 'Members',
            count: '$memberCount',
          ),
          const SizedBox(height: 6),
          _LegendCountRow(
            color: const Color(0xFF38BDF8),
            label: 'Regular Visitors',
            count: '$visitorCount',
          ),
          const SizedBox(height: 6),
          _LegendCountRow(
            color: DesignTokens.glassOverlay(context, 0.35),
            label: 'First-Timers',
            count: '$firstTimerCount',
          ),
        ],
      ),
    );

    final outreachBarsCard = SpatialGlassPanel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Shepherding stats',
            style: TextStyle(
              fontSize: 11.5,
              color: DesignTokens.inkMutedFor(context),
            ),
          ),
          Text(
            'Care & Follow-Up',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: DesignTokens.ink(context),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const CircleAvatar(
                radius: 22,
                backgroundColor: Color(0xFF1E3A5F),
                child: Text(
                  'KM',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const CircleAvatar(
                radius: 22,
                backgroundColor: Color(0xFF065F46),
                child: Text(
                  'AB',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => context.push('/care'),
                  child: Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E3A5F),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          LucideIcons.heartHandshake,
                          size: 15,
                          color: Colors.white,
                        ),
                        SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Care Queue',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  '86% Completed',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: DesignTokens.ink(context),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '14% Open',
                style: TextStyle(
                  fontSize: 11.5,
                  color: DesignTokens.inkMutedFor(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var i = 0; i < 14; i++)
                Expanded(
                  child: Container(
                    height: 32,
                    margin: EdgeInsets.only(right: i == 13 ? 0 : 4),
                    decoration: BoxDecoration(
                      color: i < 11
                          ? const Color(0xFF4ADE80)
                          : DesignTokens.glassOverlay(context, 0.14),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          const Wrap(
            spacing: 12,
            children: [
              _LegendCountRow(
                color: Color(0xFF4ADE80),
                label: 'Completed',
                count: '',
              ),
              _LegendCountRow(
                color: Color(0xFF64748B),
                label: 'Pending 48h',
                count: '',
              ),
            ],
          ),
        ],
      ),
    );

    final rightSidebarCard = SpatialGlassPanel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Active workspace',
            style: TextStyle(
              fontSize: 11.5,
              color: DesignTokens.inkMutedFor(context),
            ),
          ),
          Text(
            'Branches & Access',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: DesignTokens.ink(context),
            ),
          ),
          const SizedBox(height: 12),
          for (
            var i = 0;
            i < (branches.isEmpty ? 1 : branches.length);
            i++
          ) ...[
            Builder(
              builder: (context) {
                final bName = branches.isEmpty ? churchName : branches[i].name;
                final isSelected =
                    branches.isEmpty ||
                    session.selectedBranchId == null ||
                    branches[i].id == session.selectedBranchId;
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? DesignTokens.accentGreen.withValues(alpha: 0.16)
                        : DesignTokens.glassOverlay(context, 0.04),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isSelected
                          ? DesignTokens.accentGreenStrong.withValues(
                              alpha: 0.45,
                            )
                          : DesignTokens.borderFor(context),
                    ),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: const Color(0xFF1E3A5F),
                        child: Text(
                          _initials(bName),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              bName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: DesignTokens.ink(context),
                              ),
                            ),
                            Text(
                              email,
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
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? DesignTokens.accentGreen
                              : DesignTokens.glassOverlay(context, 0.08),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          isSelected ? '• Active' : '• Ready',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: isSelected
                                ? DesignTokens.accentGreenInk
                                : DesignTokens.inkMutedFor(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
          const SizedBox(height: 10),
          // Bottom Dark Summary Card matching reference "$2.540.00" card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF1E3A5F), Color(0xFF132238)],
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF4ADE80),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Workspace',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF052E16),
                        ),
                      ),
                      Flexible(
                        child: Text(
                          churchName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF052E16),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Role',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF334155),
                        ),
                      ),
                      Text(
                        roleLabel,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        InkWell(
                          onTap: () => context.push('/settings'),
                          customBorder: const CircleBorder(),
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: 0.14),
                            ),
                            child: const Icon(
                              LucideIcons.settings,
                              size: 15,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        InkWell(
                          onTap: () => context.push('/support'),
                          customBorder: const CircleBorder(),
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Color(0xFF4ADE80),
                            ),
                            child: const Icon(
                              LucideIcons.lifeBuoy,
                              size: 15,
                              color: Color(0xFF052E16),
                            ),
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text(
                          'Branches',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: Colors.white70,
                          ),
                        ),
                        Text(
                          '${branches.isEmpty ? 1 : branches.length} Active',
                          style: DesignTokens.tabularStyle.copyWith(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final width = MediaQuery.sizeOf(context).width;
    final hideTopBar = width >= 840;
    final isDesktop = width >= 960;

    final bodyContent = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top Greeting & Action Pills Header
        Wrap(
          spacing: 12,
          runSpacing: 10,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (hideTopBar) ...[
                  IconButton(
                    tooltip: 'Back',
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: Icon(
                      LucideIcons.arrowLeft,
                      color: DesignTokens.ink(context),
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Workspace > Account',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: DesignTokens.inkMutedFor(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Good morning, $displayName',
                      style: TextStyle(
                        fontSize: TypographyTokens.clampFontSize(
                          context,
                          min: 19,
                          vw: 2.2,
                          max: 26,
                        ),
                        fontWeight: FontWeight.w800,
                        color: DesignTokens.ink(context),
                        letterSpacing: -0.4,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (isSenior)
                  OutlinedButton.icon(
                    onPressed: () => context.push('/branches'),
                    icon: const Icon(LucideIcons.building2, size: 14),
                    label: const Text('Branches'),
                  ),
                OutlinedButton.icon(
                  onPressed: () => context.push('/support'),
                  icon: const Icon(LucideIcons.lifeBuoy, size: 14),
                  label: const Text('Support'),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF4ADE80),
                    foregroundColor: const Color(0xFF052E16),
                  ),
                  onPressed: () => context.push('/settings'),
                  icon: const Icon(LucideIcons.settings, size: 14),
                  label: const Text('Account Settings'),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Responsive 3-Column Bento Grid
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= 1060) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: Column(
                      children: [
                        profileCard,
                        const SizedBox(height: 14),
                        weeklyEngagementCard,
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    flex: 5,
                    child: Column(
                      children: [
                        dotMatrixCard,
                        const SizedBox(height: 14),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: trackPeopleCard),
                            const SizedBox(width: 14),
                            Expanded(child: outreachBarsCard),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(flex: 3, child: rightSidebarCard),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                profileCard,
                const SizedBox(height: 14),
                dotMatrixCard,
                const SizedBox(height: 14),
                trackPeopleCard,
                const SizedBox(height: 14),
                outreachBarsCard,
                const SizedBox(height: 14),
                weeklyEngagementCard,
                const SizedBox(height: 14),
                rightSidebarCard,
              ],
            );
          },
        ),
      ],
    );

    return Scaffold(
      appBar: hideTopBar
          ? null
          : AppBar(title: const Text('Workspace & Account')),
      body: SpatialBackdropShell(
        child: isDesktop
            ? SpatialDesktopPageFrame(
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

class _LegendCountRow extends StatelessWidget {
  final Color color;
  final String label;
  final String count;

  const _LegendCountRow({
    required this.color,
    required this.label,
    required this.count,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: count.isEmpty ? MainAxisSize.min : MainAxisSize.max,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        if (count.isEmpty)
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: DesignTokens.inkMutedFor(context),
            ),
          )
        else ...[
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: DesignTokens.inkMutedFor(context),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$count records',
            style: DesignTokens.tabularStyle.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: DesignTokens.ink(context),
            ),
          ),
        ],
      ],
    );
  }
}

class _DotMatrixBarPainter extends CustomPainter {
  final bool isDark;

  const _DotMatrixBarPainter({this.isDark = true});

  @override
  void paint(Canvas canvas, Size size) {
    const cols = 14;
    const maxDots = 5;
    final heights = [2, 4, 2, 1, 5, 3, 2, 4, 2, 3, 5, 4, 2, 3];
    final colStep = size.width / cols;
    final rowStep = size.height / maxDots;
    final activePaint = Paint()..color = DesignTokens.accentGreenStrong;
    final mutedPaint = Paint()
      ..color = isDark
          ? Colors.white.withValues(alpha: 0.14)
          : const Color(0xFF0F172A).withValues(alpha: 0.12);

    for (var c = 0; c < cols; c++) {
      final h = heights[c];
      for (var r = 0; r < maxDots; r++) {
        final cx = colStep * (c + 0.5);
        final cy = size.height - rowStep * (r + 0.5);
        canvas.drawCircle(
          Offset(cx, cy),
          4.0,
          r < h ? activePaint : mutedPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DotMatrixBarPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

class _SemiCircleGaugePainter extends CustomPainter {
  final bool isDark;

  const _SemiCircleGaugePainter({this.isDark = true});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height - 10);
    final radius = (size.width / 2).clamp(40.0, 96.0);
    const stroke = 18.0;

    final p1 = Paint()
      ..color = const Color(0xFF4ADE80)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;
    final p2 = Paint()
      ..color = const Color(0xFF38BDF8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    final p3 = Paint()
      ..color = isDark
          ? Colors.white.withValues(alpha: 0.18)
          : const Color(0xFF0F172A).withValues(alpha: 0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;

    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawArc(rect, 3.14159, 1.45, false, p1);
    canvas.drawArc(rect, 3.14159 + 1.52, 0.95, false, p2);
    canvas.drawArc(rect, 3.14159 + 2.54, 0.60, false, p3);
  }

  @override
  bool shouldRepaint(covariant _SemiCircleGaugePainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

class _SparklineTrendPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final pts = [
      Offset(0, size.height * 0.72),
      Offset(size.width * 0.18, size.height * 0.55),
      Offset(size.width * 0.36, size.height * 0.62),
      Offset(size.width * 0.55, size.height * 0.30),
      Offset(size.width * 0.75, size.height * 0.48),
      Offset(size.width, size.height * 0.25),
    ];

    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      final prev = pts[i - 1];
      final curr = pts[i];
      final midX = (prev.dx + curr.dx) / 2;
      path.cubicTo(midX, prev.dy, midX, curr.dy, curr.dx, curr.dy);
    }

    final linePaint = Paint()
      ..color = DesignTokens.accentGreenStrong
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4;
    canvas.drawPath(path, linePaint);

    canvas.drawCircle(pts[3], 5.0, Paint()..color = DesignTokens.accentGreen);
    canvas.drawCircle(
      pts[3],
      3.0,
      Paint()..color = DesignTokens.accentGreenInk,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
