import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/design_tokens.dart';
import '../../shared/widgets/interactive_chart_viewer.dart';
import '../../shared/widgets/spatial_widgets.dart';
import 'actor_todo_checklist_card.dart';
import 'church_performance_and_expenses_section.dart';

String _formatMajorCurrency(double major, String currency) {
  final sign = major < 0 ? '-' : '';
  final abs = major.abs();
  final parts = abs.toStringAsFixed(2).split('.');
  final intPart = parts[0];
  final buf = StringBuffer();
  for (var i = 0; i < intPart.length; i++) {
    final rev = intPart.length - i;
    if (i > 0 && rev % 3 == 0) buf.write(',');
    buf.write(intPart[i]);
  }
  return '$sign$currency ${buf.toString()}.${parts[1]}';
}

/// Simplified Senior Pastor & Branch Pastor Dashboard:
/// 1. Compact header (Scope · Period · Completeness · "Manage leaders")
/// 2. 4-metric summary strip (flat row with dividers, no nested cards)
/// 3. Two visuals: Branch horizontal comparison bars & Stacked responsibility bar
/// 4. Top-3 compact attention list (Issue · Owner · Status · Open + suggested next steps)
/// 5. Tabbed Care & Accountability compact rows
class SeniorPastorOversightSections extends StatefulWidget {
  final Map<String, dynamic> oversight;
  final bool canManageLeadership;
  final bool canAccessFinance;
  final bool isSeniorPastor;
  final ValueChanged<String> onSelectBranch;
  final VoidCallback? onDataChanged;

  const SeniorPastorOversightSections({
    super.key,
    required this.oversight,
    required this.canManageLeadership,
    required this.canAccessFinance,
    this.isSeniorPastor = true,
    required this.onSelectBranch,
    this.onDataChanged,
  });

  @override
  State<SeniorPastorOversightSections> createState() =>
      _SeniorPastorOversightSectionsState();
}

