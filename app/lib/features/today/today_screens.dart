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
import 'first_login_setup_dialog.dart';
import 'role_dashboard_sections.dart';
import 'senior_pastor_oversight_sections.dart';

/// T01: Role-aware Today Home Screen
class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  bool _loading = true;
  bool _promptedFirstLoginSetup = false;
  String? _error;
  Map<String, dynamic>? _data;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  void _maybeShowFirstLoginSetup(Map<String, dynamic> res) {
    if (_promptedFirstLoginSetup || !mounted) return;
    final ctx = ref.read(authSessionProvider).tenantContext;
    final isSenior = ctx?.isSeniorPastor ?? false;
    final done =
        (ctx?.firstLoginSetupCompleted ?? true) ||
        res['firstLoginSetupCompleted'] == true;
    if (!isSenior || done) return;

    _promptedFirstLoginSetup = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => FirstLoginSetupDialog(onCompleted: _load),
      );
    });
  }

  Future<void> _load() async {
    final session = ref.read(authSessionProvider);
    setState(() {
      _loading = true;
      _error = null;
    });

    final tenantId = session.activeTenantId;
    final uid = session.uid ?? 'anon';
    if (tenantId == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'No active church workspace selected.';
        });
      }
      return;
    }

    final cacheKey = 'today:$tenantId:${session.selectedBranchId ?? "all"}';
    try {
      final res = await ref
          .read(apiClientProvider)
          .getJson(
            '/today',
            tenantId: tenantId,
            query: {
              if (session.selectedBranchId != null)
                'branchId': session.selectedBranchId!,
            },
          );
      try {
        await ref
            .read(localDatabaseProvider)
            .putSnapshot(
              cacheKey: cacheKey,
              tenantId: tenantId,
              userUid: uid,
              payload: res,
            );
      } catch (_) {
        debugPrint(
          '[TodayScreen] Snapshot cache write failed; displaying live dashboard data.',
        );
      }
      if (mounted) {
        setState(() {
          _data = res;
          _loading = false;
        });
        _maybeShowFirstLoginSetup(res);
      }
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        Map<String, dynamic>? cached;
        try {
          cached = await ref
              .read(localDatabaseProvider)
              .getSnapshot(
                cacheKey: cacheKey,
                tenantId: tenantId,
                userUid: uid,
              );
        } catch (_) {
          debugPrint(
            '[TodayScreen] Snapshot cache read failed while handling an API outage.',
          );
        }
        if (cached != null && mounted) {
          setState(() {
            _data = cached;
            _loading = false;
          });
          return;
        }
      }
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

  @override
  Widget build(BuildContext context) {
    ref.listen<AuthSessionState>(authSessionProvider, (prev, next) {
      if (prev?.activeTenantId != next.activeTenantId ||
          prev?.selectedBranchId != next.selectedBranchId) {
        unawaited(_load());
      }
    });

    final session = ref.watch(authSessionProvider);
    final ctx = session.tenantContext;
    final canCare = ctx?.can('canViewCareQueue') ?? false;
    final canOversight = ctx?.can('canViewOversight') ?? false;
    final canFinance = ctx?.can('canAccessFinance') ?? false;

    final metricsMap = (_data?['metrics'] as Map<String, dynamic>?) ?? const {};
    final urgentList = canCare
        ? (_data?['urgentCareQueue'] as List<dynamic>? ?? const [])
              .map((e) => CareCaseItem.fromJson(e as Map<String, dynamic>))
              .toList()
        : <CareCaseItem>[];
    final upcomingList =
        (_data?['upcomingActivities'] as List<dynamic>? ?? const [])
            .map((e) => ActivityItem.fromJson(e as Map<String, dynamic>))
            .toList();
    final assignedTasks =
        (_data?['assignedServiceTasks'] as List<dynamic>? ?? const [])
            .map((e) => AssignedServiceTask.fromJson(e as Map<String, dynamic>))
            .toList();
    final reportOversight = canOversight
        ? (_data?['serviceReportOversight'] as List<dynamic>? ?? const [])
              .map(
                (e) => ServiceReportOversightItem.fromJson(
                  e as Map<String, dynamic>,
                ),
              )
              .toList()
        : <ServiceReportOversightItem>[];

    final parsedMetrics = <String, MetricPayload>{
      for (final k in const [
        'workCompleted',
        'firstTimer48h',
        'uniqueAttendance',
        'financeSummary',
      ])
        if (metricsMap[k] is Map<String, dynamic> &&
            ((k == 'financeSummary' && canFinance) ||
                (k != 'financeSummary' && canOversight)))
          k: MetricPayload.fromJson(metricsMap[k] as Map<String, dynamic>),
    };

    final overdueCount = urgentList.where((c) => c.bucket == 'overdue').length;
    final pendingTasksCount = assignedTasks
        .where(
          (t) =>
              t.sectionStatus != 'complete' && t.sectionStatus != 'submitted',
        )
        .length;
    final pendingReportsCount = reportOversight
        .where((o) => o.overallStatus != 'complete')
        .length;

    final width = MediaQuery.sizeOf(context).width;
    final hideTopBar = width >= 840;
    final isDesktop = width >= 960;

    return Scaffold(
      appBar: hideTopBar
          ? null
          : AppBar(
              title: Text(ctx?.name ?? 'Today'),
              actions: [
                IconButton(
                  tooltip: 'Notifications',
                  onPressed: () => context.push('/notifications'),
                  icon: urgentList.isNotEmpty
                      ? Badge(
                          backgroundColor: const Color(0xFFFF3B5C),
                          label: Text('${urgentList.length}'),
                          child: const Icon(LucideIcons.bell),
                        )
                      : const Icon(LucideIcons.bell),
                ),
                IconButton(
                  tooltip: 'Log Out',
                  onPressed: () async {
                    await ref.read(authSessionProvider.notifier).signOut();
                    if (context.mounted) context.go('/');
                  },
                  icon: const Icon(LucideIcons.logOut),
                ),
              ],
            ),
      body: SpatialBackdropShell(
        child: isDesktop
            ? LayoutBuilder(
                builder: (context, viewport) => RefreshIndicator(
                  onRefresh: _load,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(10, 18, 20, 40),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: (viewport.maxHeight - 58).clamp(
                          0.0,
                          double.infinity,
                        ),
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1680),
                          child: _loading
                              ? const SpatialDashboardSkeleton()
                              : (_error != null
                                    ? ErrorRetryView(
                                        message: _error!,
                                        onRetry: _load,
                                      )
                                    : (canOversight &&
                                          _data?['pastoralOversight']
                                              is Map<String, dynamic>)
                                    ? Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          SeniorPastorOversightSections(
                                            oversight:
                                                _data!['pastoralOversight']
                                                    as Map<String, dynamic>,
                                            canManageLeadership:
                                                (ctx?.isSeniorPastor ??
                                                    false) ||
                                                (ctx?.can(
                                                      'canManageRolesAndHandover',
                                                    ) ??
                                                    false),
                                            canAccessFinance: canFinance,
                                            isSeniorPastor:
                                                ctx?.isSeniorPastor ?? false,
                                            onSelectBranch: (bId) => ref
                                                .read(
                                                  authSessionProvider.notifier,
                                                )
                                                .selectScope(
                                                  branchId: bId.isEmpty
                                                      ? null
                                                      : bId,
                                                ),
                                            onDataChanged: _load,
                                          ),
                                          const SizedBox(height: 18),
                                          Center(
                                            child: SpatialBottomScopeBar(
                                              onQuickAdd: () =>
                                                  context.go('/activities'),
                                            ),
                                          ),
                                        ],
                                      )
                                    : (_data?['roleDashboard']
                                          is Map<String, dynamic>)
                                    ? Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          RoleDashboardSections(
                                            roleDashboard:
                                                _data!['roleDashboard']
                                                    as Map<String, dynamic>,
                                          ),
                                          const SizedBox(height: 18),
                                          Center(
                                            child: SpatialBottomScopeBar(
                                              onQuickAdd: () =>
                                                  context.go('/activities'),
                                            ),
                                          ),
                                        ],
                                      )
                                    : _buildDesktopSpatialBento(
                                        context,
                                        ctx: ctx,
                                        parsedMetrics: parsedMetrics,
                                        urgentList: urgentList,
                                        upcomingList: upcomingList,
                                        assignedTasks: assignedTasks,
                                        reportOversight: reportOversight,
                                        overdueCount: overdueCount,
                                        pendingTasksCount: pendingTasksCount,
                                        pendingReportsCount:
                                            pendingReportsCount,
                                      )),
                        ),
                      ),
                    ),
                  ),
                ),
              )
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    hideTopBar ? 16 : 10,
                    16,
                    112,
                  ),
                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1280),
                        child: _loading
                            ? const SpatialDashboardSkeleton()
                            : (_error != null
                                  ? ErrorRetryView(
                                      message: _error!,
                                      onRetry: _load,
                                    )
                                  : (canOversight &&
                                        _data?['pastoralOversight']
                                            is Map<String, dynamic>)
                                  ? SeniorPastorOversightSections(
                                      oversight:
                                          _data!['pastoralOversight']
                                              as Map<String, dynamic>,
                                      canManageLeadership:
                                          (ctx?.isSeniorPastor ?? false) ||
                                          (ctx?.can(
                                                'canManageRolesAndHandover',
                                              ) ??
                                              false),
                                      canAccessFinance: canFinance,
                                      isSeniorPastor:
                                          ctx?.isSeniorPastor ?? false,
                                      onSelectBranch: (bId) => ref
                                          .read(authSessionProvider.notifier)
                                          .selectScope(
                                            branchId: bId.isEmpty ? null : bId,
                                          ),
                                      onDataChanged: _load,
                                    )
                                  : (_data?['roleDashboard']
                                        is Map<String, dynamic>)
                                  ? RoleDashboardSections(
                                      roleDashboard:
                                          _data!['roleDashboard']
                                              as Map<String, dynamic>,
                                    )
                                  : Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        _buildRightDialCard(
                                          context,
                                          ctx: ctx,
                                          parsedMetrics: parsedMetrics,
                                          urgentCount: urgentList.length,
                                        ),
                                        if ((ctx?.can('canViewOversight') ??
                                                true) ||
                                            (ctx?.can('canAccessFinance') ??
                                                false)) ...[
                                          const SizedBox(height: 14),
                                          _buildConsolidatedMetricsCard(
                                            context,
                                            ctx: ctx,
                                            parsedMetrics: parsedMetrics,
                                            assignedTasks: assignedTasks,
                                            reportOversight: reportOversight,
                                          ),
                                        ],
                                        if (parsedMetrics.isNotEmpty) ...[
                                          const SizedBox(height: 14),
                                          Wrap(
                                            spacing: 10,
                                            runSpacing: 10,
                                            children: [
                                              for (final entry
                                                  in parsedMetrics.entries.take(
                                                    3,
                                                  ))
                                                _CompactSpatialKpiCard(
                                                  metricKey: entry.key,
                                                  metric: entry.value,
                                                  animationIndex: 2,
                                                  onTap: () => context.go(
                                                    entry.value.drilldownRoute,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ],
                                        const SizedBox(height: 14),
                                        _buildUndoneActivitiesCard(
                                          context,
                                          urgentList: urgentList,
                                          assignedTasks: assignedTasks,
                                          reportOversight: reportOversight,
                                          upcomingList: upcomingList,
                                          overdueCount: overdueCount,
                                        ),
                                        const SizedBox(height: 14),
                                        _buildStatusActionRow(
                                          context,
                                          ctx: ctx,
                                          urgentCount: urgentList.length,
                                          overdueCount: overdueCount,
                                          pendingTasksCount: pendingTasksCount,
                                          pendingReportsCount:
                                              pendingReportsCount,
                                        ),
                                        const SizedBox(height: 14),
                                        _buildCompactUpcomingCard(
                                          context,
                                          upcomingList: upcomingList,
                                        ),
                                      ],
                                    )),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildDesktopSpatialBento(
    BuildContext context, {
    required TenantContextModel? ctx,
    required Map<String, MetricPayload> parsedMetrics,
    required List<CareCaseItem> urgentList,
    required List<ActivityItem> upcomingList,
    required List<AssignedServiceTask> assignedTasks,
    required List<ServiceReportOversightItem> reportOversight,
    required int overdueCount,
    required int pendingTasksCount,
    required int pendingReportsCount,
  }) {
    final kpiEntries = parsedMetrics.entries.take(3).toList();

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.bottomCenter,
      children: [
        SpatialGlassPanel(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 38),
          borderRadius: 32,
          animationIndex: 0,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Left 2/3 Bento Pane matching Spatial UI reference
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Row 1: Two equal-height hero cards (Undone Activities + Bar Chart)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 312),
                            child: _buildUndoneActivitiesCard(
                              context,
                              urgentList: urgentList,
                              assignedTasks: assignedTasks,
                              reportOversight: reportOversight,
                              upcomingList: upcomingList,
                              overdueCount: overdueCount,
                            ),
                          ),
                        ),
                        if ((ctx?.can('canViewOversight') ?? true) ||
                            (ctx?.can('canAccessFinance') ?? false)) ...[
                          const SizedBox(width: 16),
                          Expanded(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 312),
                              child: _buildConsolidatedMetricsCard(
                                context,
                                ctx: ctx,
                                parsedMetrics: parsedMetrics,
                                assignedTasks: assignedTasks,
                                reportOversight: reportOversight,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 16),
                    // Row 2: Three equal-width, equal-height KPI cards
                    if (kpiEntries.isNotEmpty) ...[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (var i = 0; i < kpiEntries.length; i++) ...[
                            if (i > 0) const SizedBox(width: 16),
                            Expanded(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minHeight: 120,
                                ),
                                child: _CompactSpatialKpiCard(
                                  metricKey: kpiEntries[i].key,
                                  metric: kpiEntries[i].value,
                                  animationIndex: i + 2,
                                  onTap: () => context.go(
                                    kpiEntries[i].value.drilldownRoute,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                    // Row 3: Role-permitted Red/Green Status cards
                    _buildStatusActionRow(
                      context,
                      ctx: ctx,
                      urgentCount: urgentList.length,
                      overdueCount: overdueCount,
                      pendingTasksCount: pendingTasksCount,
                      pendingReportsCount: pendingReportsCount,
                      verticalCards: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              // Right 1/3 Dial + Bottom Upcoming Card matching Spatial UI reference
              Expanded(
                flex: 1,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildRightDialCard(
                      context,
                      ctx: ctx,
                      parsedMetrics: parsedMetrics,
                      urgentCount: urgentList.length,
                    ),
                    const SizedBox(height: 16),
                    _buildCompactUpcomingCard(
                      context,
                      upcomingList: upcomingList,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Positioned(
          bottom: -22,
          child: SpatialBottomScopeBar(
            onQuickAdd: () => context.go('/activities'),
          ),
        ),
      ],
    );
  }

  Widget _buildStatusActionRow(
    BuildContext context, {
    TenantContextModel? ctx,
    required int urgentCount,
    required int overdueCount,
    required int pendingTasksCount,
    required int pendingReportsCount,
    bool verticalCards = false,
  }) {
    final canCare = ctx?.can('canViewCareQueue') ?? true;
    final canOversight = ctx?.can('canViewOversight') ?? true;
    final canTasks =
        (ctx?.can('canManageActivities') ?? true) ||
        (ctx?.can('canCoordinateServiceReport') ?? true) ||
        (ctx?.can('canTakeAttendance') ?? true);

    final items = [
      if (canCare)
        (
          icon: LucideIcons.phoneCall,
          label: '48h Calls',
          count: urgentCount,
          done: 'Done',
          pending: '$urgentCount calls',
          onTap: () => context.go('/care'),
        ),
      if (canCare)
        (
          icon: LucideIcons.alertCircle,
          label: 'Overdue',
          count: overdueCount,
          done: 'Clear',
          pending: '$overdueCount due',
          onTap: () => context.go('/care'),
        ),
      if (canTasks)
        (
          icon: LucideIcons.clipboardCheck,
          label: 'Tasks',
          count: pendingTasksCount,
          done: 'Done',
          pending: '$pendingTasksCount open',
          onTap: () => context.go('/activities'),
        ),
      if (canOversight)
        (
          icon: LucideIcons.fileBarChart,
          label: 'Reports',
          count: pendingReportsCount,
          done: 'Complete',
          pending: '$pendingReportsCount pending',
          onTap: () => context.push('/oversight'),
        ),
    ];

    if (items.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final fourCols = constraints.maxWidth >= 520;
        if (fourCols) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const SizedBox(width: 16),
                Expanded(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: verticalCards ? 132 : 0,
                    ),
                    child: StatusBadgeIconTile(
                      compact: !verticalCards,
                      vertical: verticalCards,
                      icon: items[i].icon,
                      label: items[i].label,
                      pendingCount: items[i].count,
                      doneSubtitle: items[i].done,
                      pendingSubtitle: items[i].pending,
                      onTap: items[i].onTap,
                    ),
                  ),
                ),
              ],
            ],
          );
        }
        final tileWidth = (constraints.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final it in items)
              SizedBox(
                width: tileWidth,
                child: StatusBadgeIconTile(
                  compact: true,
                  icon: it.icon,
                  label: it.label,
                  pendingCount: it.count,
                  doneSubtitle: it.done,
                  pendingSubtitle: it.pending,
                  onTap: it.onTap,
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildRightDialCard(
    BuildContext context, {
    required TenantContextModel? ctx,
    required Map<String, MetricPayload> parsedMetrics,
    required int urgentCount,
  }) {
    final careMetric = parsedMetrics['firstTimer48h'];
    final workMetric = parsedMetrics['workCompleted'];
    final dialMetric = (careMetric?.percentage != null)
        ? careMetric
        : (workMetric?.percentage != null ? workMetric : null);
    final pct = dialMetric?.percentage ?? (urgentCount == 0 ? 100.0 : 0.0);
    final dialColor = pct >= 85
        ? DesignTokens.primary
        : (pct >= 55 ? DesignTokens.warning : const Color(0xFFFF3B5C));
    final nowLocal = TimeOfDay.fromDateTime(DateTime.now()).format(context);

    return SpatialGlassPanel(
      padding: const EdgeInsets.all(18),
      animationIndex: 1,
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
                      nowLocal,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: DesignTokens.ink(context),
                      ),
                    ),
                    Text(
                      ctx?.name ?? 'Church',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: DesignTokens.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Notifications',
                onPressed: () => context.push('/notifications'),
                icon: urgentCount > 0
                    ? Badge(
                        backgroundColor: const Color(0xFFFF3B5C),
                        label: Text('$urgentCount'),
                        child: const Icon(LucideIcons.bell, size: 19),
                      )
                    : const Icon(LucideIcons.bell, size: 19),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if ((ctx?.can('canViewCareQueue') ?? true) ||
              (ctx?.can('canViewOversight') ?? true))
            Center(
              child: SpatialCircularGauge(
                progress: (pct / 100.0).clamp(0.0, 1.0),
                valueText: '${pct.round()}%',
                label: '48h Follow-Up',
                sublabel: dialMetric != null
                    ? '${dialMetric.numerator}/${dialMetric.denominator ?? dialMetric.numerator}'
                    : null,
                activeColor: dialColor,
                size: 186,
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: DesignTokens.glassOverlay(context, 0.05),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: DesignTokens.borderFor(context)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ctx?.primaryRole.replaceAll('_', ' ').toUpperCase() ??
                        'MEMBER',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: DesignTokens.accentGreenStrong,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Your permitted schedule, duties, messages & resources.',
                    style: TextStyle(
                      fontSize: 13,
                      color: DesignTokens.inkMutedFor(context),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 16),
          Row(
            children: [
              if (ctx?.can('canRegisterFirstTimer') ?? false) ...[
                Expanded(
                  child: _QuickIconBox(
                    icon: LucideIcons.userPlus,
                    label: 'Visitor',
                    active: true,
                    onTap: () => context.push('/people/add-first-timer'),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              if (ctx?.can('canViewCareQueue') ?? false) ...[
                Expanded(
                  child: _QuickIconBox(
                    icon: LucideIcons.phoneCall,
                    label: 'Care',
                    onTap: () => context.go('/care'),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              if (ctx?.can('canAccessFinance') ?? false) ...[
                Expanded(
                  child: _QuickIconBox(
                    icon: LucideIcons.wallet,
                    label: 'Finance',
                    onTap: () => context.push('/finance/record'),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              if (ctx?.can('canManageActivities') ?? false)
                Expanded(
                  child: _QuickIconBox(
                    icon: LucideIcons.calendarPlus,
                    label: 'Activity',
                    onTap: () => context.push('/activities/create'),
                  ),
                )
              else if (ctx?.can('canPublishSermons') ?? false)
                Expanded(
                  child: _QuickIconBox(
                    icon: LucideIcons.video,
                    label: 'Sermons',
                    onTap: () => context.push('/modules'),
                  ),
                )
              else
                Expanded(
                  child: _QuickIconBox(
                    icon: LucideIcons.calendar,
                    label: 'Schedule',
                    onTap: () => context.go('/activities'),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCompactUpcomingCard(
    BuildContext context, {
    required List<ActivityItem> upcomingList,
  }) {
    final next = upcomingList.isNotEmpty ? upcomingList.first : null;
    return SpatialGlassPanel(
      padding: const EdgeInsets.all(16),
      animationIndex: 5,
      onTap: next != null
          ? () => context.push('/activities/${next.id}')
          : () => context.go('/activities'),
      child: next == null
          ? const Row(
              children: [
                Icon(
                  LucideIcons.calendar,
                  size: 18,
                  color: DesignTokens.inkMuted,
                ),
                SizedBox(width: 10),
                Text(
                  'No upcoming activities',
                  style: TextStyle(color: DesignTokens.inkMuted),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: DesignTokens.softSurface,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        LucideIcons.calendar,
                        size: 18,
                        color: DesignTokens.primaryPressed,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            next.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: DesignTokens.ink(context),
                            ),
                          ),
                          Text(
                            '${next.localStartTime ?? next.mode.replaceAll('_', ' ')} · ${next.timezone}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: DesignTokens.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () =>
                            context.push('/activities/${next.id}/attendance'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          minimumSize: const Size(0, 36),
                        ),
                        child: const Text(
                          'Attendance',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => context.push(
                          '/activities/${next.id}/sunday-report',
                        ),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          minimumSize: const Size(0, 36),
                        ),
                        child: const Text(
                          'Report',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
    );
  }

  Widget _buildConsolidatedMetricsCard(
    BuildContext context, {
    required TenantContextModel? ctx,
    required Map<String, MetricPayload> parsedMetrics,
    required List<AssignedServiceTask> assignedTasks,
    required List<ServiceReportOversightItem> reportOversight,
  }) {
    final bars = <SpatialBarItem>[];
    final work = parsedMetrics['workCompleted'];
    final care = parsedMetrics['firstTimer48h'];
    if (work?.percentage != null) {
      bars.add(
        SpatialBarItem(
          label: 'Work %',
          value: work!.percentage!,
          highlighted: (work.percentage ?? 0) >= (care?.percentage ?? 0),
          onTap: () => context.go(work.drilldownRoute),
        ),
      );
    }
    if (care?.percentage != null) {
      bars.add(
        SpatialBarItem(
          label: '48h %',
          value: care!.percentage!,
          highlighted: (care.percentage ?? 0) > (work?.percentage ?? 0),
          onTap: () => context.go(care.drilldownRoute),
        ),
      );
    }
    if (assignedTasks.isNotEmpty) {
      final doneTasks = assignedTasks
          .where(
            (t) =>
                t.sectionStatus == 'complete' || t.sectionStatus == 'submitted',
          )
          .length;
      bars.add(
        SpatialBarItem(
          label: 'Tasks %',
          value: (doneTasks / assignedTasks.length) * 100.0,
          onTap: () => context.go('/activities'),
        ),
      );
    }
    if (reportOversight.isNotEmpty) {
      final completeReports = reportOversight
          .where((o) => o.overallStatus == 'complete')
          .length;
      bars.add(
        SpatialBarItem(
          label: 'Reports %',
          value: (completeReports / reportOversight.length) * 100.0,
          onTap: () => context.push('/oversight'),
        ),
      );
    }

    return SpatialGlassPanel(
      title: 'Church Metrics Snapshot',
      icon: LucideIcons.barChart3,
      animationIndex: 1,
      trailing: TextButton(
        onPressed: () => context.push('/oversight'),
        child: const Text('Oversight'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (bars.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: SpatialPillBarChart(
                bars: bars,
                height: 174,
                unitLabel: '%',
              ),
            )
          else
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'No metrics recorded yet.',
                textAlign: TextAlign.center,
                style: TextStyle(color: DesignTokens.inkMuted),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildUndoneActivitiesCard(
    BuildContext context, {
    required List<CareCaseItem> urgentList,
    required List<AssignedServiceTask> assignedTasks,
    required List<ServiceReportOversightItem> reportOversight,
    required List<ActivityItem> upcomingList,
    required int overdueCount,
  }) {
    final openTasks = assignedTasks
        .where(
          (t) =>
              t.sectionStatus != 'complete' && t.sectionStatus != 'submitted',
        )
        .toList();
    final openReports = reportOversight
        .where(
          (o) =>
              o.overallStatus != 'complete' &&
              !openTasks.any(
                (t) => t.activityInstanceId == o.activityInstanceId,
              ),
        )
        .toList();
    final seenActivityIds = <String>{
      ...openTasks.map((t) => t.activityInstanceId),
      ...openReports.map((r) => r.activityInstanceId),
    };
    final openActivities = upcomingList
        .where(
          (a) =>
              !seenActivityIds.contains(a.id) &&
              a.status != 'cancelled' &&
              a.status != 'not_held',
        )
        .toList();

    final items = <Widget>[
      for (final c in urgentList)
        _UndoneQuickRow(
          icon: LucideIcons.phoneCall,
          color: c.bucket == 'overdue'
              ? const Color(0xFFFF3B5C)
              : DesignTokens.primaryPressed,
          title: c.personName,
          subtitle: c.bucket == 'overdue'
              ? '48h call overdue'
              : '48h follow-up call',
          actionLabel: 'Log Call',
          onRowTap: () => context.push('/care/${c.id}'),
          onQuickAction: () => _showQuickLogCallDialog(context, c),
        ),
      for (final t in openTasks)
        _UndoneQuickRow(
          icon: t.section == 'attendance'
              ? LucideIcons.userCheck
              : LucideIcons.clipboardCheck,
          color: t.overdue ? const Color(0xFFFF3B5C) : DesignTokens.warning,
          title: t.title,
          subtitle: '${t.section} • ${t.sectionStatus}',
          actionLabel: t.section == 'attendance' ? 'Attendance' : 'Log',
          onRowTap: () => context.push(
            t.section == 'attendance'
                ? '/activities/${t.activityInstanceId}/attendance'
                : '/activities/${t.activityInstanceId}/sunday-report',
          ),
          onQuickAction: () => context.push(
            t.section == 'attendance'
                ? '/activities/${t.activityInstanceId}/attendance'
                : '/activities/${t.activityInstanceId}/sunday-report',
          ),
        ),
      for (final r in openReports)
        _UndoneQuickRow(
          icon: LucideIcons.fileBarChart,
          color: r.overdue
              ? const Color(0xFFFF3B5C)
              : DesignTokens.primaryPressed,
          title: r.title,
          subtitle: 'Service report • ${r.overallStatus}',
          actionLabel: 'Report',
          onRowTap: () =>
              context.push('/activities/${r.activityInstanceId}/sunday-report'),
          onQuickAction: () =>
              context.push('/activities/${r.activityInstanceId}/sunday-report'),
        ),
      for (final a in openActivities)
        _UndoneQuickRow(
          icon: LucideIcons.calendarCheck,
          color: DesignTokens.primaryPressed,
          title: a.title,
          subtitle: '${a.activityType.replaceAll('_', ' ')} • ${a.status}',
          actionLabel: 'Log In',
          onRowTap: () => context.push('/activities/${a.id}'),
          onQuickAction: () => context.push('/activities/${a.id}/attendance'),
        ),
    ];

    final totalPending =
        urgentList.length + openTasks.length + openReports.length;
    final allDone = items.isEmpty;

    return SpatialGlassPanel(
      title: 'Undone Activities',
      icon: LucideIcons.listTodo,
      iconColor: totalPending == 0
          ? DesignTokens.success
          : const Color(0xFFFF3B5C),
      animationIndex: 0,
      trailing: TextButton(
        onPressed: () => context.go('/activities'),
        child: Text(totalPending == 0 ? 'Done' : '$totalPending pending'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: _QuickSummaryStat(
                    value: '${urgentList.length}',
                    label: overdueCount > 0
                        ? '$overdueCount overdue'
                        : '48h Calls',
                    highlightColor: urgentList.isNotEmpty
                        ? const Color(0xFFFF3B5C)
                        : DesignTokens.success,
                  ),
                ),
                Container(
                  width: 1,
                  height: 28,
                  color: DesignTokens.spatialGlassBorder,
                ),
                Expanded(
                  child: _QuickSummaryStat(
                    value: '${openTasks.length}',
                    label: 'Tasks',
                    highlightColor: openTasks.isNotEmpty
                        ? DesignTokens.warning
                        : DesignTokens.success,
                  ),
                ),
                Container(
                  width: 1,
                  height: 28,
                  color: DesignTokens.spatialGlassBorder,
                ),
                Expanded(
                  child: _QuickSummaryStat(
                    value: '${openReports.length}',
                    label: 'Reports',
                    highlightColor: openReports.isNotEmpty
                        ? DesignTokens.primaryPressed
                        : DesignTokens.success,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 16),
          if (allDone)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  const Icon(
                    LucideIcons.checkCircle,
                    color: DesignTokens.success,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'All activities and follow-ups logged',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: DesignTokens.ink(context),
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 184),
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    for (var i = 0; i < items.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      items[i],
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _showQuickLogCallDialog(
    BuildContext context,
    CareCaseItem careCase,
  ) async {
    String outcome = 'attempted';
    final notesCtrl = TextEditingController();
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          title: Text('Log Follow-Up • ${careCase.personName}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                initialValue: outcome,
                decoration: const InputDecoration(labelText: 'Outcome *'),
                items: const [
                  DropdownMenuItem(
                    value: 'attempted',
                    child: Text('Call Attempted'),
                  ),
                  DropdownMenuItem(
                    value: 'no_answer',
                    child: Text('No Answer'),
                  ),
                  DropdownMenuItem(
                    value: 'unreachable',
                    child: Text('Unreachable'),
                  ),
                  DropdownMenuItem(
                    value: 'reached',
                    child: Text('Contact Made'),
                  ),
                  DropdownMenuItem(
                    value: 'needs_support',
                    child: Text('Further Support Required'),
                  ),
                ],
                onChanged: saving
                    ? null
                    : (v) => setDialogState(() => outcome = v ?? 'attempted'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: notesCtrl,
                maxLines: 2,
                enabled: !saving,
                decoration: const InputDecoration(
                  labelText: 'Notes (optional)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.of(dialogCtx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      setDialogState(() => saving = true);
                      await ref
                          .read(syncOutboxProvider.notifier)
                          .submitOrQueue(
                            actionType: 'care_call',
                            endpointPath: '/care/calls',
                            payload: {
                              'careCaseId': careCase.id,
                              'outcome': outcome,
                              if (notesCtrl.text.trim().isNotEmpty)
                                'notes': notesCtrl.text.trim(),
                            },
                          );
                      if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
                      if (mounted) {
                        unawaited(_load());
                        ScaffoldMessenger.of(this.context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Logged call for ${careCase.personName}',
                            ),
                          ),
                        );
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save & Log'),
            ),
          ],
        ),
      ),
    );
    notesCtrl.dispose();
  }
}

class _CompactSpatialKpiCard extends StatelessWidget {
  final String metricKey;
  final MetricPayload metric;
  final int animationIndex;
  final VoidCallback onTap;

  const _CompactSpatialKpiCard({
    required this.metricKey,
    required this.metric,
    required this.animationIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final valueText = metric.percentage != null
        ? '${metric.percentage!.toStringAsFixed(0)}%'
        : metric.displaySummary;
    return SpatialGlassPanel(
      padding: const EdgeInsets.all(16),
      borderRadius: 20,
      animationIndex: animationIndex,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            metric.displayName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: DesignTokens.inkMuted),
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              valueText,
              maxLines: 1,
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: DesignTokens.ink(context),
                letterSpacing: -0.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickIconBox extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _QuickIconBox({
    required this.icon,
    required this.label,
    this.active = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = DesignTokens.isDark(context);
    return Material(
      color: active
          ? DesignTokens.accentGreen
          : (isDark ? const Color(0x8A101929) : const Color(0xFFF1F5F9)),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: active
              ? DesignTokens.accentGreenStrong
              : DesignTokens.borderFor(context),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 17,
                color: active
                    ? DesignTokens.accentGreenInk
                    : DesignTokens.ink(context),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: active
                      ? DesignTokens.accentGreenInk
                      : DesignTokens.ink(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickSummaryStat extends StatelessWidget {
  final String value;
  final String label;
  final Color highlightColor;

  const _QuickSummaryStat({
    required this.value,
    required this.label,
    required this.highlightColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: highlightColor,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11, color: DesignTokens.inkMuted),
        ),
      ],
    );
  }
}

class _UndoneQuickRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onRowTap;
  final VoidCallback onQuickAction;

  const _UndoneQuickRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onRowTap,
    required this.onQuickAction,
  });

  @override
  Widget build(BuildContext context) {
    final actionBtn = FilledButton.tonal(
      onPressed: onQuickAction,
      style: FilledButton.styleFrom(
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        minimumSize: const Size(0, 32),
        backgroundColor: DesignTokens.accentGreen,
        foregroundColor: DesignTokens.accentGreenInk,
      ),
      child: Text(
        actionLabel,
        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
      ),
    );

    final iconBox = Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Icon(icon, size: 16, color: color),
    );

    final textBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: DesignTokens.ink(context),
          ),
        ),
        Text(
          subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11, color: color.withValues(alpha: 0.9)),
        ),
      ],
    );

    return InkWell(
      onTap: onRowTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final stackAction =
                constraints.maxWidth < 290 ||
                MediaQuery.textScalerOf(context).scale(14) > 18;
            if (stackAction) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      iconBox,
                      const SizedBox(width: 10),
                      Expanded(child: textBlock),
                    ],
                  ),
                  const SizedBox(height: 8),
                  actionBtn,
                ],
              );
            }
            return Row(
              children: [
                iconBox,
                const SizedBox(width: 10),
                Expanded(child: textBlock),
                const SizedBox(width: 8),
                actionBtn,
              ],
            );
          },
        ),
      ),
    );
  }
}

/// T02: Notification Inbox, Service Report Reminders & Quiet Hours Preferences
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  bool _loading = true;
  bool _quietHoursEnabled = true;
  bool _allowMorningPrayerOverride = true;
  bool _tuesdayFollowupSlots = true;
  List<AppNotificationItem> _items = const [];

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final tid = ref.read(authSessionProvider).activeTenantId;
    if (tid == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final res = await ref
          .read(apiClientProvider)
          .getJson('/notifications', tenantId: tid);
      final raw = res['notifications'] as List<dynamic>? ?? const [];
      final prefs = res['preferences'] as Map<String, dynamic>?;
      if (mounted) {
        setState(() {
          _items = raw
              .map(
                (e) => AppNotificationItem.fromJson(e as Map<String, dynamic>),
              )
              .toList();
          if (prefs != null) {
            _quietHoursEnabled =
                (prefs['quietHoursStart'] ?? '22:00') != '00:00';
            _allowMorningPrayerOverride =
                prefs['allowMorningPrayerException'] != false;
          }
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _savePrefs() async {
    final tid = ref.read(authSessionProvider).activeTenantId;
    if (tid == null) return;
    try {
      await ref
          .read(apiClientProvider)
          .patchJson(
            '/notifications/preferences',
            tenantId: tid,
            body: {
              'quietHoursStart': _quietHoursEnabled ? '22:00' : '00:00',
              'quietHoursEnd': _quietHoursEnabled ? '06:00' : '00:00',
              'allowMorningPrayerException': _allowMorningPrayerOverride,
            },
          );
    } catch (_) {}
  }

  Future<void> _openNotification(AppNotificationItem item) async {
    if (!item.isRead) {
      final tid = ref.read(authSessionProvider).activeTenantId;
      if (tid != null) {
        try {
          await ref
              .read(apiClientProvider)
              .postJson(
                '/notifications/${item.id}/read',
                tenantId: tid,
                body: {},
              );
        } catch (_) {}
      }
    }
    if (mounted) {
      context.push(item.deepLinkRoute);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications & Quiet Hours')),
      body: ListView(
        padding: const EdgeInsets.all(DesignTokens.space16),
        children: [
          Text(
            'Actionable Inbox',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: DesignTokens.space8),
          DelayedSkeletonWrapper(
            isLoading: _loading,
            skeleton: const SkeletonCardList(count: 2),
            onRetry: _load,
            child: _items.isEmpty
                ? const EmptyStateView(
                    title: 'No notifications yet',
                    subtitle: 'Service report reminders, corrections, and 48h care tasks appear here with direct section links.',
                    icon: LucideIcons.bell,
                  )
                : Column(
                    children: _items.map((n) {
                      final isWarning =
                          n.kind.contains('overdue') ||
                          n.kind.contains('correction');
                      return Padding(
                        padding: const EdgeInsets.only(
                          bottom: DesignTokens.space8,
                        ),
                        child: Card(
                          child: ListTile(
                            leading: Icon(
                              isWarning
                                  ? LucideIcons.alertTriangle
                                  : LucideIcons.bell,
                              color: isWarning
                                  ? DesignTokens.warning
                                  : DesignTokens.primary,
                            ),
                            title: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    n.title,
                                    style: TextStyle(
                                      fontWeight: n.isRead
                                          ? FontWeight.w500
                                          : FontWeight.w700,
                                    ),
                                  ),
                                ),
                                if (!n.isRead)
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: const BoxDecoration(
                                      color: DesignTokens.primary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                              ],
                            ),
                            subtitle: Text(
                              '${n.bodyPreview}\nOpens: ${n.deepLinkRoute}',
                            ),
                            isThreeLine: true,
                            trailing: const Icon(LucideIcons.chevronRight),
                            onTap: () => _openNotification(n),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
          ),
          const SizedBox(height: DesignTokens.space16),
          Text(
            'Delivery & Quiet-Hour Policy',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: DesignTokens.space8),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text(
                    'Respect Local Quiet Hours (22:00 – 06:00)',
                  ),
                  subtitle: const Text(
                    'Holds non-urgent push notifications overnight in branch timezone.',
                  ),
                  value: _quietHoursEnabled,
                  onChanged: (v) {
                    setState(() => _quietHoursEnabled = v);
                    _savePrefs();
                  },
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Morning Prayer 05:30 AM Exception'),
                  subtitle: const Text(
                    'Allow 05:15 AM pre-prayer reminder when subscribed.',
                  ),
                  value: _allowMorningPrayerOverride,
                  onChanged: (v) {
                    setState(() => _allowMorningPrayerOverride = v);
                    _savePrefs();
                  },
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text(
                    'Tuesday Follow-Up Call Slots (08:00, 13:00, 18:00, 19:00)',
                  ),
                  subtitle: const Text(
                    'Cancelled automatically once a call or approved visit logs completion.',
                  ),
                  value: _tuesdayFollowupSlots,
                  onChanged: (v) => setState(() => _tuesdayFollowupSlots = v),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
