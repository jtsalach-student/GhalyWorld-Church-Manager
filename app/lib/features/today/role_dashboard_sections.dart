import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/design_tokens.dart';
import '../../shared/widgets/interactive_chart_viewer.dart';
import '../../shared/widgets/spatial_widgets.dart';
import 'actor_todo_checklist_card.dart';

/// Simplified Role Dashboard for all non-Senior-Pastor roles:
/// 1. Compact header (Role · Scope · Period · Acting badge + suggested actions)
/// 2. Most important undone task / stage-aware action now (single focus card)
/// 3. 4-number summary strip (flat row, fair "No assignment" when 0)
/// 4. Top-3 compact attention list (Issue · Owner · Status · Action + "View all")
/// 5. Compact Upcoming & Quick Access rows
class RoleDashboardSections extends StatelessWidget {
  final Map<String, dynamic> roleDashboard;

  const RoleDashboardSections({super.key, required this.roleDashboard});

  Color _statusColor(String status) {
    switch (status) {
      case 'overdue':
      case 'blocked':
      case 'Overdue':
      case 'Blocked':
        return DesignTokens.danger;
      case 'unassigned':
      case 'awaiting_review':
      case 'Awaiting review':
      case 'Insufficient reporting':
        return DesignTokens.warning;
      case 'Work completed':
      case 'On track':
        return DesignTokens.success;
      case 'No assignment':
        return DesignTokens.inkMuted;
      default:
        return DesignTokens.primary;
    }
  }