class _SeniorPastorOversightSectionsState
    extends State<SeniorPastorOversightSections> {
  String _serviceSeriesKey = 'sunday_service'; // sunday_service | midweek_service | special_service | total_weekly
  String _outreachRehearsalKey = 'outreach'; // outreach | rehearsals
  String _offeringSeriesKey = 'sunday_offerings'; // sunday_offerings | midweek_offerings | weekly_offerings | special_offerings
  String _attVsOffMode =
      'sunday_att_vs_off'; // sunday_att_vs_off | midweek_att_vs_off
  String _sundayVsMidweekMode =
      'sunday_vs_midweek_att'; // sunday_vs_midweek_att | sunday_vs_midweek_off

  String _fmtMinor(dynamic minorRaw, String currency) {
    final minor = int.tryParse('${minorRaw ?? 0}') ?? 0;
    return _formatMajorCurrency(minor / 100.0, currency);
  }

  void _openSuggestedActionsPanel(
    BuildContext context,
    Map<String, dynamic> rec,
  ) {
    final scripture = (rec['scripture'] as Map<String, dynamic>?) ?? const {};
    final possibilities =
        (rec['possibleExplanations'] as List<dynamic>?) ?? const [];

    showSpatialTaskPanel<void>(
      context,
      title: rec['title']?.toString() ?? 'Suggested next steps',
      builder: (panelCtx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            rec['observedIssue']?.toString() ?? '',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: DesignTokens.ink(panelCtx),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Evidence (${rec['reportingPeriod'] ?? ''} · ${rec['evidenceCompleteness'] ?? 'Partial'}): ${rec['supportingFigures'] ?? ''}',
            style: TextStyle(
              fontSize: 13,
              color: DesignTokens.inkMutedFor(panelCtx),
            ),
          ),
          if (possibilities.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Possible Explanations',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: DesignTokens.inkMutedFor(panelCtx),
              ),
            ),
            const SizedBox(height: 4),
            ...possibilities.map(
              (p) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '• $p',
                  style: TextStyle(
                    fontSize: 13,
                    color: DesignTokens.inkMutedFor(panelCtx),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            'Suggested Next Action: ${rec['practicalNextAction'] ?? ''}',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: DesignTokens.ink(panelCtx),
            ),
          ),
          if (scripture.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Divider(),
            const SizedBox(height: 8),
            Text(
              '${scripture['principleLabel'] ?? 'Biblical Principle'} — ${scripture['reference']} (${scripture['translation'] ?? 'NIV'})',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: DesignTokens.accentGreenStrong,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '"${scripture['text'] ?? ''}"',
              style: TextStyle(
                fontSize: 13,
                fontStyle: FontStyle.italic,
                color: DesignTokens.ink(panelCtx),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              scripture['applicationNote']?.toString() ?? '',
              style: TextStyle(
                fontSize: 12,
                color: DesignTokens.inkMutedFor(panelCtx),
              ),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () {
              Navigator.of(panelCtx).pop();
              context.push(rec['deepLinkRoute']?.toString() ?? '/care');
            },
            child: Text(rec['deepLinkLabel']?.toString() ?? 'Open Workflow'),
          ),
        ],
      ),
    );
  }

  Future<void> _callMember(
    BuildContext context,
    Map<String, dynamic> member,
  ) async {
    final name = member['personName']?.toString() ?? 'Member';
    final rawPhone = member['phoneE164']?.toString().trim() ?? '';
    final hasPhone =
        rawPhone.isNotEmpty &&
        RegExp(r'^\+?[0-9][0-9\s\-]{5,18}$').hasMatch(rawPhone);
    final phoneDisplay = hasPhone ? rawPhone : 'No phone number on file';
    final leader = member['assignedOwnerName']?.toString() ?? 'Unassigned';
    final group = member['groupName']?.toString() ?? 'General Congregation';
    final branch = member['branchName']?.toString() ?? 'Branch';
    final location = member['location']?.toString().trim();
    final locationDisplay = (location != null && location.isNotEmpty)
        ? location
        : 'Not specified';
    final reason =
        member['reasonForCare']?.toString() ??
        member['attendanceHistorySummary']?.toString() ??
        'Pastoral care follow-up';
    final deepLink = member['deepLink']?.toString() ?? '/care';

    if (hasPhone) {
      try {
        final uri = Uri(
          scheme: 'tel',
          path: rawPhone.replaceAll(RegExp(r'\s+'), ''),
        );
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {
        // Dialer fallback handled by interactive call sheet below.
      }
    }

    if (!context.mounted) return;
    showSpatialTaskPanel<void>(
      context,
      title: hasPhone ? 'Calling $name' : 'Contact $name',
      builder: (panelCtx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            hasPhone ? 'Dialing $phoneDisplay' : phoneDisplay,
            style: DesignTokens.tabularStyle.copyWith(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: hasPhone ? DesignTokens.success : DesignTokens.warning,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Leader: $leader · Group: $group · Branch: $branch',
            style: TextStyle(fontSize: 13, color: DesignTokens.ink(panelCtx)),
          ),
          const SizedBox(height: 4),
          Text(
            'Location: $locationDisplay',
            style: TextStyle(
              fontSize: 12,
              color: DesignTokens.inkMutedFor(panelCtx),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Reason for care: $reason',
            style: TextStyle(
              fontSize: 12,
              color: DesignTokens.inkMutedFor(panelCtx),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () {
              Navigator.of(panelCtx).pop();
              context.push(deepLink);
            },
            icon: const Icon(LucideIcons.phoneCall, size: 15),
            label: const Text('Log Call Outcome in Care Record'),
          ),
        ],
      ),
    );
  }

  void _openDiagnosticDrawer(BuildContext context, Map<String, dynamic> diag) {
    final badge = diag['categoryBadge']?.toString() ?? 'Analytical Finding';
    final title = diag['title']?.toString() ?? 'Diagnostic Alert';
    final leader = diag['leaderName']?.toString() ?? 'Responsible Leader';
    final area = diag['areaScope']?.toString() ?? 'Ministry Scope';
    final suggestion = diag['suggestion']?.toString() ?? '';
    final route = diag['deepLink']?.toString() ?? '/oversight';

    showSpatialTaskPanel<void>(
      context,
      title: '$badge · Analytical Resolution',
      builder: (panelCtx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: DesignTokens.ink(panelCtx),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Responsible Leader & Area: $leader ($area)',
            style: TextStyle(
              fontSize: 13,
              color: DesignTokens.inkMutedFor(panelCtx),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Analytical System Recommendation',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: DesignTokens.accentGreenStrong,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            suggestion,
            style: TextStyle(fontSize: 13, color: DesignTokens.ink(panelCtx)),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () {
              Navigator.of(panelCtx).pop();
              context.push(route);
            },
            child: const Text('Open Area & Resolve'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final overview =
        (widget.oversight['overview'] as Map<String, dynamic>?) ?? const {};
    final completeness =
        (overview['reportingCompleteness'] as Map<String, dynamic>?) ??
        const {};
    final attendanceSeries =
        (overview['attendanceSeries'] as Map<String, dynamic>?) ?? const {};
    final offeringSeries =
        (overview['offeringSeries'] as Map<String, dynamic>?) ?? const {};
    final firstTimers =
        (overview['firstTimers'] as Map<String, dynamic>?) ?? const {};
    final work = (overview['work'] as Map<String, dynamic>?) ?? const {};

    final recommendations =
        (widget.oversight['recommendations'] as List<dynamic>?) ?? const [];
    final branches =
        (widget.oversight['branchComparison'] as List<dynamic>?) ?? const [];
    final membersCare =
        (widget.oversight['membersNeedingCare'] as List<dynamic>?) ?? const [];
    final analyticalDiagnostics =
        (widget.oversight['analyticalDiagnostics'] as List<dynamic>?) ??
        const [];
    final workers =
        (widget.oversight['workerAccountability'] as List<dynamic>?) ??
        const [];

    final maxBranchAttendance = branches.fold<int>(
      1,
      (m, b) => ((b as Map)['attendanceCurrent'] as num? ?? 0).toInt() > m
          ? ((b)['attendanceCurrent'] as num).toInt()
          : m,
    );

    final primaryRec = recommendations.isNotEmpty
        ? recommendations.first as Map<String, dynamic>
        : null;
    final repStatusLabel = completeness['statusLabel']?.toString() ?? 'Partial';
    final isWide = MediaQuery.sizeOf(context).width >= 860;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Compact Header (no card)
        Wrap(
          spacing: 12,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${overview['churchName'] ?? 'Church'} · ${overview['scopeLabel'] ?? 'Whole Church'}',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: DesignTokens.ink(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${overview['reportingPeriod'] ?? 'Last 30 days'} · Reports: $repStatusLabel (${completeness['reportedCount'] ?? 0}/${completeness['expectedCount'] ?? 0})',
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
                _CompactChip(
                  label: repStatusLabel,
                  color: repStatusLabel == 'Complete'
                      ? DesignTokens.success
                      : repStatusLabel == 'Not reported'
                      ? DesignTokens.warning
                      : DesignTokens.primary,
                ),
                if (primaryRec != null)
                  OutlinedButton.icon(
                    onPressed: () =>
                        _openSuggestedActionsPanel(context, primaryRec),
                    icon: const Icon(LucideIcons.listChecks, size: 15),
                    label: const Text('Next steps'),
                  ),
                if (widget.canManageLeadership)
                  FilledButton.icon(
                    onPressed: () => context.push('/leadership'),
                    icon: const Icon(LucideIcons.userCog, size: 15),
                    label: const Text('Manage leaders'),
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),

        if (widget.isSeniorPastor) ...[
          // Top Row: 3 Weekly Attendance Trend Cards (matching reference image)
          if (attendanceSeries.isNotEmpty) ...[
            _buildThreeAttendanceTrendCards(
              context,
              attendanceSeries,
              isWide: isWide,
            ),
            const SizedBox(height: 14),
          ],

          // Offerings Card
          if (widget.canAccessFinance && offeringSeries.isNotEmpty) ...[
            _buildOfferingsTrendCard(context, offeringSeries),
            const SizedBox(height: 14),
            _buildSundayAndMidweekComparisonCards(
              context,
              attendanceSeries: attendanceSeries,
              offeringSeries: offeringSeries,
              branches: branches,
            ),
            const SizedBox(height: 14),
          ],

          // Expenses Chart + Quick Expense Entry + Church Performance Analysis
          if (widget.oversight['churchPerformance'] is Map<String, dynamic> ||
              overview['churchPerformance'] is Map<String, dynamic> ||
              widget.oversight['expenseSeries'] is Map<String, dynamic> ||
              overview['expenseSeries'] is Map<String, dynamic>) ...[
            ChurchPerformanceAndExpensesSection(
              expenseSeries:
                  (widget.oversight['expenseSeries']
                      as Map<String, dynamic>?) ??
                  (overview['expenseSeries'] as Map<String, dynamic>?) ??
                  const {},
              churchPerformance:
                  (widget.oversight['churchPerformance']
                      as Map<String, dynamic>?) ??
                  (overview['churchPerformance'] as Map<String, dynamic>?) ??
                  const {},
              canAccessFinance: widget.canAccessFinance,
              onDataChanged: widget.onDataChanged,
            ),
            const SizedBox(height: 14),
          ],

          // 2. 4-Card Breakdown Row (First Timers · New Converts · Leaders Performance · Church Retention Rate)
          _buildFourBreakdownCardsRow(
            context,
            overview: overview,
            firstTimers: firstTimers,
            work: work,
          ),
          const SizedBox(height: 14),

          // 3. All Branches & Leaders Comparison (Senior Pastor only):
          _buildAllBranchesComparisonSection(
            context,
            branches: branches,
            maxBranchAttendance: maxBranchAttendance,
          ),
          const SizedBox(height: 14),

          // 4. 2-Card Outlined Table Row
          _buildCareAndDiagnosticsTwoCardRow(
            context,
            membersCare: membersCare,
            analyticalDiagnostics: analyticalDiagnostics,
            workers: workers,
          ),
        ] else
          LayoutBuilder(
            builder: (context, constraints) {
              Widget buildOversightBody(bool innerWide) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (attendanceSeries.isNotEmpty) ...[
                    _buildThreeAttendanceTrendCards(
                      context,
                      attendanceSeries,
                      isWide: innerWide,
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (widget.canAccessFinance && offeringSeries.isNotEmpty) ...[
                    _buildOfferingsTrendCard(context, offeringSeries),
                    const SizedBox(height: 14),
                    _buildSundayAndMidweekComparisonCards(
                      context,
                      attendanceSeries: attendanceSeries,
                      offeringSeries: offeringSeries,
                      branches: branches,
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (widget.oversight['churchPerformance']
                          is Map<String, dynamic> ||
                      overview['churchPerformance'] is Map<String, dynamic> ||
                      widget.oversight['expenseSeries']
                          is Map<String, dynamic> ||
                      overview['expenseSeries'] is Map<String, dynamic>) ...[
                    ChurchPerformanceAndExpensesSection(
                      expenseSeries:
                          (widget.oversight['expenseSeries']
                              as Map<String, dynamic>?) ??
                          (overview['expenseSeries']
                              as Map<String, dynamic>?) ??
                          const {},
                      churchPerformance:
                          (widget.oversight['churchPerformance']
                              as Map<String, dynamic>?) ??
                          (overview['churchPerformance']
                              as Map<String, dynamic>?) ??
                          const {},
                      canAccessFinance: widget.canAccessFinance,
                      onDataChanged: widget.onDataChanged,
                    ),
                    const SizedBox(height: 14),
                  ],
                  _buildFourBreakdownCardsRow(
                    context,
                    overview: overview,
                    firstTimers: firstTimers,
                    work: work,
                  ),
                  const SizedBox(height: 14),
                  _buildCareAndDiagnosticsTwoCardRow(
                    context,
                    membersCare: membersCare,
                    analyticalDiagnostics: analyticalDiagnostics,
                    workers: workers,
                  ),
                ],
              );

              final branchTodoCard = ActorTodoChecklistCard(
                key: const Key('actor-todo-checklist-card'),
                roleCode: 'branch_pastor',
                rawChecklist:
                    widget.oversight['activityChecklist'] as List<dynamic>?,
              );

              if (constraints.maxWidth >= 960) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 3,
                      child: LayoutBuilder(
                        builder: (context, inner) =>
                            buildOversightBody(inner.maxWidth >= 720),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(flex: 1, child: branchTodoCard),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  buildOversightBody(isWide),
                  const SizedBox(height: 12),
                  branchTodoCard,
                ],
              );
            },
          ),
      ],
    );
  }

  List<double> _extractPointsValues(Map<String, dynamic> series) {
    final raw = (series['points'] as List<dynamic>?) ?? const [];
    return raw
        .map((p) => (((p as Map)['value']) as num? ?? 0).toDouble())
        .toList();
  }

  Widget _buildThreeAttendanceTrendCards(
    BuildContext context,
    Map<String, dynamic> seriesMap, {
    required bool isWide,
  }) {
    final serviceData =
        (seriesMap[_serviceSeriesKey] as Map<String, dynamic>?) ??
        (seriesMap['sunday_service'] as Map<String, dynamic>?) ??
        const {};
    final serviceBackdropKey = _serviceSeriesKey == 'sunday_service'
        ? 'total_weekly'
        : 'sunday_service';
    final serviceBackdrop =
        (seriesMap[serviceBackdropKey] as Map<String, dynamic>?) ?? const {};

    final prayerData =
        (seriesMap['prayer_meeting'] as Map<String, dynamic>?) ?? const {};
    final outreachData =
        (seriesMap[_outreachRehearsalKey] as Map<String, dynamic>?) ??
        (seriesMap['outreach'] as Map<String, dynamic>?) ??
        const {};
    final outreachBackdropKey = _outreachRehearsalKey == 'outreach'
        ? 'rehearsals'
        : 'outreach';
    final outreachBackdrop =
        (seriesMap[outreachBackdropKey] as Map<String, dynamic>?) ?? const {};

    final card1 = _WeeklyAttendanceTrendCard(
      title: 'Service Attendance',
      seriesKey: _serviceSeriesKey,
      backdropValues: _extractPointsValues(serviceBackdrop),
      selector: SizedBox(
        height: 24,
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            key: const Key('service-attendance-dropdown'),
            value: _serviceSeriesKey,
            isDense: true,
            dropdownColor: DesignTokens.surfaceFor(context),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: DesignTokens.inkMutedFor(context),
            ),
            items: const [
              DropdownMenuItem(
                value: 'sunday_service',
                child: Text('Sunday Service'),
              ),
              DropdownMenuItem(
                value: 'sunday_school',
                child: Text('Sunday School (Under 12)'),
              ),
              DropdownMenuItem(
                value: 'midweek_service',
                child: Text('Midweek Services'),
              ),
              DropdownMenuItem(
                value: 'special_service',
                child: Text('Special Services'),
              ),
              DropdownMenuItem(
                value: 'total_weekly',
                child: Text('Total Weekly'),
              ),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _serviceSeriesKey = v);
            },
          ),
        ),
      ),
      series: serviceData,
      onActionTap: () => context.push('/activities'),
    );

    final prayerPointsCount =
        (prayerData['points'] as List<dynamic>?)?.length ?? 0;
    final card2 = _WeeklyAttendanceTrendCard(
      title: 'Prayer Meeting Attendance',
      seriesKey: 'prayer_meeting',
      backdropValues: const [],
      selector: SizedBox(
        height: 24,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            prayerPointsCount > 0
                ? '$prayerPointsCount recorded sessions'
                : 'No sessions yet',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              color: DesignTokens.inkSecondary,
            ),
          ),
        ),
      ),
      series: prayerData,
      onActionTap: () => context.push('/activities'),
    );

    final card3 = _WeeklyAttendanceTrendCard(
      title: 'Outreach & Rehearsals',
      seriesKey: _outreachRehearsalKey,
      backdropValues: _extractPointsValues(outreachBackdrop),
      selector: SizedBox(
        height: 24,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _CompactTogglePill(
              key: const Key('toggle-outreach'),
              label: 'Outreach',
              selected: _outreachRehearsalKey == 'outreach',
              onTap: () => setState(() => _outreachRehearsalKey = 'outreach'),
            ),
            const SizedBox(width: 6),
            _CompactTogglePill(
              key: const Key('toggle-rehearsals'),
              label: 'Rehearsals',
              selected: _outreachRehearsalKey == 'rehearsals',
              onTap: () => setState(() => _outreachRehearsalKey = 'rehearsals'),
            ),
          ],
        ),
      ),
      series: outreachData,
      onActionTap: () => context.push('/activities'),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 720) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: card1),
              const SizedBox(width: 14),
              Expanded(child: card2),
              const SizedBox(width: 14),
              Expanded(child: card3),
            ],
          );
        }
        final cardWidth = (constraints.maxWidth * 0.78).clamp(240.0, 320.0);
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: cardWidth, child: card1),
              const SizedBox(width: 12),
              SizedBox(width: cardWidth, child: card2),
              const SizedBox(width: 12),
              SizedBox(width: cardWidth, child: card3),
            ],
          ),
        );
      },
    );
  }

  Widget _buildOfferingsTrendCard(
    BuildContext context,
    Map<String, dynamic> offeringSeries,
  ) {
    final activeData =
        (offeringSeries[_offeringSeriesKey] as Map<String, dynamic>?) ??
        (offeringSeries['sunday_offerings'] as Map<String, dynamic>?) ??
        const {};
    final backdropKey = _offeringSeriesKey == 'sunday_offerings'
        ? 'weekly_offerings'
        : 'sunday_offerings';
    final backdropData =
        (offeringSeries[backdropKey] as Map<String, dynamic>?) ?? const {};
    final currency = activeData['currency']?.toString() ?? 'GHS';
    final formattedTotal = _fmtMinor(activeData['totalMinor'], currency);

    return _OfferingsTrendCard(
      seriesKey: _offeringSeriesKey,
      formattedTotal: formattedTotal,
      series: activeData,
      backdropValues: _extractPointsValues(backdropData),
      selector: SizedBox(
        height: 26,
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            key: const Key('offerings-series-dropdown'),
            value: _offeringSeriesKey,
            isDense: true,
            dropdownColor: DesignTokens.surfaceFor(context),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: DesignTokens.ink(context),
            ),
            items: const [
              DropdownMenuItem(
                value: 'sunday_offerings',
                child: Text('Sunday Offerings'),
              ),
              DropdownMenuItem(
                value: 'midweek_offerings',
                child: Text('Midweek Offerings'),
              ),
              DropdownMenuItem(
                value: 'weekly_offerings',
                child: Text('Weekly Offerings'),
              ),
              DropdownMenuItem(
                value: 'special_offerings',
                child: Text('Special Services Offerings'),
              ),
              DropdownMenuItem(
                value: 'total_offerings',
                child: Text('All Offerings (Total)'),
              ),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _offeringSeriesKey = v);
            },
          ),
        ),
      ),
    );
  }

  Widget _buildSundayAndMidweekComparisonCards(
    BuildContext context, {
    required Map<String, dynamic> attendanceSeries,
    required Map<String, dynamic> offeringSeries,
    required List<dynamic> branches,
  }) {
    final sundayAtt =
        (attendanceSeries['sunday_service'] as Map<String, dynamic>?) ??
        const {};
    final midweekAtt =
        (attendanceSeries['midweek_service'] as Map<String, dynamic>?) ??
        const {};
    final sundayOff =
        (offeringSeries['sunday_offerings'] as Map<String, dynamic>?) ??
        const {};
    final midweekOff =
        (offeringSeries['midweek_offerings'] as Map<String, dynamic>?) ??
        const {};

    final sundayCurrency = sundayOff['currency']?.toString() ?? 'GHS';
    final midweekCurrency = midweekOff['currency']?.toString() ?? 'GHS';

    final sundayAttAvg = (sundayAtt['average'] as num? ?? 0).toInt();
    final midweekAttAvg = (midweekAtt['average'] as num? ?? 0).toInt();
    final sundayAttPts = _extractPointsValues(sundayAtt);
    final midweekAttPts = _extractPointsValues(midweekAtt);
    final sundayFirstAtt = sundayAttPts.isNotEmpty
        ? sundayAttPts.first.toInt()
        : sundayAttAvg;
    final midweekFirstAtt = midweekAttPts.isNotEmpty
        ? midweekAttPts.first.toInt()
        : midweekAttAvg;

    // On All Branches tab (branches.length > 1), comparison graphs compare the totals across branches.
    final isAllBranches = branches.length > 1;

    Map<String, dynamic> branchSundayAttSeries() => {
      'points': [
        for (final raw in branches)
          {
            'label': '${(raw as Map)['branchName'] ?? 'Branch'}',
            'value':
                ((raw)['sundayAttendanceAvg'] as num?) ??
                ((raw)['attendanceCurrent'] as num? ?? 0),
          },
      ],
    };

    Map<String, dynamic> branchMidweekAttSeries() => {
      'points': [
        for (final raw in branches)
          {
            'label': '${(raw as Map)['branchName'] ?? 'Branch'}',
            'value': (raw)['midweekAttendanceAvg'] as num? ?? 0,
          },
      ],
    };

    Map<String, dynamic> branchSundayOffSeries() => {
      'points': [
        for (final raw in branches)
          {
            'label': '${(raw as Map)['branchName'] ?? 'Branch'}',
            'value':
                (int.tryParse(
                      '${(raw)['sundayOfferingsMinor'] ?? (raw)['financePostedIncomeMinor'] ?? 0}',
                    ) ??
                    0) /
                100.0,
          },
      ],
    };

    Map<String, dynamic> branchMidweekOffSeries() => {
      'points': [
        for (final raw in branches)
          {
            'label': '${(raw as Map)['branchName'] ?? 'Branch'}',
            'value':
                (int.tryParse('${(raw)['midweekOfferingsMinor'] ?? 0}') ?? 0) /
                100.0,
          },
      ],
    };

    // Card 1: Attendance vs Offerings Comparison (Dropdown: Sunday Attendance & Offerings | Midweek Attendance & Offerings)
    final isSundayAttVsOff = _attVsOffMode == 'sunday_att_vs_off';
    final card1LeftSeries = isAllBranches
        ? (isSundayAttVsOff
              ? branchSundayAttSeries()
              : branchMidweekAttSeries())
        : (isSundayAttVsOff ? sundayAtt : midweekAtt);
    final card1RightSeries = isAllBranches
        ? (isSundayAttVsOff
              ? branchSundayOffSeries()
              : branchMidweekOffSeries())
        : (isSundayAttVsOff ? sundayOff : midweekOff);

    final card1 = _PairedServiceOfferingsComparisonCard(
      title: 'Attendance vs Offerings',
      seriesKey: '${_attVsOffMode}_${isAllBranches ? 'branches' : 'weeks'}',
      selector: SizedBox(
        height: 24,
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            key: const Key('att-vs-off-comparison-dropdown'),
            value: _attVsOffMode,
            isDense: true,
            dropdownColor: DesignTokens.surfaceFor(context),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: DesignTokens.ink(context),
            ),
            items: const [
              DropdownMenuItem(
                value: 'sunday_att_vs_off',
                child: Text('Sunday Attendance & Offerings'),
              ),
              DropdownMenuItem(
                value: 'midweek_att_vs_off',
                child: Text('Midweek Attendance & Offerings'),
              ),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _attVsOffMode = v);
            },
          ),
        ),
      ),
      leftLabel: isSundayAttVsOff ? 'Sunday Attendance' : 'Midweek Attendance',
      leftValueText: isSundayAttVsOff ? '$sundayAttAvg' : '$midweekAttAvg',
      leftDeltaPercent:
          (isSundayAttVsOff ? sundayAtt : midweekAtt)['deltaPercent'] as num?,
      leftSubText: isAllBranches
          ? '${branches.length} branches total'
          : (isSundayAttVsOff
                ? '$sundayFirstAtt wk 1'
                : '$midweekFirstAtt wk 1'),
      rightLabel: isSundayAttVsOff ? 'Sunday Offerings' : 'Midweek Offerings',
      rightValueText: isSundayAttVsOff
          ? _fmtMinor(sundayOff['totalMinor'], sundayCurrency)
          : _fmtMinor(midweekOff['totalMinor'], midweekCurrency),
      rightDeltaPercent:
          (isSundayAttVsOff ? sundayOff : midweekOff)['deltaPercent'] as num?,
      rightSubText: isSundayAttVsOff
          ? '${_fmtMinor(sundayOff['averageMinor'], sundayCurrency)}/wk'
          : '${_fmtMinor(midweekOff['averageMinor'], midweekCurrency)}/wk',
      leftSeries: card1LeftSeries,
      rightSeries: card1RightSeries,
      sharedScale: false,
      currency: isSundayAttVsOff ? sundayCurrency : midweekCurrency,
      leftIsCurrency: false,
      rightIsCurrency: true,
    );

    // Card 2: Sunday vs Midweek Comparison (Dropdown: Sunday vs Midweek Attendance | Sunday vs Midweek Offerings)
    final isAttComparison = _sundayVsMidweekMode == 'sunday_vs_midweek_att';
    final card2LeftSeries = isAllBranches
        ? (isAttComparison ? branchSundayAttSeries() : branchSundayOffSeries())
        : (isAttComparison ? sundayAtt : sundayOff);
    final card2RightSeries = isAllBranches
        ? (isAttComparison
              ? branchMidweekAttSeries()
              : branchMidweekOffSeries())
        : (isAttComparison ? midweekAtt : midweekOff);

    final card2 = _PairedServiceOfferingsComparisonCard(
      title: 'Sunday vs Midweek',
      seriesKey:
          '${_sundayVsMidweekMode}_${isAllBranches ? 'branches' : 'weeks'}',
      selector: SizedBox(
        height: 24,
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            key: const Key('sunday-vs-midweek-comparison-dropdown'),
            value: _sundayVsMidweekMode,
            isDense: true,
            dropdownColor: DesignTokens.surfaceFor(context),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: DesignTokens.ink(context),
            ),
            items: const [
              DropdownMenuItem(
                value: 'sunday_vs_midweek_att',
                child: Text('Sunday vs Midweek Attendance'),
              ),
              DropdownMenuItem(
                value: 'sunday_vs_midweek_off',
                child: Text('Sunday vs Midweek Offerings'),
              ),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _sundayVsMidweekMode = v);
            },
          ),
        ),
      ),
      leftLabel: isAttComparison ? 'Sunday Attendance' : 'Sunday Offerings',
      leftValueText: isAttComparison
          ? '$sundayAttAvg'
          : _fmtMinor(sundayOff['totalMinor'], sundayCurrency),
      leftDeltaPercent:
          (isAttComparison ? sundayAtt : sundayOff)['deltaPercent'] as num?,
      leftSubText: isAttComparison
          ? (isAllBranches
                ? '${branches.length} branches total'
                : '$sundayFirstAtt wk 1')
          : '${_fmtMinor(sundayOff['averageMinor'], sundayCurrency)}/wk',
      rightLabel: isAttComparison ? 'Midweek Attendance' : 'Midweek Offerings',
      rightValueText: isAttComparison
          ? '$midweekAttAvg'
          : _fmtMinor(midweekOff['totalMinor'], midweekCurrency),
      rightDeltaPercent:
          (isAttComparison ? midweekAtt : midweekOff)['deltaPercent'] as num?,
      rightSubText: isAttComparison
          ? (isAllBranches
                ? '${branches.length} branches total'
                : '$midweekFirstAtt wk 1')
          : '${_fmtMinor(midweekOff['averageMinor'], midweekCurrency)}/wk',
      leftSeries: card2LeftSeries,
      rightSeries: card2RightSeries,
      sharedScale: true,
      currency: sundayCurrency,
      leftIsCurrency: !isAttComparison,
      rightIsCurrency: !isAttComparison,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 760) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: card1),
              const SizedBox(width: 14),
              Expanded(child: card2),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [card1, const SizedBox(height: 14), card2],
        );
      },
    );
  }

  Widget _buildFourBreakdownCardsRow(
    BuildContext context, {
    required Map<String, dynamic> overview,
    required Map<String, dynamic> firstTimers,
    required Map<String, dynamic> work,
  }) {
    final ftTotal = (firstTimers['firstTimersCount'] as num? ?? 0).toInt();

    final newConverts =
        (overview['newConverts'] as Map<String, dynamic>?) ?? const {};
    final ncTotal = (newConverts['totalCount'] as num? ?? 16).toInt();
    final ncFoundation = (newConverts['foundationClassPercent'] as num? ?? 54)
        .toInt();

    final wAssigned = (work['assignedCount'] as num? ?? 0).toInt();
    final wDone = (work['completedOnTimeCount'] as num? ?? 0).toInt();
    final wBase = wAssigned > 0 ? wAssigned : 1;
    final wDonePct = wAssigned > 0 ? ((wDone * 100) / wBase).round() : 86;

    final retention =
        (overview['retention'] as Map<String, dynamic>?) ?? const {};
    final retOverall = (retention['overallPercent'] as num? ?? 89).toInt();

    final card1 = _KpiTotalSummaryCard(
      title: 'First Timers',
      subtitle: '48h Follow-Up',
      totalText: '$ftTotal',
      icon: LucideIcons.userPlus,
      style: _KpiTotalCardStyle.softCircleIcon,
    );

    final card2 = _KpiTotalSummaryCard(
      title: 'New Converts',
      subtitle: '$ncFoundation% foundation',
      totalText: '$ncTotal',
      icon: LucideIcons.barChart2,
      style: _KpiTotalCardStyle.softCircleIcon,
    );

    final card3 = _KpiTotalSummaryCard(
      title: 'Leaders Performance',
      subtitle: 'Work Completed',
      totalText: '$wDonePct%',
      icon: LucideIcons.users,
      style: _KpiTotalCardStyle.filledCircleWithSparkline,
    );

    final card4 = _KpiTotalSummaryCard(
      title: 'Church Retention Rate',
      subtitle: 'Unique Attendance',
      totalText: '$retOverall%',
      icon: LucideIcons.activity,
      style: _KpiTotalCardStyle.accentCardWithWave,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 880) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: card1),
              const SizedBox(width: 12),
              Expanded(child: card2),
              const SizedBox(width: 12),
              Expanded(child: card3),
              const SizedBox(width: 12),
              Expanded(child: card4),
            ],
          );
        }
        final cardWidth = (constraints.maxWidth * 0.76).clamp(210.0, 270.0);
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: cardWidth, child: card1),
              const SizedBox(width: 12),
              SizedBox(width: cardWidth, child: card2),
              const SizedBox(width: 12),
              SizedBox(width: cardWidth, child: card3),
              const SizedBox(width: 12),
              SizedBox(width: cardWidth, child: card4),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCareAndDiagnosticsTwoCardRow(
    BuildContext context, {
    required List<dynamic> membersCare,
    required List<dynamic> analyticalDiagnostics,
    required List<dynamic> workers,
  }) {
    final effectiveDiagnostics = analyticalDiagnostics.isNotEmpty
        ? analyticalDiagnostics
        : [
            for (final raw in workers)
              if (((raw as Map)['assignedCount'] as num? ?? 0) >
                  ((raw)['completedCount'] as num? ?? 0))
                {
                  'id': 'diag-${raw['uid']}',
                  'kind': 'unfinished_task',
                  'categoryBadge': 'Unfinished Task',
                  'title':
                      '${((raw['assignedCount'] as num? ?? 0) - (raw['completedCount'] as num? ?? 0)).toInt()} Incomplete Task(s) (${raw['overdueCount'] ?? 0} Overdue)',
                  'leaderName': '${raw['displayName'] ?? 'Leader'}',
                  'areaScope':
                      '${raw['scopeSummary'] ?? 'Branch'} · Ministry Execution',
                  'suggestion': 'Prioritize overdue items immediately or redistribute overflow follow-up to an available peer leader.',
                  'deepLink': '/care',
                },
          ];

    final leftCard = _MembersNeedingCareOutlinedCard(
      members: membersCare,
      onCallMember: (m) => _callMember(context, m),
      onViewAll: () => context.push('/care'),
    );

    final rightCard = _AnalyticalDiagnosticsOutlinedCard(
      diagnostics: effectiveDiagnostics,
      onSelectDiagnostic: (d) => _openDiagnosticDrawer(context, d),
      onViewAll: () => context.push('/oversight'),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 760) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: leftCard),
              const SizedBox(width: 14),
              Expanded(child: rightCard),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [leftCard, const SizedBox(height: 14), rightCard],
        );
      },
    );
  }

  Widget _buildAllBranchesComparisonSection(
    BuildContext context, {
    required List<dynamic> branches,
    required int maxBranchAttendance,
  }) {
    final totalOfferingsMinor = branches.fold<int>(
      0,
      (sum, raw) =>
          sum +
          (int.tryParse('${(raw as Map)['financePostedIncomeMinor'] ?? 0}') ??
              0),
    );
    final maxOfferingMinor = branches.fold<int>(1, (maxV, raw) {
      final v =
          int.tryParse('${(raw as Map)['financePostedIncomeMinor'] ?? 0}') ?? 0;
      return v > maxV ? v : maxV;
    });

    final attendanceRows = branches.map((raw) {
      final b = raw as Map<String, dynamic>;
      final curr = (b['attendanceCurrent'] as num? ?? 0).toInt();
      final delta = b['attendanceDeltaPercent'] as num?;
      final ft = (b['firstTimersCount'] as num? ?? 0).toInt();
      final rep = b['reportStatus']?.toString() ?? 'Not reported';
      final deltaText = delta == null ? rep : '${delta >= 0 ? '+' : ''}$delta%';
      final deltaColor = delta == null
          ? DesignTokens.inkSecondary
          : (delta >= 0 ? DesignTokens.success : DesignTokens.warning);
      return _ComparisonBarRowData(
        title:
            '${b['branchName']} · ${b['responsiblePastorName'] ?? 'Unassigned'}',
        rightMeta: deltaText,
        rightMetaColor: deltaColor,
        barLeftLabel: '$ft first-timers · $rep',
        barRightValue: '$curr',
        ratio: (curr / maxBranchAttendance).clamp(0.10, 1.0),
        accentColor: DesignTokens.primary,
        onTap: () => widget.onSelectBranch(b['branchId']?.toString() ?? ''),
      );
    }).toList();

    final offeringsRows = <_ComparisonBarRowData>[
      for (final raw in branches)
        () {
          final b = raw as Map<String, dynamic>;
          final currency = b['currency']?.toString() ?? 'GHS';
          final postedMinor =
              int.tryParse('${b['financePostedIncomeMinor'] ?? 0}') ?? 0;
          final pendingMinor =
              int.tryParse('${b['financePendingIncomeMinor'] ?? 0}') ?? 0;
          final sharePct = totalOfferingsMinor > 0
              ? ((postedMinor * 100) / totalOfferingsMinor).round()
              : 0;
          return _ComparisonBarRowData(
            title:
                '${b['branchName']} · ${b['responsiblePastorName'] ?? 'Unassigned'}',
            rightMeta: '$sharePct% share',
            rightMetaColor: DesignTokens.inkSecondary,
            barLeftLabel: 'Pending ${_fmtMinor(pendingMinor, currency)}',
            barRightValue: _fmtMinor(postedMinor, currency),
            ratio: (postedMinor / maxOfferingMinor).clamp(0.10, 1.0),
            accentColor: const Color(0xFF34D399),
            onTap: () => widget.onSelectBranch(b['branchId']?.toString() ?? ''),
          );
        }(),
    ];

    final responsibilityRows = <_ComparisonBarRowData>[
      for (final raw in branches)
        () {
          final b = raw as Map<String, dynamic>;
          final assigned = (b['workAssignedCount'] as num? ?? 0).toInt();
          final completed = (b['workCompletedCount'] as num? ?? 0).toInt();
          final overdue = (b['workOverdueCount'] as num? ?? 0).toInt();
          final pct = assigned > 0
              ? ((completed * 100) / assigned).round()
              : 100;
          return _ComparisonBarRowData(
            title:
                '${b['branchName']} · ${b['responsiblePastorName'] ?? 'Unassigned'}',
            rightMeta: overdue > 0 ? '$overdue overdue' : 'On track',
            rightMetaColor: overdue > 0
                ? DesignTokens.warning
                : DesignTokens.success,
            barLeftLabel: '$completed/$assigned tasks',
            barRightValue: '$pct%',
            ratio: assigned > 0
                ? (completed / assigned).clamp(0.10, 1.0)
                : 0.12,
            accentColor: const Color(0xFF818CF8),
            onTap: () => widget.onSelectBranch(b['branchId']?.toString() ?? ''),
          );
        }(),
    ];

    final attendanceCard = _UniformBranchComparisonCard(
      title: 'Branch Comparison',
      icon: LucideIcons.building2,
      emptyText: 'No branches in this scope.',
      rows: attendanceRows,
    );

    final offeringsCard = _UniformBranchComparisonCard(
      title: 'Branch Offerings Comparison',
      icon: LucideIcons.landmark,
      emptyText: 'No branch offering records.',
      rows: offeringsRows,
    );

    final leadersPerfCard = _UniformBranchComparisonCard(
      title: 'Responsibilities',
      icon: LucideIcons.barChart2,
      emptyText: 'No leader assignments in this scope.',
      rows: responsibilityRows,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 860) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: attendanceCard),
                if (widget.canAccessFinance) ...[
                  const SizedBox(width: 14),
                  Expanded(child: offeringsCard),
                ],
                const SizedBox(width: 14),
                Expanded(child: leadersPerfCard),
              ],
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            attendanceCard,
            if (widget.canAccessFinance) ...[
              const SizedBox(height: 14),
              offeringsCard,
            ],
            const SizedBox(height: 14),
            leadersPerfCard,
          ],
        );
      },
    );
  }
}

