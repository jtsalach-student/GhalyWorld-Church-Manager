import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/theme/design_tokens.dart';
import '../../shared/widgets/interactive_chart_viewer.dart';
import '../../shared/widgets/motion_widgets.dart';
import '../../shared/widgets/spatial_widgets.dart';
import '../finance/finance_screens.dart';

String _fmtDashboardMoney(dynamic minorRaw, String currency) {
  final minor = minorRaw is num ? minorRaw.toDouble() : (double.tryParse('${minorRaw ?? 0}') ?? 0.0);
  final major = minor / 100.0;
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

/// Expenses Chart + Quick Expense Entry + Church Performance Analysis
/// rendered strictly from live Lakebase Postgres metrics returned by GET /today.
class ChurchPerformanceAndExpensesSection extends StatefulWidget {
  final Map<String, dynamic> expenseSeries;
  final Map<String, dynamic> churchPerformance;
  final bool canAccessFinance;
  final VoidCallback? onDataChanged;

  const ChurchPerformanceAndExpensesSection({
    super.key,
    required this.expenseSeries,
    required this.churchPerformance,
    required this.canAccessFinance,
    this.onDataChanged,
  });

  @override
  State<ChurchPerformanceAndExpensesSection> createState() =>
      _ChurchPerformanceAndExpensesSectionState();
}

class _ChurchPerformanceAndExpensesSectionState
    extends State<ChurchPerformanceAndExpensesSection> {
  final GlobalKey _expenseChartKey = GlobalKey();

  Color _healthColor(String status) {
    return switch (status) {
      'Thriving' => DesignTokens.success,
      'Healthy' => DesignTokens.primary,
      'Steady' => DesignTokens.warning,
      'Needs Attention' => DesignTokens.danger,
      _ => DesignTokens.inkMuted,
    };
  }

  Color _severityColor(String severity) {
    return switch (severity) {
      'positive' => DesignTokens.success,
      'warning' => DesignTokens.warning,
      'critical' => DesignTokens.danger,
      _ => DesignTokens.primary,
    };
  }

  IconData _severityIcon(String severity) {
    return switch (severity) {
      'positive' => LucideIcons.trendingUp,
      'warning' => LucideIcons.alertTriangle,
      'critical' => LucideIcons.alertCircle,
      _ => LucideIcons.lightbulb,
    };
  }

  Future<void> _recordExpense(BuildContext context) async {
    final saved = await showRecordFinancePanel(context, initialKind: 'expense');
    if (saved == true) {
      widget.onDataChanged?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final expenseSeries = widget.expenseSeries;
    final churchPerformance = widget.churchPerformance;
    final canAccessFinance = widget.canAccessFinance;
    final isWide = MediaQuery.sizeOf(context).width >= 860;
    final currency = churchPerformance['currency']?.toString() ??
        expenseSeries['currency']?.toString() ??
        'GHS';

    final totalIncomeMinor = (churchPerformance['totalIncomeMinor'] as num? ?? 0).toDouble();
    final totalExpenseMinor = (expenseSeries['totalMinor'] as num? ??
            churchPerformance['totalExpenseMinor'] as num? ??
            0)
        .toDouble();
    final netSurplusMinor =
        (churchPerformance['netSurplusMinor'] as num? ?? (totalIncomeMinor - totalExpenseMinor))
            .toDouble();
    final expenseRatio = churchPerformance['expenseRatioPercent'] as num?;
    final givingPerAttendeeMinor = (churchPerformance['givingPerAttendeeMinor'] as num? ?? 0).toDouble();

    final expensePoints = (expenseSeries['points'] as List<dynamic>?) ?? const [];
    final byCategory = (expenseSeries['byCategory'] as List<dynamic>?) ?? const [];

    final overallScoreNum = churchPerformance['overallScore'] as num?;
    final overallScore = overallScoreNum?.toDouble() ?? 0.0;
    final healthStatus = churchPerformance['healthStatus']?.toString() ?? 'Getting Started';
    final healthCol = _healthColor(healthStatus);
    final pillars = (churchPerformance['pillars'] as List<dynamic>?) ?? const [];
    final insights = (churchPerformance['insights'] as List<dynamic>?) ?? const [];
    final attGrowth = churchPerformance['attendanceGrowthPercent'] as num?;
    final offGrowth = churchPerformance['offeringGrowthPercent'] as num?;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Church Expenses & Financial Balance Section
        if (canAccessFinance) ...[
          SpatialGlassPanel(
            title: 'Church Expenses & Financial Balance',
            subtitle: expensePoints.isEmpty
                ? 'Track ministry expenses to monitor net balance & stewardship'
                : '${expenseSeries['entryCount'] ?? expensePoints.length} expense records · Ratio: ${expenseRatio != null ? '${expenseRatio.toStringAsFixed(1)}%' : '—'}',
            icon: LucideIcons.receiptText,
            iconColor: DesignTokens.danger,
            animationIndex: 2,
            trailing: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                MotionPressScale(
                  child: FilledButton.icon(
                    onPressed: () => _recordExpense(context),
                    style: FilledButton.styleFrom(
                      backgroundColor: DesignTokens.danger,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    icon: const Icon(LucideIcons.plus, size: 15),
                    label: const Text('Record Expense'),
                  ),
                ),
                OutlinedButton(
                  onPressed: () => context.push('/finance'),
                  child: const Text('Open Finance'),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Summary Strip
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  children: [
                    _MiniMetricPill(
                      label: 'Total Income',
                      value: totalIncomeMinor / 100.0,
                      formatter: (v) => _fmtDashboardMoney((v * 100).round(), currency),
                      accent: DesignTokens.success,
                    ),
                    _MiniMetricPill(
                      label: 'Total Expenses',
                      value: totalExpenseMinor / 100.0,
                      formatter: (v) => _fmtDashboardMoney((v * 100).round(), currency),
                      accent: DesignTokens.danger,
                    ),
                    _MiniMetricPill(
                      label: 'Net Balance',
                      value: netSurplusMinor / 100.0,
                      formatter: (v) => _fmtDashboardMoney((v * 100).round(), currency),
                      accent: netSurplusMinor >= 0 ? DesignTokens.primary : DesignTokens.danger,
                    ),
                    if (givingPerAttendeeMinor > 0)
                      _MiniMetricPill(
                        label: 'Giving / Attendee',
                        value: givingPerAttendeeMinor / 100.0,
                        formatter: (v) => _fmtDashboardMoney((v * 100).round(), currency),
                        accent: const Color(0xFF8B5CF6),
                      ),
                  ],
                ),
                const SizedBox(height: 16),

                // Charts Row: Expenses Trend & Income vs Expense vs Category Breakdown
                if (isWide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 6,
                        child: _buildExpenseChartsPane(
                          context,
                          incomeMajor: totalIncomeMinor / 100.0,
                          expenseMajor: totalExpenseMinor / 100.0,
                          netMajor: (netSurplusMinor > 0 ? netSurplusMinor : 0) / 100.0,
                          expensePoints: expensePoints,
                          currency: currency,
                        ),
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        flex: 5,
                        child: _buildExpenseCategoriesPane(
                          context,
                          byCategory: byCategory,
                          currency: currency,
                        ),
                      ),
                    ],
                  )
                else ...[
                  _buildExpenseChartsPane(
                    context,
                    incomeMajor: totalIncomeMinor / 100.0,
                    expenseMajor: totalExpenseMinor / 100.0,
                    netMajor: (netSurplusMinor > 0 ? netSurplusMinor : 0) / 100.0,
                    expensePoints: expensePoints,
                    currency: currency,
                  ),
                  const SizedBox(height: 16),
                  _buildExpenseCategoriesPane(
                    context,
                    byCategory: byCategory,
                    currency: currency,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],

        // 2. Church Performance Analysis Section
        if (churchPerformance.isNotEmpty)
          SpatialGlassPanel(
            title: 'Church Performance Analysis',
            subtitle: 'Live health diagnostics computed from attendance, offerings, expenses & pastoral care',
            icon: LucideIcons.activity,
            iconColor: healthCol,
            animationIndex: 3,
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: healthCol.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: healthCol.withValues(alpha: 0.4)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: healthCol),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    healthStatus,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: healthCol,
                    ),
                  ),
                ],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (isWide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      _buildScoreGaugeColumn(context, overallScoreNum, overallScore, healthCol, attGrowth, offGrowth),
                      const SizedBox(width: 22),
                      Expanded(child: _buildPillarsGrid(context, pillars, isWide: true)),
                    ],
                  )
                else ...[
                  Center(
                    child: _buildScoreGaugeColumn(context, overallScoreNum, overallScore, healthCol, attGrowth, offGrowth),
                  ),
                  const SizedBox(height: 16),
                  _buildPillarsGrid(context, pillars, isWide: false),
                ],
                if (insights.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Divider(height: 1),
                  const SizedBox(height: 12),
                  Text(
                    'Actionable Performance Insights',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: DesignTokens.ink(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (var i = 0; i < insights.length; i++) ...[
                    if (i > 0) const SizedBox(height: 8),
                    Builder(builder: (context) {
                      final ins = insights[i] as Map<String, dynamic>;
                      final sev = ins['severity']?.toString() ?? 'info';
                      final col = _severityColor(sev);
                      final route = ins['deepLinkRoute']?.toString() ?? '/activities';
                      return InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => context.push(route),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: col.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: col.withValues(alpha: 0.25)),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(_severityIcon(sev), size: 18, color: col),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      ins['title']?.toString() ?? '',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                        color: DesignTokens.ink(context),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      ins['detail']?.toString() ?? '',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: DesignTokens.inkMutedFor(context),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(LucideIcons.chevronRight, size: 16, color: DesignTokens.inkMutedFor(context)),
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildExpenseChartsPane(
    BuildContext context, {
    required double incomeMajor,
    required double expenseMajor,
    required double netMajor,
    required List<dynamic> expensePoints,
    required String currency,
  }) {
    final parsedExpensePts = [
      for (final p in expensePoints)
        ChartDataPoint(
          label: (p as Map)['label']?.toString() ?? '',
          value: ((p)['value'] as num? ?? 0).toDouble(),
        ),
    ];

    void openExpanded() {
      showGenieChartInspector(
        context,
        sourceKey: _expenseChartKey,
        config: ChartSeriesConfig(
          title: 'Church Expenses ($currency)',
          subtitle: 'Expenses over time from Postgres ledger',
          accentColor: DesignTokens.danger,
          primarySeriesName: 'Expenses',
          valueFormatter: (v) => _fmtDashboardMoney((v * 100).round(), currency),
          sumOnAggregate: true,
          initialChartType: ChartVisualType.bar,
          points: parsedExpensePts,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (parsedExpensePts.isNotEmpty) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Expenses Trend (${parsedExpensePts.length} recorded dates)',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: DesignTokens.inkMutedFor(context),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Expand expenses chart in full screen',
                visualDensity: VisualDensity.compact,
                onPressed: openExpanded,
                icon: Icon(
                  LucideIcons.maximize2,
                  size: 14,
                  color: DesignTokens.inkMutedFor(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          KeyedSubtree(
            key: _expenseChartKey,
            child: InteractiveChartCanvas(
              points: parsedExpensePts,
              chartType: ChartVisualType.bar,
              accentColor: DesignTokens.danger,
              primarySeriesName: 'Expenses',
              valueFormatter: (v) => _fmtDashboardMoney((v * 100).round(), currency),
              height: 126,
              showGrid: true,
              showXAxis: true,
              compactInline: true,
              maxXTicks: 6,
              onTapExpand: openExpanded,
            ),
          ),
          const SizedBox(height: 12),
        ] else ...[
          Text(
            'Income vs Expenses Overview',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: DesignTokens.inkMutedFor(context),
            ),
          ),
          const SizedBox(height: 10),
        ],
        SpatialPillBarChart(
          height: 108,
          bars: [
            SpatialBarItem(
              label: 'Income',
              value: incomeMajor,
              highlighted: true,
              color: DesignTokens.success,
            ),
            SpatialBarItem(
              label: 'Expenses',
              value: expenseMajor,
              color: DesignTokens.danger,
            ),
            SpatialBarItem(
              label: 'Surplus',
              value: netMajor,
              color: DesignTokens.primary,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildExpenseCategoriesPane(
    BuildContext context, {
    required List<dynamic> byCategory,
    required String currency,
  }) {
    if (byCategory.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: DesignTokens.borderFor(context)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(LucideIcons.receiptText, size: 28, color: DesignTokens.inkMutedFor(context)),
            const SizedBox(height: 8),
            Text(
              'No expenses recorded yet',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: DesignTokens.ink(context),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Log utilities, rent, outreach, or ministry costs to see your live spending breakdown.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: DesignTokens.inkMutedFor(context)),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => _recordExpense(context),
              style: FilledButton.styleFrom(backgroundColor: DesignTokens.danger),
              icon: const Icon(LucideIcons.plus, size: 15),
              label: const Text('Record First Expense'),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Top Spending Categories',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: DesignTokens.inkMutedFor(context),
          ),
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < byCategory.take(5).length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          Builder(builder: (context) {
            final cat = byCategory[i] as Map<String, dynamic>;
            final share = ((cat['sharePercent'] as num?) ?? 0).toDouble();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        cat['label']?.toString() ?? cat['category']?.toString() ?? 'General',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: DesignTokens.ink(context),
                        ),
                      ),
                    ),
                    Text(
                      '${_fmtDashboardMoney(cat['totalMinor'], currency)} (${share.toStringAsFixed(0)}%)',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: DesignTokens.inkMutedFor(context),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                MotionAnimatedBar(
                  progress: (share / 100.0).clamp(0.0, 1.0),
                  color: DesignTokens.danger,
                  height: 7,
                ),
              ],
            );
          }),
        ],
      ],
    );
  }

  Widget _buildScoreGaugeColumn(
    BuildContext context,
    num? overallScoreNum,
    double overallScore,
    Color healthCol,
    num? attGrowth,
    num? offGrowth,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SpatialCircularGauge(
          size: 132,
          progress: overallScoreNum == null ? 0.0 : (overallScore / 100.0).clamp(0.0, 1.0),
          valueText: overallScoreNum == null ? '—' : '${overallScore.round()}',
          label: 'Health Score',
          activeColor: healthCol,
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: [
            if (attGrowth != null)
              _GrowthBadge(label: 'Attendance', delta: attGrowth.toDouble()),
            if (offGrowth != null)
              _GrowthBadge(label: 'Offerings', delta: offGrowth.toDouble()),
          ],
        ),
      ],
    );
  }

  Widget _buildPillarsGrid(
    BuildContext context,
    List<dynamic> pillars, {
    required bool isWide,
  }) {
    final cards = [
      for (final raw in pillars)
        Builder(builder: (context) {
          final p = raw as Map<String, dynamic>;
          final score = ((p['score'] as num?) ?? 0).toDouble();
          final col = score >= 75
              ? DesignTokens.success
              : score >= 50
                  ? DesignTokens.primary
                  : score > 0
                      ? DesignTokens.warning
                      : DesignTokens.inkMuted;
          return Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: DesignTokens.borderFor(context)),
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.white.withValues(alpha: 0.03)
                  : const Color(0xFFF8FAFC),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        p['label']?.toString() ?? '',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: DesignTokens.ink(context),
                        ),
                      ),
                    ),
                    Text(
                      '${score.round()}/100',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: col,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                MotionAnimatedBar(
                  progress: (score / 100.0).clamp(0.0, 1.0),
                  color: col,
                  height: 6,
                ),
                const SizedBox(height: 6),
                Text(
                  p['metricValue']?.toString() ?? '',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: DesignTokens.ink(context),
                  ),
                ),
                Text(
                  p['summary']?.toString() ?? '',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: DesignTokens.inkMutedFor(context),
                  ),
                ),
              ],
            ),
          );
        }),
    ];

    if (isWide && cards.length >= 2) {
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: cards[0]),
              const SizedBox(width: 10),
              Expanded(child: cards[1]),
            ],
          ),
          if (cards.length >= 4) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: cards[2]),
                const SizedBox(width: 10),
                Expanded(child: cards[3]),
              ],
            ),
          ],
        ],
      );
    }

    return Column(
      children: [
        for (var i = 0; i < cards.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          cards[i],
        ],
      ],
    );
  }
}

class _MiniMetricPill extends StatelessWidget {
  final String label;
  final double value;
  final String Function(double v) formatter;
  final Color accent;

  const _MiniMetricPill({
    required this.label,
    required this.value,
    required this.formatter,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: accent.withValues(alpha: 0.09),
        border: Border.all(color: accent.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: DesignTokens.inkMutedFor(context)),
          ),
          const SizedBox(height: 2),
          MotionAnimatedCounter(
            value: value,
            formatter: formatter,
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: accent),
          ),
        ],
      ),
    );
  }
}

class _GrowthBadge extends StatelessWidget {
  final String label;
  final double delta;

  const _GrowthBadge({required this.label, required this.delta});

  @override
  Widget build(BuildContext context) {
    final positive = delta >= 0;
    final col = positive ? DesignTokens.success : DesignTokens.danger;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: col.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$label ${positive ? '+' : ''}${delta.toStringAsFixed(1)}%',
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: col),
      ),
    );
  }
}