  void _openSuggestionsPanel(
    BuildContext context,
    List<dynamic> suggestions,
    String fallbackRoute,
  ) {
    showSpatialTaskPanel<void>(
      context,
      title: 'Suggested actions',
      builder: (panelCtx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < suggestions.length; i++) ...[
            if (i > 0) const Divider(height: 20),
            Builder(
              builder: (_) {
                final s = suggestions[i] as Map<String, dynamic>;
                final sc = s['scripture'] as Map<String, dynamic>?;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s['title']?.toString() ?? '',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: DesignTokens.ink(panelCtx),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      s['observation']?.toString() ?? '',
                      style: TextStyle(
                        color: DesignTokens.inkMutedFor(panelCtx),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Evidence (${s['evidenceCompleteness'] ?? 'Complete'}): ${s['evidence'] ?? ''}',
                      style: TextStyle(
                        fontSize: 12,
                        color: DesignTokens.inkMutedFor(panelCtx),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Next: ${s['proposedAction'] ?? ''}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: DesignTokens.ink(panelCtx),
                      ),
                    ),
                    if (sc != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        '${sc['principleLabel']} — ${sc['reference']} (${sc['translation'] ?? 'NIV'})',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: DesignTokens.accentGreenStrong,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '"${sc['text']}"',
                        style: TextStyle(
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                          color: DesignTokens.ink(panelCtx),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        sc['applicationNote']?.toString() ?? '',
                        style: TextStyle(
                          fontSize: 12,
                          color: DesignTokens.inkMutedFor(panelCtx),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: () {
                        Navigator.of(panelCtx).pop();
                        context.push(
                          s['deepLinkRoute']?.toString() ?? fallbackRoute,
                        );
                      },
                      child: Text(s['deepLinkLabel']?.toString() ?? 'Open'),
                    ),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final actor =
        (roleDashboard['actorSummary'] as Map<String, dynamic>?) ?? const {};
    final tempAppt = actor['temporaryAppointment'] as Map<String, dynamic>?;
    final primaryFocus =
        (roleDashboard['primaryFocus'] as Map<String, dynamic>?) ?? const {};
    final attention =
        (roleDashboard['needsAttention'] as List<dynamic>?) ?? const [];
    final totalAttention =
        (roleDashboard['totalAttentionCount'] as num?)?.toInt() ??
        attention.length;
    final viewAllRoute =
        roleDashboard['viewAllRoute']?.toString() ?? '/activities';
    final perf =
        (roleDashboard['performance'] as Map<String, dynamic>?) ?? const {};
    final suggestions =
        (roleDashboard['suggestions'] as List<dynamic>?) ?? const [];
    final tools =
        (roleDashboard['upcomingAndTools'] as List<dynamic>?) ?? const [];

    final topAttention = attention.take(3).toList();
    final remaining = (totalAttention - topAttention.length).clamp(0, 999);
    final perfStatus = perf['statusLabel']?.toString() ?? 'No assignment';
    final perfColor = _statusColor(perfStatus);
    final primaryRoleCode = actor['primaryRole']?.toString() ?? 'member';

    final mainContent = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 2. Primary Focus: Undone Task / Stage-Aware Activity Now
        SpatialGlassPanel(
          title: primaryFocus['title']?.toString() ?? 'No urgent undone tasks',
          subtitle: primaryFocus['subtitle']?.toString() ?? '',
          icon: LucideIcons.zap,
          trailing: _RoleChip(
            label: primaryFocus['statusLabel']?.toString() ?? 'READY',
            color: DesignTokens.primary,
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: () => context.push(
                primaryFocus['deepLinkRoute']?.toString() ?? viewAllRoute,
              ),
              icon: const Icon(LucideIcons.arrowRight, size: 15),
              label: Text(primaryFocus['actionLabel']?.toString() ?? 'Open'),
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 3. Secondary Responsibility Indicators (quiet single line when no assignment)
        SpatialGlassPanel(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: ((perf['assignedCount'] as num? ?? 0) == 0)
              ? Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      perf['summaryLine']?.toString() ??
                          'No assigned duties right now.',
                      style: const TextStyle(
                        fontSize: 13,
                        color: DesignTokens.inkSecondary,
                      ),
                    ),
                    _RoleChip(label: perfStatus, color: perfColor),
                  ],
                )
              : Wrap(
                  spacing: 20,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _SimpleStat(
                      label: 'Assigned',
                      value: '${perf['assignedCount'] ?? 0}',
                    ),
                    _SimpleStat(
                      label: 'Completed',
                      value: '${perf['completedOnTimeCount'] ?? 0}',
                    ),
                    _SimpleStat(
                      label: 'Overdue',
                      value: '${perf['overdueCount'] ?? 0}',
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Status',
                          style: TextStyle(
                            fontSize: 11,
                            color: DesignTokens.inkSecondary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        _RoleChip(label: perfStatus, color: perfColor),
                      ],
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 12),

        // 4. Compact Needs Attention (Top 3 · Issue · Owner · Status · Action)
        SpatialGlassPanel(
          title: 'Needs Attention ($totalAttention)',
          icon: LucideIcons.listChecks,
          trailing: TextButton(
            onPressed: () => context.push(viewAllRoute),
            child: Text(remaining > 0 ? 'View all (+$remaining)' : 'View all'),
          ),
          child: topAttention.isEmpty
              ? const Text(
                  'All assigned items are clear.',
                  style: TextStyle(color: DesignTokens.inkMuted),
                )
              : Column(
                  children: [
                    for (var i = 0; i < topAttention.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: 12,
                          color: DesignTokens.glassOverlay(context, 0.08),
                        ),
                      Builder(
                        builder: (context) {
                          final item = topAttention[i] as Map<String, dynamic>;
                          final st = humanizeLabel(
                            item['status']?.toString() ?? 'due_soon',
                          );
                          return LayoutBuilder(
                            builder: (context, constraints) {
                              final text = Text(
                                '${item['title']} · ${item['ownerName'] ?? 'Unassigned'} · $st',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: DesignTokens.ink(context),
                                ),
                              );
                              final btn = TextButton(
                                onPressed: () => context.push(
                                  item['deepLinkRoute']?.toString() ??
                                      viewAllRoute,
                                ),
                                child: Text(
                                  item['actionLabel']?.toString() ?? 'Open',
                                ),
                              );
                              if (constraints.maxWidth < 360) {
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [text, btn],
                                );
                              }
                              return Row(
                                children: [
                                  Expanded(child: text),
                                  const SizedBox(width: 8),
                                  btn,
                                ],
                              );
                            },
                          );
                        },
                      ),
                    ],
                  ],
                ),
        ),

        // 4b. Sunday School Attendance Trend Card (for Sunday School Pastor)
        if (roleDashboard['sundaySchoolSeries'] is Map<String, dynamic>) ...[
          const SizedBox(height: 12),
          _SundaySchoolTrendPanel(
            series: roleDashboard['sundaySchoolSeries'] as Map<String, dynamic>,
          ),
        ],

        // 5. Compact Upcoming & Quick Access
        if (tools.isNotEmpty) ...[
          const SizedBox(height: 12),
          SpatialGlassPanel(
            title: 'Upcoming & Quick Access',
            icon: LucideIcons.calendarDays,
            child: Column(
              children: [
                for (var i = 0; i < tools.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 10,
                      color: DesignTokens.glassOverlay(context, 0.08),
                    ),
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      (tools[i] as Map)['title']?.toString() ?? '',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: DesignTokens.ink(context),
                      ),
                    ),
                    subtitle: Text(
                      (tools[i] as Map)['subtitle']?.toString() ?? '',
                      style: TextStyle(
                        fontSize: 12,
                        color: DesignTokens.inkMutedFor(context),
                      ),
                    ),
                    trailing: const Icon(LucideIcons.chevronRight, size: 16),
                    onTap: () => context.push(
                      ((tools[i] as Map)['deepLinkRoute'] ??
                                  (tools[i] as Map)['route'])
                              ?.toString() ??
                          '/activities',
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );

    final todoCard = ActorTodoChecklistCard(
      key: const Key('actor-todo-checklist-card'),
      roleCode: primaryRoleCode,
      rawChecklist: roleDashboard['activityChecklist'] as List<dynamic>?,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Compact Header (no card)
        Wrap(
          spacing: 10,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${humanizeLabel(primaryRoleCode)} · ${actor['scopeLabel'] ?? 'Assigned Scope'}',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: DesignTokens.ink(context),
                  ),
                ),
                Text(
                  '${actor['reportingPeriod'] ?? 'Last 30 days'}',
                  style: TextStyle(
                    fontSize: 12,
                    color: DesignTokens.inkMutedFor(context),
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (tempAppt != null && tempAppt['isActing'] == true)
                  _RoleChip(
                    label: tempAppt['expiresAt'] != null
                        ? 'Acting until ${tempAppt['expiresAt'].toString().split('T').first}'
                        : 'Acting Appointment',
                    color: DesignTokens.warning,
                  ),
                if (suggestions.isNotEmpty)
                  OutlinedButton.icon(
                    onPressed: () => _openSuggestionsPanel(
                      context,
                      suggestions,
                      viewAllRoute,
                    ),
                    icon: const Icon(LucideIcons.lightbulb, size: 15),
                    label: const Text('View suggestions'),
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),

        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= 900) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: mainContent),
                  const SizedBox(width: 14),
                  Expanded(flex: 1, child: todoCard),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [mainContent, const SizedBox(height: 12), todoCard],
            );
          },
        ),
      ],
    );
  }
}

class _SundaySchoolTrendPanel extends StatefulWidget {
  final Map<String, dynamic> series;