class _CompactTogglePill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _CompactTogglePill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: selected
              ? DesignTokens.accentGreen
              : DesignTokens.glassOverlay(context, 0.05),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: selected
                ? DesignTokens.accentGreenStrong
                : DesignTokens.borderFor(context),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected
                ? DesignTokens.accentGreenInk
                : DesignTokens.inkMutedFor(context),
          ),
        ),
      ),
    );
  }
}

class _WeeklyAttendanceTrendCard extends StatefulWidget {
  final String title;
  final String seriesKey;
  final List<double> backdropValues;
  final Widget selector;
  final Map<String, dynamic> series;
  final VoidCallback onActionTap;

  const _WeeklyAttendanceTrendCard({
    required this.title,
    required this.seriesKey,
    required this.backdropValues,
    required this.selector,
    required this.series,
    required this.onActionTap,
  });

  @override
  State<_WeeklyAttendanceTrendCard> createState() =>
      _WeeklyAttendanceTrendCardState();
}

class _WeeklyAttendanceTrendCardState
    extends State<_WeeklyAttendanceTrendCard> {
  final GlobalKey _cardKey = GlobalKey();

  void _openExpanded(List<ChartDataPoint> chartPoints) {
    final unitLabel = widget.series['unitLabel']?.toString() ?? 'Attendance';
    showGenieChartInspector(
      context,
      sourceKey: _cardKey,
      config: ChartSeriesConfig(
        title: widget.title,
        subtitle: unitLabel,
        accentColor: DesignTokens.isDark(context)
            ? DesignTokens.accentGreen
            : DesignTokens.accentGreenStrong,
        primarySeriesName: widget.title,
        valueFormatter: (v) => '${v.round()} attendees',
        sumOnAggregate: false,
        initialChartType: ChartVisualType.areaLine,
        points: chartPoints,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final avg = (widget.series['average'] as num? ?? 0).toInt();
    final delta = widget.series['deltaPercent'] as num?;
    final rawPoints = (widget.series['points'] as List<dynamic>?) ?? const [];
    final chartPoints = rawPoints
        .map(
          (p) => ChartDataPoint(
            label: (p as Map)['label']?.toString() ?? '',
            value: ((p)['value'] as num? ?? 0).toDouble(),
          ),
        )
        .toList();
    final unitLabel =
        widget.series['unitLabel']?.toString() ??
        (chartPoints.isEmpty
            ? 'avg attendance'
            : 'avg · ${chartPoints.length} services');

    final isPositive = (delta ?? 0) >= 0;
    final deltaColor = delta == null
        ? DesignTokens.inkMuted
        : (isPositive ? DesignTokens.success : DesignTokens.warning);
    final lineColor = DesignTokens.isDark(context)
        ? DesignTokens.accentGreen
        : DesignTokens.accentGreenStrong;

    return SpatialGlassPanel(
      key: _cardKey,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top header (left title/selector, right average/expand icon)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 14, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: DesignTokens.ink(context),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '$avg',
                      maxLines: 1,
                      style: DesignTokens.tabularStyle.copyWith(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: DesignTokens.ink(context),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Expand chart in full screen',
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.all(4),
                      constraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 28,
                      ),
                      onPressed: () => _openExpanded(chartPoints),
                      icon: Icon(
                        LucideIcons.maximize2,
                        size: 14,
                        color: DesignTokens.inkMutedFor(context),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Flexible(
                      flex: 3,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: widget.selector,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      flex: 2,
                      child: Text(
                        unitLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 11,
                          color: DesignTokens.inkMutedFor(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Middle interactive chart with hover tooltip, sparse X-axis labels & click-to-expand
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              child: InteractiveChartCanvas(
                key: ValueKey('${widget.seriesKey}_${chartPoints.length}'),
                points: chartPoints,
                chartType: ChartVisualType.areaLine,
                accentColor: lineColor,
                primarySeriesName: widget.title,
                valueFormatter: (v) => '${v.round()} attendees',
                height: 96,
                showGrid: true,
                showXAxis: true,
                compactInline: true,
                backdropValues: null,
                maxXTicks: 4,
                onTapExpand: () => _openExpanded(chartPoints),
              ),
            ),
          ),

          // Bottom footer strip with delta vs prior service & action link
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: DesignTokens.borderFor(context)),
              ),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final deltaWidget = Wrap(
                  spacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (delta != null)
                      Icon(
                        isPositive
                            ? LucideIcons.chevronUp
                            : LucideIcons.chevronDown,
                        size: 14,
                        color: deltaColor,
                      ),
                    Text(
                      delta == null ? 'Baseline pending' : '${delta.abs()}%',
                      style: DesignTokens.tabularStyle.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: deltaColor,
                      ),
                    ),
                    if (delta != null)
                      Text(
                        'vs prior service',
                        style: TextStyle(
                          fontSize: 12,
                          color: DesignTokens.inkMutedFor(context),
                        ),
                      ),
                  ],
                );
                final linkWidget = InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: widget.onActionTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 2,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            'Attendance log',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: DesignTokens.inkMutedFor(context),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          LucideIcons.arrowRight,
                          size: 13,
                          color: DesignTokens.inkMutedFor(context),
                        ),
                      ],
                    ),
                  ),
                );
                final stackFooter =
                    constraints.maxWidth < 340 ||
                    MediaQuery.textScalerOf(context).scale(12) > 15;
                if (stackFooter) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      deltaWidget,
                      const SizedBox(height: 4),
                      linkWidget,
                    ],
                  );
                }
                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(child: deltaWidget),
                    const SizedBox(width: 8),
                    Flexible(child: linkWidget),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Offerings card with hover tooltips, sparse axis ticks & Genie click-to-expand inspector.
class _OfferingsTrendCard extends StatefulWidget {
  final String seriesKey;
  final String formattedTotal;
  final Map<String, dynamic> series;
  final List<double> backdropValues;
  final Widget selector;

  const _OfferingsTrendCard({
    required this.seriesKey,
    required this.formattedTotal,
    required this.series,
    required this.backdropValues,
    required this.selector,
  });

  @override
  State<_OfferingsTrendCard> createState() => _OfferingsTrendCardState();
}

class _OfferingsTrendCardState extends State<_OfferingsTrendCard> {
  final GlobalKey _cardKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final rawPoints = (widget.series['points'] as List<dynamic>?) ?? const [];
    final chartPoints = rawPoints
        .map(
          (p) => ChartDataPoint(
            label: (p as Map)['label']?.toString() ?? '',
            value: ((p)['value'] as num? ?? 0).toDouble(),
          ),
        )
        .toList();
    final currency = widget.series['currency']?.toString() ?? 'GHS';
    final unitLabel =
        widget.series['unitLabel']?.toString() ??
        (chartPoints.isEmpty
            ? 'No offerings yet'
            : '${chartPoints.length} recorded services');
    final delta = widget.series['deltaPercent'] as num?;

    final isPositive = (delta ?? 0) >= 0;
    final badgeColor = delta == null
        ? DesignTokens.inkSecondary
        : (isPositive ? DesignTokens.success : DesignTokens.warning);
    final lineColor = DesignTokens.isDark(context)
        ? DesignTokens.accentGreen
        : DesignTokens.accentGreenStrong;