  const _SundaySchoolTrendPanel({required this.series});

  @override
  State<_SundaySchoolTrendPanel> createState() =>
      _SundaySchoolTrendPanelState();
}

class _SundaySchoolTrendPanelState extends State<_SundaySchoolTrendPanel> {
  final GlobalKey _cardKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final avg = (widget.series['average'] as num? ?? 0).toInt();
    final latest = (widget.series['latest'] as num? ?? 0).toInt();
    final share = widget.series['shareOfAttendancePercent'] as num?;
    final rawPts = (widget.series['points'] as List<dynamic>?) ?? const [];
    final pts = [
      for (final raw in rawPts)
        ChartDataPoint(
          label: (raw as Map)['label']?.toString() ?? '',
          value: ((raw)['value'] as num? ?? 0).toDouble(),
        ),
    ];

    final color = DesignTokens.isDark(context)
        ? DesignTokens.accentGreen
        : DesignTokens.accentGreenStrong;

    void openExpanded() {
      showGenieChartInspector(
        context,
        sourceKey: _cardKey,
        config: ChartSeriesConfig(
          title: 'Sunday School Attendance (Under 12)',
          subtitle: 'Weekly children attendance from Lakebase Postgres',
          accentColor: color,
          primarySeriesName: 'Sunday School',
          valueFormatter: (v) => '${v.round()} children',
          sumOnAggregate: false,
          initialChartType: ChartVisualType.areaLine,
          points: pts,
        ),
      );
    }

    return SpatialGlassPanel(
      key: _cardKey,
      title: 'Sunday School Attendance (Under 12)',
      subtitle: share != null && share > 0
          ? 'Latest: $latest children · Avg: $avg · ${share.toStringAsFixed(0)}% of congregation'
          : 'Latest: $latest children · Avg: $avg',
      icon: LucideIcons.trendingUp,
      iconColor: color,
      trailing: IconButton(
        tooltip: 'Expand Sunday School chart in full screen',
        visualDensity: VisualDensity.compact,
        onPressed: openExpanded,
        icon: Icon(
          LucideIcons.maximize2,
          size: 15,
          color: DesignTokens.inkMutedFor(context),
        ),
      ),
      child: InteractiveChartCanvas(
        points: pts,
        chartType: ChartVisualType.areaLine,
        accentColor: color,
        primarySeriesName: 'Sunday School',
        valueFormatter: (v) => '${v.round()} children',
        height: 112,
        showGrid: true,
        showXAxis: true,
        compactInline: true,
        maxXTicks: 5,
        onTapExpand: openExpanded,
      ),
    );
  }
}

class _RoleChip extends StatelessWidget {
  final String label;
  final Color color;

  const _RoleChip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _SimpleStat extends StatelessWidget {
  final String label;
  final String value;

  const _SimpleStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: DesignTokens.inkMutedFor(context),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: DesignTokens.tabularStyle.copyWith(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: DesignTokens.ink(context),
          ),
        ),
      ],
    );
  }
}