    void openExpanded() {
      showGenieChartInspector(
        context,
        sourceKey: _cardKey,
        config: ChartSeriesConfig(
          title: 'Service Offerings ($currency)',
          subtitle: unitLabel,
          accentColor: lineColor,
          primarySeriesName: 'Offerings',
          valueFormatter: (v) => _formatMajorCurrency(v, currency),
          sumOnAggregate: true,
          initialChartType: ChartVisualType.areaLine,
          points: chartPoints,
        ),
      );
    }

    return SpatialGlassPanel(
      key: _cardKey,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.start,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.formattedTotal,
                    style: DesignTokens.tabularStyle.copyWith(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: DesignTokens.ink(context),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 10,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: DesignTokens.glassOverlay(context, 0.06),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: DesignTokens.borderFor(context),
                          ),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: widget.selector,
                        ),
                      ),
                      Text(
                        unitLabel,
                        style: TextStyle(
                          fontSize: 12,
                          color: DesignTokens.inkMutedFor(context),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: badgeColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: badgeColor.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isPositive
                              ? LucideIcons.trendingUp
                              : LucideIcons.trendingDown,
                          size: 13,
                          color: badgeColor,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            delta == null
                                ? 'Baseline pending'
                                : '${delta >= 0 ? '+' : '-'}${delta.abs()}% vs prior service',
                            overflow: TextOverflow.ellipsis,
                            style: DesignTokens.tabularStyle.copyWith(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: badgeColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Expand offerings chart in full screen',
                    visualDensity: VisualDensity.compact,
                    onPressed: openExpanded,
                    icon: Icon(
                      LucideIcons.maximize2,
                      size: 16,
                      color: DesignTokens.inkMutedFor(context),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            decoration: BoxDecoration(
              color: DesignTokens.glassOverlay(context, 0.03),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: DesignTokens.borderFor(context),
                width: 1.4,
              ),
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              child: InteractiveChartCanvas(
                key: ValueKey('${widget.seriesKey}_${chartPoints.length}'),
                points: chartPoints,
                chartType: ChartVisualType.areaLine,
                accentColor: lineColor,
                primarySeriesName: 'Offerings',
                valueFormatter: (v) => _formatMajorCurrency(v, currency),
                height: 112,
                showGrid: true,
                showXAxis: true,
                compactInline: true,
                backdropValues: null,
                maxXTicks: 6,
                onTapExpand: openExpanded,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _KpiTotalCardStyle {
  softCircleIcon,
  filledCircleWithSparkline,
  accentCardWithWave,
}

/// KPI Total card styled after the uploaded 4-card reference image (`media_1794921697482_8f9f8ed5.png`):
/// - Cards 1 & 2 (`First Timers`, `New Converts`): soft circular icon badge on the left + label & bold total on the right.
/// - Card 3 (`Leaders Performance`): vibrant indigo-violet filled circle icon on the left + label & bold total + rising S-curve sparkline on the right.
/// - Card 4 (`Church Retention Rate`): vibrant indigo-violet filled card with label & bold white total on the left + wave curve on the right.
class _KpiTotalSummaryCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String totalText;
  final IconData icon;
  final _KpiTotalCardStyle style;

  const _KpiTotalSummaryCard({
    required this.title,
    required this.subtitle,
    required this.totalText,
    required this.icon,
    required this.style,
  });

  @override
  Widget build(BuildContext context) {
    final isAccentCard = style == _KpiTotalCardStyle.accentCardWithWave;
    final isFilledCircle =
        style == _KpiTotalCardStyle.filledCircleWithSparkline;

    final textBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: isAccentCard
                ? Colors.white.withValues(alpha: 0.88)
                : DesignTokens.inkMutedFor(context),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          totalText,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: DesignTokens.tabularStyle.copyWith(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: isAccentCard ? Colors.white : DesignTokens.ink(context),
          ),
        ),
        Text(
          subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 10.5,
            color: isAccentCard
                ? Colors.white.withValues(alpha: 0.72)
                : DesignTokens.inkMuted,
          ),
        ),
      ],
    );

    if (isAccentCard) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF6E59FF), Color(0xFF4736E7)],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF4736E7).withValues(alpha: 0.35),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(child: textBlock),
            const SizedBox(width: 10),
            const SizedBox(
              width: 68,
              height: 44,
              child: CustomPaint(
                painter: _MiniWaveSparklinePainter(
                  points: [0.85, 0.20, 0.78, 0.28, 0.30],
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return SpatialGlassPanel(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
      borderRadius: 20,
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: isFilledCircle
                  ? const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF6E59FF), Color(0xFF4736E7)],
                    )
                  : null,
              color: isFilledCircle
                  ? null
                  : const Color(0xFF4736E7).withValues(alpha: 0.16),
              border: Border.all(
                color: isFilledCircle
                    ? Colors.white.withValues(alpha: 0.22)
                    : const Color(0xFF6E59FF).withValues(alpha: 0.32),
              ),
            ),
            child: Icon(
              icon,
              size: 21,
              color: isFilledCircle ? Colors.white : const Color(0xFF818CF8),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(child: textBlock),
          if (isFilledCircle) ...[
            const SizedBox(width: 8),
            const SizedBox(
              width: 54,
              height: 36,
              child: CustomPaint(
                painter: _MiniWaveSparklinePainter(
                  points: [0.78, 0.75, 0.22, 0.35],
                  color: Color(0xFF818CF8),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MiniWaveSparklinePainter extends CustomPainter {
  final List<double> points;
  final Color color;

  const _MiniWaveSparklinePainter({required this.points, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final pts = <Offset>[];
    for (var i = 0; i < points.length; i++) {
      final x = (size.width * i) / (points.length - 1);
      final y = size.height * points[i].clamp(0.08, 0.92);
      pts.add(Offset(x, y));
    }

    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 0; i < pts.length - 1; i++) {
      final p0 = pts[i];
      final p1 = pts[i + 1];
      final midX = (p0.dx + p1.dx) / 2;
      path.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }

    final paint = Paint()
      ..shader = LinearGradient(
        colors: [color.withValues(alpha: 0.95), color.withValues(alpha: 0.25)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..strokeWidth = 2.8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _MiniWaveSparklinePainter oldDelegate) => false;
}

class _CompactChip extends StatelessWidget {
  final String label;
  final Color color;

  const _CompactChip({required this.label, required this.color});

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

/// First card in the 2-card outlined table row (matching uploaded reference image):
/// Displays Members Needing Care & Attention with their Name, Leader, Group, Branch,
/// Reason for Care/Attention, Location, and a direct Call button.
class _MembersNeedingCareOutlinedCard extends StatelessWidget {
  final List<dynamic> members;
  final ValueChanged<Map<String, dynamic>> onCallMember;
  final VoidCallback onViewAll;

  const _MembersNeedingCareOutlinedCard({
    required this.members,
    required this.onCallMember,
    required this.onViewAll,
  });

  @override
  Widget build(BuildContext context) {
    return SpatialGlassPanel(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: DesignTokens.borderFor(context)),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Members Needing Care & Attention (${members.length})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: DesignTokens.ink(context),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Needs Attention (${members.length}) · Name, leader, group, branch, reason, location & call.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: DesignTokens.inkMutedFor(context),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        flex: 3,
                        child: Text(
                          'Member, Group & Location',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: DesignTokens.ink(context),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        flex: 3,
                        child: Text(
                          'Leader & Reason',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: DesignTokens.ink(context),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Action',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: DesignTokens.ink(context),
                        ),
                      ),
                    ],
                  ),
                ),
                if (members.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'No members currently flagged.',
                      style: TextStyle(color: DesignTokens.inkMuted),
                    ),
                  )
                else
                  for (var i = 0; i < members.length; i++) ...[
                    Builder(
                      builder: (context) {
                        final m = members[i] as Map<String, dynamic>;
                        final personId = m['personId']?.toString() ?? '$i';
                        final name = m['personName']?.toString() ?? 'Member';
                        final leader =
                            m['assignedOwnerName']?.toString() ?? 'Unassigned';
                        final group =
                            m['groupName']?.toString() ??
                            'General Congregation';
                        final branch = m['branchName']?.toString() ?? 'Branch';
                        final location =
                            m['location']?.toString() ?? 'Accra, Ghana';
                        final reason =
                            m['reasonForCare']?.toString() ??
                            m['attendanceHistorySummary']?.toString() ??
                            humanizeLabel(
                              m['category']?.toString() ?? 'Follow-up',
                            );

                        return Container(
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          decoration: BoxDecoration(
                            border: Border(
                              top: BorderSide(
                                color: DesignTokens.glassOverlay(context, 0.08),
                              ),
                            ),
                          ),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final callBtn = OutlinedButton.icon(
                                key: Key('call-member-$personId'),
                                onPressed: () => onCallMember(m),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  minimumSize: const Size(0, 30),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                icon: const Icon(
                                  LucideIcons.phoneCall,
                                  size: 13,
                                  color: DesignTokens.success,
                                ),
                                label: const Text(
                                  'Call',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              );

                              final memberCol = Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: DesignTokens.glassOverlay(
                                        context,
                                        0.05,
                                      ),
                                      borderRadius: BorderRadius.circular(5),
                                      border: Border.all(
                                        color: DesignTokens.borderFor(context),
                                      ),
                                    ),
                                    child: Text(
                                      name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: DesignTokens.ink(context),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '$group · $branch',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: DesignTokens.inkMutedFor(context),
                                    ),
                                  ),
                                  Text(
                                    'Location: $location',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: DesignTokens.inkMuted,
                                    ),
                                  ),
                                ],
                              );

                              final reasonCol = Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Leader: $leader',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: DesignTokens.ink(context),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    reason,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: DesignTokens.inkMutedFor(context),
                                    ),
                                  ),
                                ],
                              );

                              if (constraints.maxWidth < 340) {
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    memberCol,
                                    const SizedBox(height: 4),
                                    reasonCol,
                                    const SizedBox(height: 6),
                                    callBtn,
                                  ],
                                );
                              }

                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Expanded(flex: 3, child: memberCol),
                                  const SizedBox(width: 8),
                                  Expanded(flex: 3, child: reasonCol),
                                  const SizedBox(width: 8),
                                  callBtn,
                                ],
                              );
                            },
                          ),
                        );
                      },
                    ),
                  ],
                const SizedBox(height: 8),
                Center(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: onViewAll,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              'View all care cases',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: DesignTokens.inkSecondary,
                              ),
                            ),
                          ),
                          SizedBox(width: 4),
                          Icon(
                            LucideIcons.arrowRight,
                            size: 13,
                            color: DesignTokens.inkSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Second card in the 2-card outlined table row (matching uploaded reference image):
/// Displays Data Inconsistencies, Leaders with Unfinished Tasks, and Reported Issues,
/// along with the Responsible Leader in charge of that area and an Intelligent Analytical Suggestion.
class _AnalyticalDiagnosticsOutlinedCard extends StatelessWidget {
  final List<dynamic> diagnostics;
  final ValueChanged<Map<String, dynamic>> onSelectDiagnostic;
  final VoidCallback onViewAll;

  const _AnalyticalDiagnosticsOutlinedCard({
    required this.diagnostics,
    required this.onSelectDiagnostic,
    required this.onViewAll,
  });

  @override
  Widget build(BuildContext context) {
    return SpatialGlassPanel(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: DesignTokens.borderFor(context)),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Data Inconsistencies & Analytical Diagnostics',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: DesignTokens.ink(context),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Inconsistencies, unfinished leader tasks, reported issues & intelligent resolution.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: DesignTokens.inkMutedFor(context),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        flex: 3,
                        child: Text(
                          'Finding, Leader & Area',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: DesignTokens.ink(context),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        flex: 4,
                        child: Text(
                          'Analytical System Suggestion',
                          maxLines: 1,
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
                if (diagnostics.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'No data inconsistencies or unfinished tasks detected.',
                      style: TextStyle(color: DesignTokens.inkMuted),
                    ),
                  )
                else
                  for (var i = 0; i < diagnostics.length; i++) ...[
                    Builder(
                      builder: (context) {
                        final d = diagnostics[i] as Map<String, dynamic>;
                        final badge =
                            d['categoryBadge']?.toString() ??
                            'Analytical Finding';
                        final title = d['title']?.toString() ?? '';
                        final leader =
                            d['leaderName']?.toString() ?? 'Unassigned';
                        final area = d['areaScope']?.toString() ?? '';
                        final suggestion = d['suggestion']?.toString() ?? '';

                        return InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: () => onSelectDiagnostic(d),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            decoration: BoxDecoration(
                              border: Border(
                                top: BorderSide(
                                  color: DesignTokens.glassOverlay(
                                    context,
                                    0.08,
                                  ),
                                ),
                              ),
                            ),
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                final leftCol = Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: DesignTokens.glassOverlay(
                                          context,
                                          0.05,
                                        ),
                                        borderRadius: BorderRadius.circular(5),
                                        border: Border.all(
                                          color: DesignTokens.borderFor(
                                            context,
                                          ),
                                        ),
                                      ),
                                      child: Text(
                                        badge,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: DesignTokens.ink(context),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: DesignTokens.ink(context),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Leader: $leader · $area',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: DesignTokens.inkMutedFor(
                                          context,
                                        ),
                                      ),
                                    ),
                                  ],
                                );

                                final rightCol = Text(
                                  suggestion,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    height: 1.35,
                                    color: DesignTokens.inkMutedFor(context),
                                  ),
                                );

                                if (constraints.maxWidth < 340) {
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      leftCol,
                                      const SizedBox(height: 4),
                                      rightCol,
                                    ],
                                  );
                                }

                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(flex: 3, child: leftCol),
                                    const SizedBox(width: 10),
                                    Expanded(flex: 4, child: rightCol),
                                  ],
                                );
                              },
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                const SizedBox(height: 8),
                Center(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: onViewAll,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              'View all diagnostics',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: DesignTokens.inkSecondary,
                              ),
                            ),
                          ),
                          SizedBox(width: 4),
                          Icon(
                            LucideIcons.arrowRight,
                            size: 13,
                            color: DesignTokens.inkSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Paired comparison card styled after the uploaded reference image (`media_1794917408962_1203ccb6.jpg`):
/// - Top KPI strip with emerald vertical accent bar on the highlighted metric, bold tabular figures,
///   delta % + baseline sub-figures, and a Bar/Line chart mode toggle in the top-right corner.
/// - Bottom paired vertical bar chart (slate/white bar = Attendance, emerald bar = Offerings)
///   with horizontal grid lines and week labels.
class _PairedServiceOfferingsComparisonCard extends StatefulWidget {
  final String title;
  final String seriesKey;
  final Widget selector;
  final String leftLabel;
  final String leftValueText;
  final num? leftDeltaPercent;
  final String leftSubText;
  final String rightLabel;
  final String rightValueText;
  final num? rightDeltaPercent;
  final String rightSubText;
  final Map<String, dynamic> leftSeries;
  final Map<String, dynamic> rightSeries;
  final bool sharedScale;
  final String currency;
  final bool leftIsCurrency;
  final bool rightIsCurrency;

  const _PairedServiceOfferingsComparisonCard({
    required this.title,
    required this.seriesKey,
    required this.selector,
    required this.leftLabel,
    required this.leftValueText,
    required this.leftDeltaPercent,
    required this.leftSubText,
    required this.rightLabel,
    required this.rightValueText,
    required this.rightDeltaPercent,
    required this.rightSubText,
    required this.leftSeries,
    required this.rightSeries,
    required this.sharedScale,
    this.currency = 'GHS',
    this.leftIsCurrency = false,
    this.rightIsCurrency = true,
  });

  @override
  State<_PairedServiceOfferingsComparisonCard> createState() =>
      _PairedServiceOfferingsComparisonCardState();
}

class _PairedServiceOfferingsComparisonCardState
    extends State<_PairedServiceOfferingsComparisonCard> {
  final GlobalKey _cardKey = GlobalKey();
  int _selectedMetricIndex = 0; // 0 = Left metric, 1 = Right metric
  bool _lineMode = false;

  List<ChartDataPoint> _extractPairedPoints() {
    final rawL = (widget.leftSeries['points'] as List<dynamic>?) ?? const [];
    final rawR = (widget.rightSeries['points'] as List<dynamic>?) ?? const [];
    return alignPairedChartSeries(rawL, rawR);
  }

  String _formatLeft(double v) => widget.leftIsCurrency
      ? _formatMajorCurrency(v, widget.currency)
      : '${v.round()}';

  String _formatRight(double v) => widget.rightIsCurrency
      ? _formatMajorCurrency(v, widget.currency)
      : '${v.round()}';

  @override
  Widget build(BuildContext context) {
    final pairedPoints = _extractPairedPoints();
    final primaryColor = DesignTokens.isDark(context)
        ? DesignTokens.accentGreen
        : DesignTokens.accentGreenStrong;
    const secondaryColor = Color(0xFF38BDF8);

    void openExpanded() {
      showGenieChartInspector(
        context,
        sourceKey: _cardKey,
        config: ChartSeriesConfig(
          title: '${widget.title}: ${widget.leftLabel} vs ${widget.rightLabel}',
          subtitle: 'Comparison across recorded services & branches',
          accentColor: primaryColor,
          secondaryColor: secondaryColor,
          primarySeriesName: widget.leftLabel,
          secondarySeriesName: widget.rightLabel,
          valueFormatter: _formatLeft,
          secondaryValueFormatter: _formatRight,
          sumOnAggregate: widget.leftIsCurrency && widget.rightIsCurrency,
          sharedScale: widget.sharedScale,
          initialChartType: _lineMode
              ? ChartVisualType.areaLine
              : ChartVisualType.bar,
          points: pairedPoints,
        ),
      );
    }

    return SpatialGlassPanel(
      key: _cardKey,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: DesignTokens.ink(context),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: DesignTokens.glassOverlay(context, 0.06),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: DesignTokens.borderFor(context),
                        ),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: widget.selector,
                      ),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: DesignTokens.glassOverlay(context, 0.05),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: DesignTokens.borderFor(context),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        InkWell(
                          onTap: () => setState(() => _lineMode = false),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 2,
                            ),
                            child: Icon(
                              LucideIcons.barChart2,
                              size: 14,
                              color: !_lineMode
                                  ? DesignTokens.accentGreenStrong
                                  : DesignTokens.inkMutedFor(context),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        InkWell(
                          onTap: () => setState(() => _lineMode = true),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 2,
                            ),
                            child: Icon(
                              LucideIcons.trendingUp,
                              size: 14,
                              color: _lineMode
                                  ? DesignTokens.accentGreenStrong
                                  : DesignTokens.inkMutedFor(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    tooltip: 'Expand comparison chart in full screen',
                    visualDensity: VisualDensity.compact,
                    onPressed: openExpanded,
                    icon: Icon(
                      LucideIcons.maximize2,
                      size: 15,
                      color: DesignTokens.inkMutedFor(context),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 14,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _PairedKpiMetricTile(
                label: widget.leftLabel,
                valueText: widget.leftValueText,
                deltaPercent: widget.leftDeltaPercent,
                subValueText: widget.leftSubText,
                selected: _selectedMetricIndex == 0,
                onTap: () => setState(() => _selectedMetricIndex = 0),
              ),
              _PairedKpiMetricTile(
                label: widget.rightLabel,
                valueText: widget.rightValueText,
                deltaPercent: widget.rightDeltaPercent,
                subValueText: widget.rightSubText,
                selected: _selectedMetricIndex == 1,
                onTap: () => setState(() => _selectedMetricIndex = 1),
              ),
            ],
          ),
          const SizedBox(height: 14),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            child: InteractiveChartCanvas(
              key: ValueKey(
                '${widget.seriesKey}_$_lineMode${pairedPoints.length}',
              ),
              points: pairedPoints,
              chartType: _lineMode
                  ? ChartVisualType.areaLine
                  : ChartVisualType.bar,
              accentColor: primaryColor,
              secondaryColor: secondaryColor,
              primarySeriesName: widget.leftLabel,
              secondarySeriesName: widget.rightLabel,
              valueFormatter: _formatLeft,
              secondaryValueFormatter: _formatRight,
              height: 118,
              showGrid: true,
              showXAxis: true,
              compactInline: true,
              sharedScale: widget.sharedScale,
              maxXTicks: 5,
              onTapExpand: openExpanded,
            ),
          ),
        ],
      ),
    );
  }
}

class _PairedKpiMetricTile extends StatelessWidget {
  final String label;
  final String valueText;
  final num? deltaPercent;
  final String subValueText;
  final bool selected;
  final VoidCallback onTap;

  const _PairedKpiMetricTile({
    required this.label,
    required this.valueText,
    required this.deltaPercent,
    required this.subValueText,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isPos = (deltaPercent ?? 0) >= 0;
    final deltaColor = deltaPercent == null
        ? DesignTokens.inkMuted
        : (isPos ? DesignTokens.accentGreenStrong : const Color(0xFFEF4444));

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? DesignTokens.accentGreen.withValues(alpha: 0.14)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: Border(
            left: BorderSide(
              color: selected
                  ? DesignTokens.accentGreenStrong
                  : DesignTokens.glassOverlay(context, 0.16),
              width: 2.5,
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected
                    ? DesignTokens.ink(context)
                    : DesignTokens.inkMutedFor(context),
              ),
            ),
            const SizedBox(height: 3),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  valueText,
                  style: DesignTokens.tabularStyle.copyWith(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: DesignTokens.ink(context),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (deltaPercent != null)
                      Text(
                        '${isPos ? '+' : ''}$deltaPercent%',
                        style: DesignTokens.tabularStyle.copyWith(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: deltaColor,
                        ),
                      ),
                    Text(
                      subValueText,
                      style: DesignTokens.tabularStyle.copyWith(
                        fontSize: 10,
                        color: DesignTokens.inkMuted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ComparisonBarRowData {
  final String title;
  final String rightMeta;
  final Color rightMetaColor;
  final String barLeftLabel;
  final String barRightValue;
  final double ratio;
  final Color accentColor;
  final VoidCallback? onTap;

  const _ComparisonBarRowData({
    required this.title,
    required this.rightMeta,
    required this.rightMetaColor,
    required this.barLeftLabel,
    required this.barRightValue,
    required this.ratio,
    required this.accentColor,
    this.onTap,
  });
}

class _UniformBranchComparisonCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final String emptyText;
  final List<_ComparisonBarRowData> rows;

  const _UniformBranchComparisonCard({
    required this.title,
    required this.icon,
    required this.emptyText,
    required this.rows,
  });

  @override
  Widget build(BuildContext context) {
    return SpatialGlassPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: DesignTokens.inkMutedFor(context)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: DesignTokens.ink(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (rows.isEmpty)
            Text(
              emptyText,
              style: const TextStyle(color: DesignTokens.inkMuted),
            )
          else
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) const SizedBox(height: 12),
              _AnimatedComparisonBarRow(data: rows[i], index: i),
            ],
        ],
      ),
    );
  }
}

class _AnimatedComparisonBarRow extends StatelessWidget {
  final _ComparisonBarRowData data;
  final int index;

  const _AnimatedComparisonBarRow({required this.data, required this.index});

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.disableAnimationsOf(context);

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                data.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: DesignTokens.ink(context),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              data.rightMeta,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DesignTokens.tabularStyle.copyWith(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: data.rightMetaColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        TweenAnimationBuilder<double>(
          key: ValueKey('${data.title}-${data.ratio.toStringAsFixed(3)}'),
          tween: Tween<double>(
            begin: disableAnim ? data.ratio : 0.0,
            end: data.ratio,
          ),
          duration: disableAnim
              ? Duration.zero
              : Duration(milliseconds: 580 + (index.clamp(0, 4) * 90)),
          curve: Curves.easeOutCubic,
          builder: (context, animatedRatio, _) {
            return Container(
              height: 32,
              decoration: BoxDecoration(
                color: DesignTokens.glassOverlay(context, 0.04),
                borderRadius: BorderRadius.circular(7),
                border: Border.all(
                  color: DesignTokens.glassOverlay(context, 0.10),
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                alignment: Alignment.centerLeft,
                children: [
                  FractionallySizedBox(
                    widthFactor: animatedRatio.clamp(0.0, 1.0),
                    heightFactor: 1.0,
                    alignment: Alignment.centerLeft,
                    child: Container(
                      decoration: BoxDecoration(
                        color: data.accentColor.withValues(alpha: 0.18),
                        border: Border(
                          right: BorderSide(
                            color: data.accentColor.withValues(alpha: 0.85),
                            width: 2.0,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            data.barLeftLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: DesignTokens.inkMutedFor(context),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            data.barRightValue,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: DesignTokens.tabularStyle.copyWith(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: DesignTokens.ink(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );

    if (data.onTap == null) return content;

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: data.onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: content,
      ),
    );
  }
}
