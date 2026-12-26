import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/api_client.dart';
import '../../core/theme/design_tokens.dart';
import '../../shared/widgets/common_widgets.dart';
import '../../shared/widgets/interactive_chart_viewer.dart';
import '../../shared/widgets/motion_widgets.dart';
import '../../shared/widgets/skeletons.dart';
import '../../shared/widgets/spatial_widgets.dart';

const List<(String, String)> kExpenseCategories = [
  ('utilities', 'Utilities & Electricity'),
  ('rent_facility', 'Rent & Facility'),
  ('pastoral_staff', 'Pastoral & Staff Allowances'),
  ('outreach_missions', 'Outreach & Missions'),
  ('media_equipment', 'Media & Equipment'),
  ('maintenance', 'Maintenance & Repairs'),
  ('welfare_benevolence', 'Welfare & Benevolence'),
  ('admin_supplies', 'Admin & Supplies'),
  ('transport', 'Transport & Logistics'),
  ('general', 'General Ministry'),
];

const List<(String, String)> kIncomeCategories = [
  ('offering', 'Sunday & Service Offerings'),
  ('tithe', 'Tithes'),
  ('donation', 'Special Donations & Pledges'),
  ('general', 'General Income'),
];

const List<(String, String)> kPaymentMethods = [
  ('cash', 'Cash'),
  ('momo', 'Mobile Money (MoMo)'),
  ('bank_transfer', 'Bank Transfer'),
  ('card', 'Card'),
  ('cheque', 'Cheque'),
];

String _fmtCurrencyMinor(dynamic minorRaw, String currency) {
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

/// Reusable modal helper so both Finance screens and the Senior Pastor dashboard
/// can open the Record Expense / Income sheet with one tap.
Future<bool?> showRecordFinancePanel(
  BuildContext context, {
  String initialKind = 'expense',
}) {
  return showSpatialTaskPanel<bool>(
    context,
    title: initialKind == 'expense' ? 'Record Church Expense' : 'Record Money Entry',
    builder: (panelCtx) => _RecordFinanceForm(
      initialKind: initialKind,
      onCompleted: () => Navigator.of(panelCtx).pop(true),
    ),
  );
}

/// F01: Finance Overview with Multi-Currency KPIs, Expense Charts & Ledger Entries
class FinanceOverviewScreen extends ConsumerStatefulWidget {
  const FinanceOverviewScreen({super.key});

  @override
  ConsumerState<FinanceOverviewScreen> createState() => _FinanceOverviewScreenState();
}

class _FinanceOverviewScreenState extends ConsumerState<FinanceOverviewScreen> {
  final GlobalKey _financeExpenseChartKey = GlobalKey();
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _overview;
  String _entryFilter = 'all';

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    final session = ref.read(authSessionProvider);
    setState(() { _loading = true; _error = null; });

    try {
      final res = await ref.read(apiClientProvider).getJson(
        '/finance/overview',
        tenantId: session.activeTenantId,
        query: {if (session.selectedBranchId != null) 'branchId': session.selectedBranchId!},
      );
      if (mounted) setState(() { _overview = res; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e.messageOrString(e); _loading = false; });
    }
  }

  Future<void> _openRecordPanel(String kind) async {
    final saved = await showRecordFinancePanel(context, initialKind: kind);
    if (saved == true && mounted) {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authSessionProvider);
    final defaultCurrency = session.tenantContext?.defaultCurrency ?? 'GHS';
    final totals = _overview?['currencyTotals'] as List<dynamic>? ?? const [];
    final allEntries = _overview?['entries'] as List<dynamic>? ?? const [];
    final entries = _entryFilter == 'all'
        ? allEntries
        : allEntries.where((e) => (e as Map)['entryKind'] == _entryFilter).toList();
    final expenseSeries = (_overview?['expenseSeries'] as Map<String, dynamic>?) ?? const {};
    final expensePoints = (expenseSeries['points'] as List<dynamic>?) ?? const [];
    final expenseCategories = (expenseSeries['byCategory'] as List<dynamic>?) ?? const [];

    final primaryTotal = totals.isNotEmpty
        ? (totals.first as Map<String, dynamic>)
        : <String, dynamic>{
            'currency': defaultCurrency,
            'externalIncomePostedMinor': 0,
            'externalExpensePostedMinor': 0,
            'netBalanceMinor': 0,
            'expenseRatioPercent': null,
          };
    final activeCurrency = primaryTotal['currency']?.toString() ?? defaultCurrency;
    final incomeMinor = (primaryTotal['externalIncomePostedMinor'] as num? ?? 0).toDouble();
    final expenseMinor = (primaryTotal['externalExpensePostedMinor'] as num? ?? 0).toDouble();
    final netMinor = (primaryTotal['netBalanceMinor'] as num? ?? (incomeMinor - expenseMinor)).toDouble();
    final ratio = primaryTotal['expenseRatioPercent'] as num?;

    return Scaffold(
      appBar: AppBar(title: const Text('Church Finance & Expenses')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openRecordPanel('expense'),
        backgroundColor: DesignTokens.danger,
        foregroundColor: Colors.white,
        icon: const Icon(LucideIcons.receiptText),
        label: const Text('Record Expense'),
      ),
      body: SpatialBackdropShell(
        child: RefreshIndicator(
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
                      const SizedBox(height: 8),
                      SpatialGlassPanel(
                        padding: const EdgeInsets.all(14),
                        child: Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            ScopeSelector(onChanged: _load),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                FilledButton.icon(
                                  onPressed: () => _openRecordPanel('expense'),
                                  style: FilledButton.styleFrom(backgroundColor: DesignTokens.danger),
                                  icon: const Icon(LucideIcons.minusCircle, size: 16),
                                  label: const Text('Record Expense'),
                                ),
                                FilledButton.tonalIcon(
                                  onPressed: () => _openRecordPanel('income'),
                                  icon: const Icon(LucideIcons.plusCircle, size: 16),
                                  label: const Text('Record Income'),
                                ),
                                OutlinedButton(onPressed: () => context.push('/finance/reconcile'), child: const Text('Bank Reconcile')),
                                OutlinedButton(onPressed: () => context.push('/finance/budgets'), child: const Text('Funds & MoMo')),
                                OutlinedButton(onPressed: () => context.push('/reports'), child: const Text('Reports')),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      DelayedSkeletonWrapper(
                        isLoading: _loading,
                        skeleton: const SkeletonCardList(),
                        onRetry: _load,
                        child: _error != null
                            ? ErrorRetryView(message: _error!, onRetry: _load)
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // 1. Animated Financial KPI Cards
                                  LayoutBuilder(
                                    builder: (context, constraints) {
                                      final isWide = constraints.maxWidth >= 760;
                                      final kpis = [
                                        _FinanceKpiTile(
                                          label: 'Total Income (Offerings + Ledger)',
                                          value: incomeMinor / 100.0,
                                          currency: activeCurrency,
                                          accent: DesignTokens.success,
                                          icon: LucideIcons.trendingUp,
                                          index: 0,
                                        ),
                                        _FinanceKpiTile(
                                          label: 'Total Expenses',
                                          value: expenseMinor / 100.0,
                                          currency: activeCurrency,
                                          accent: DesignTokens.danger,
                                          icon: LucideIcons.receiptText,
                                          index: 1,
                                        ),
                                        _FinanceKpiTile(
                                          label: 'Net Church Balance',
                                          value: netMinor / 100.0,
                                          currency: activeCurrency,
                                          accent: netMinor >= 0 ? DesignTokens.primary : DesignTokens.danger,
                                          icon: LucideIcons.scale,
                                          index: 2,
                                        ),
                                      ];
                                      if (isWide) {
                                        return Row(
                                          children: [
                                            for (var i = 0; i < kpis.length; i++) ...[
                                              if (i > 0) const SizedBox(width: 12),
                                              Expanded(child: kpis[i]),
                                            ],
                                          ],
                                        );
                                      }
                                      return Column(
                                        children: [
                                          for (var i = 0; i < kpis.length; i++) ...[
                                            if (i > 0) const SizedBox(height: 10),
                                            kpis[i],
                                          ],
                                        ],
                                      );
                                    },
                                  ),
                                  const SizedBox(height: 16),

                                  // 2. Income vs Expenses Chart & Expense Category Breakdown
                                  LayoutBuilder(
                                    builder: (context, constraints) {
                                      final isWide = constraints.maxWidth >= 820;
                                      final comparisonCard = SpatialGlassPanel(
                                        title: 'Income vs Expenses ($activeCurrency)',
                                        subtitle: ratio != null
                                            ? 'Expense-to-income ratio: ${ratio.toStringAsFixed(1)}%'
                                            : 'Record income and expenses to compare stewardship',
                                        icon: LucideIcons.barChart3,
                                        animationIndex: 1,
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.stretch,
                                          children: [
                                            SpatialPillBarChart(
                                              height: 150,
                                              bars: [
                                                SpatialBarItem(
                                                  label: 'Income',
                                                  value: incomeMinor / 100.0,
                                                  highlighted: true,
                                                  color: DesignTokens.success,
                                                ),
                                                SpatialBarItem(
                                                  label: 'Expenses',
                                                  value: expenseMinor / 100.0,
                                                  color: DesignTokens.danger,
                                                ),
                                                SpatialBarItem(
                                                  label: 'Net',
                                                  value: (netMinor > 0 ? netMinor : 0) / 100.0,
                                                  color: DesignTokens.primary,
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 12),
                                            if (expensePoints.isNotEmpty)
                                              Builder(builder: (context) {
                                                final chartPts = [
                                                  for (final pt in expensePoints)
                                                    ChartDataPoint(
                                                      label: (pt as Map)['label']?.toString() ?? '',
                                                      value: ((pt)['value'] as num? ?? 0).toDouble(),
                                                    ),
                                                ];
                                                void openExpanded() {
                                                  showGenieChartInspector(
                                                    context,
                                                    sourceKey: _financeExpenseChartKey,
                                                    config: ChartSeriesConfig(
                                                      title: 'Church Expenses ($activeCurrency)',
                                                      subtitle: 'Full ledger expense timeline',
                                                      accentColor: DesignTokens.danger,
                                                      primarySeriesName: 'Expenses',
                                                      valueFormatter: (v) =>
                                                          _fmtCurrencyMinor((v * 100).round(), activeCurrency),
                                                      sumOnAggregate: true,
                                                      initialChartType: ChartVisualType.bar,
                                                      points: chartPts,
                                                    ),
                                                  );
                                                }
                                                return Column(
                                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                                  children: [
                                                    Row(
                                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                      children: [
                                                        Expanded(
                                                          child: Text(
                                                            'Expenses Trend (${chartPts.length} dates)',
                                                            style: TextStyle(
                                                              fontSize: 12.5,
                                                              fontWeight: FontWeight.w700,
                                                              color: DesignTokens.ink(context),
                                                            ),
                                                          ),
                                                        ),
                                                        IconButton(
                                                          tooltip: 'Expand expenses chart',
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
                                                      key: _financeExpenseChartKey,
                                                      child: InteractiveChartCanvas(
                                                        points: chartPts,
                                                        chartType: ChartVisualType.bar,
                                                        accentColor: DesignTokens.danger,
                                                        primarySeriesName: 'Expenses',
                                                        valueFormatter: (v) =>
                                                            _fmtCurrencyMinor((v * 100).round(), activeCurrency),
                                                        height: 118,
                                                        showGrid: true,
                                                        showXAxis: true,
                                                        compactInline: true,
                                                        maxXTicks: 6,
                                                        onTapExpand: openExpanded,
                                                      ),
                                                    ),
                                                  ],
                                                );
                                              }),
                                          ],
                                        ),
                                      );

                                      final breakdownCard = SpatialGlassPanel(
                                        title: 'Expenses by Category',
                                        subtitle: expenseCategories.isEmpty
                                            ? 'No expense categories recorded yet'
                                            : '${expenseCategories.length} active categories from Postgres',
                                        icon: LucideIcons.pieChart,
                                        animationIndex: 2,
                                        child: expenseCategories.isEmpty
                                            ? Padding(
                                                padding: const EdgeInsets.symmetric(vertical: 20),
                                                child: Column(
                                                  children: [
                                                    Icon(LucideIcons.receiptText, size: 32, color: DesignTokens.inkMutedFor(context)),
                                                    const SizedBox(height: 8),
                                                    Text(
                                                      'No church expenses logged yet.',
                                                      style: TextStyle(color: DesignTokens.inkMutedFor(context)),
                                                    ),
                                                    const SizedBox(height: 12),
                                                    FilledButton.icon(
                                                      onPressed: () => _openRecordPanel('expense'),
                                                      style: FilledButton.styleFrom(backgroundColor: DesignTokens.danger),
                                                      icon: const Icon(LucideIcons.plus, size: 16),
                                                      label: const Text('Record First Expense'),
                                                    ),
                                                  ],
                                                ),
                                              )
                                            : Column(
                                                children: [
                                                  for (var i = 0; i < expenseCategories.length; i++) ...[
                                                    if (i > 0) const SizedBox(height: 12),
                                                    Builder(builder: (context) {
                                                      final cat = expenseCategories[i] as Map<String, dynamic>;
                                                      final share = ((cat['sharePercent'] as num?) ?? 0).toDouble();
                                                      final catMinor = (cat['totalMinor'] as num?) ?? 0;
                                                      final count = (cat['count'] as num?) ?? 0;
                                                      return Column(
                                                        crossAxisAlignment: CrossAxisAlignment.stretch,
                                                        children: [
                                                          Row(
                                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                            children: [
                                                              Expanded(
                                                                child: Text(
                                                                  '${cat['label'] ?? cat['category']} ($count)',
                                                                  style: TextStyle(
                                                                    fontWeight: FontWeight.w600,
                                                                    fontSize: 13,
                                                                    color: DesignTokens.ink(context),
                                                                  ),
                                                                ),
                                                              ),
                                                              Text(
                                                                '${_fmtCurrencyMinor(catMinor, activeCurrency)} · ${share.toStringAsFixed(0)}%',
                                                                style: TextStyle(
                                                                  fontWeight: FontWeight.w700,
                                                                  fontSize: 12.5,
                                                                  color: DesignTokens.inkMutedFor(context),
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                          const SizedBox(height: 5),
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
                                              ),
                                      );

                                      if (isWide) {
                                        return Row(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Expanded(flex: 6, child: comparisonCard),
                                            const SizedBox(width: 14),
                                            Expanded(flex: 5, child: breakdownCard),
                                          ],
                                        );
                                      }
                                      return Column(
                                        children: [
                                          comparisonCard,
                                          const SizedBox(height: 14),
                                          breakdownCard,
                                        ],
                                      );
                                    },
                                  ),
                                  const SizedBox(height: 16),

                                  // 3. Recent Transactions with Filter
                                  SpatialGlassPanel(
                                    title: 'Recent Transactions (${entries.length})',
                                    icon: LucideIcons.fileText,
                                    animationIndex: 3,
                                    trailing: SegmentedButton<String>(
                                      segments: const [
                                        ButtonSegment(value: 'all', label: Text('All')),
                                        ButtonSegment(value: 'expense', label: Text('Expenses')),
                                        ButtonSegment(value: 'income', label: Text('Income')),
                                      ],
                                      selected: {_entryFilter},
                                      onSelectionChanged: (s) => setState(() => _entryFilter = s.first),
                                    ),
                                    child: entries.isEmpty
                                        ? Padding(
                                            padding: const EdgeInsets.symmetric(vertical: 16),
                                            child: Text(
                                              'No transactions recorded for this filter yet.',
                                              style: TextStyle(color: DesignTokens.inkMutedFor(context)),
                                            ),
                                          )
                                        : Column(
                                            children: [
                                              for (var i = 0; i < entries.take(35).length; i++) ...[
                                                if (i > 0) const Divider(height: 1),
                                                MotionStaggerRow(
                                                  index: i,
                                                  child: Builder(builder: (context) {
                                                    final m = entries[i] as Map<String, dynamic>;
                                                    final kind = m['entryKind']?.toString() ?? 'income';
                                                    final isExp = kind == 'expense';
                                                    final cur = m['currency']?.toString() ?? activeCurrency;
                                                    final amtFormatted = _fmtCurrencyMinor(m['amountMinor'], cur);
                                                    final catLabel = m['categoryLabel']?.toString() ?? m['category']?.toString() ?? 'General';
                                                    final date = m['transactionDate']?.toString() ?? '';
                                                    final method = m['paymentMethod']?.toString() ?? 'cash';
                                                    return ListTile(
                                                      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                                      leading: CircleAvatar(
                                                        backgroundColor: (isExp ? DesignTokens.danger : DesignTokens.success).withValues(alpha: 0.14),
                                                        child: Icon(
                                                          isExp ? LucideIcons.arrowUpRight : LucideIcons.arrowDownLeft,
                                                          size: 18,
                                                          color: isExp ? DesignTokens.danger : DesignTokens.success,
                                                        ),
                                                      ),
                                                      title: Text(
                                                        m['description']?.toString() ?? 'Entry',
                                                        style: const TextStyle(fontWeight: FontWeight.w600),
                                                      ),
                                                      subtitle: Text('$catLabel · $date · ${method.toUpperCase()}'),
                                                      trailing: Row(
                                                        mainAxisSize: MainAxisSize.min,
                                                        children: [
                                                          Text(
                                                            '${isExp ? '-' : '+'}$amtFormatted',
                                                            style: TextStyle(
                                                              fontWeight: FontWeight.w800,
                                                              color: isExp ? DesignTokens.danger : DesignTokens.success,
                                                            ),
                                                          ),
                                                          const SizedBox(width: 6),
                                                          const Icon(LucideIcons.chevronRight, size: 16),
                                                        ],
                                                      ),
                                                      onTap: () => context.push('/finance/entries/${m['id']}'),
                                                    );
                                                  }),
                                                ),
                                              ],
                                            ],
                                          ),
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
    );
  }
}

class _FinanceKpiTile extends StatelessWidget {
  final String label;
  final double value;
  final String currency;
  final Color accent;
  final IconData icon;
  final int index;

  const _FinanceKpiTile({
    required this.label,
    required this.value,
    required this.currency,
    required this.accent,
    required this.icon,
    required this.index,
  });

  @override
  Widget build(BuildContext context) {
    return SpatialGlassPanel(
      animationIndex: index,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: accent, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 12, color: DesignTokens.inkMutedFor(context)),
                ),
                const SizedBox(height: 4),
                MotionAnimatedCounter(
                  value: value,
                  formatter: (v) => _fmtCurrencyMinor((v * 100).round(), currency),
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: DesignTokens.ink(context),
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

extension on Object {
  String messageOrString(Object e) => e is ApiException ? '${e.code}: ${e.message}' : e.toString();
}

/// F02: Record Income, Expense or Inter-Branch Transfer
class RecordFinanceScreen extends StatelessWidget {
  final String initialKind;
  const RecordFinanceScreen({super.key, this.initialKind = 'expense'});

  @override
  Widget build(BuildContext context) {
    return SpatialSecondaryShell(
      title: initialKind == 'expense' ? 'Record Church Expense' : 'Record Money Entry',
      child: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          SpatialGlassPanel(
            child: _RecordFinanceForm(
              initialKind: initialKind,
              onCompleted: () => context.pop(true),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecordFinanceForm extends ConsumerStatefulWidget {
  final VoidCallback onCompleted;
  final String initialKind;
  const _RecordFinanceForm({required this.onCompleted, this.initialKind = 'expense'});

  @override
  ConsumerState<_RecordFinanceForm> createState() => _RecordFinanceFormState();
}

class _RecordFinanceFormState extends ConsumerState<_RecordFinanceForm> {
  final _amountCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  late String _entryKind;
  String _category = 'utilities';
  String _paymentMethod = 'cash';
  DateTime _transactionDate = DateTime.now();
  bool _isInterBranch = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _entryKind = widget.initialKind;
    _category = _entryKind == 'income' ? 'offering' : 'utilities';
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _descCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  String _isoDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _transactionDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (picked != null && mounted) {
      setState(() => _transactionDate = picked);
    }
  }

  Future<void> _submit() async {
    final amountVal = double.tryParse(_amountCtrl.text.trim().replaceAll(',', ''));
    if (amountVal == null || amountVal <= 0) {
      setState(() => _error = 'Please enter a valid amount greater than 0.');
      return;
    }
    if (_descCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Please enter a short description or vendor memo.');
      return;
    }

    final session = ref.read(authSessionProvider);
    final branches = session.tenantContext?.branches ?? const [];
    final branchId = session.selectedBranchId ?? (branches.isNotEmpty ? branches.first.id : null);
    final currency = session.tenantContext?.defaultCurrency ?? 'GHS';

    final payload = <String, dynamic>{
      'branchId': ?branchId,
      'entryKind': _entryKind,
      'category': _category,
      'paymentMethod': _paymentMethod,
      'currency': currency,
      'amountMajor': amountVal.toStringAsFixed(2),
      'transactionDate': _isoDate(_transactionDate),
      'description': _descCtrl.text.trim(),
      if (_notesCtrl.text.trim().isNotEmpty) 'notes': _notesCtrl.text.trim(),
      'isInterBranchTransfer': _isInterBranch,
    };

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      // Single idempotent submission via syncOutboxProvider (sends once online with a single clientActionId,
      // or queues offline on network error — preventing duplicate ledger entries).
      await ref.read(syncOutboxProvider.notifier).submitOrQueue(
            actionType: 'finance_entry',
            endpointPath: '/finance/entries',
            payload: payload,
          );
      if (mounted) widget.onCompleted();
    } on ApiException catch (e) {
      if (mounted) setState(() { _error = e.message; _saving = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _saving = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = ref.watch(authSessionProvider).tenantContext?.defaultCurrency ?? 'GHS';
    final categories = _entryKind == 'income' ? kIncomeCategories : kExpenseCategories;
    final activeCategory = categories.any((c) => c.$1 == _category) ? _category : categories.first.$1;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'expense', icon: Icon(LucideIcons.receiptText, size: 15), label: Text('Expense')),
            ButtonSegment(value: 'income', icon: Icon(LucideIcons.trendingUp, size: 15), label: Text('Income')),
            ButtonSegment(value: 'transfer', icon: Icon(LucideIcons.arrowLeftRight, size: 15), label: Text('Transfer')),
          ],
          selected: {_entryKind},
          onSelectionChanged: _saving
              ? null
              : (s) {
                  final next = s.first;
                  setState(() {
                    _entryKind = next;
                    _category = next == 'income' ? 'offering' : 'utilities';
                    _error = null;
                  });
                },
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _amountCtrl,
          enabled: !_saving,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Amount ($currency) *',
            hintText: 'e.g. 450.00',
            prefixIcon: const Icon(LucideIcons.banknote),
          ),
        ),
        const SizedBox(height: 12),
        if (_entryKind != 'transfer') ...[
          DropdownButtonFormField<String>(
            initialValue: activeCategory,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: _entryKind == 'expense' ? 'Expense Category' : 'Income Category',
              prefixIcon: const Icon(LucideIcons.tag),
            ),
            items: [
              for (final c in categories)
                DropdownMenuItem(value: c.$1, child: Text(c.$2)),
            ],
            onChanged: _saving ? null : (v) => setState(() => _category = v ?? activeCategory),
          ),
          const SizedBox(height: 12),
        ],
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _paymentMethod,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Payment Method',
                  prefixIcon: Icon(LucideIcons.creditCard),
                ),
                items: [
                  for (final m in kPaymentMethods)
                    DropdownMenuItem(value: m.$1, child: Text(m.$2)),
                ],
                onChanged: _saving ? null : (v) => setState(() => _paymentMethod = v ?? 'cash'),
              ),
            ),
            const SizedBox(width: 10),
            OutlinedButton.icon(
              onPressed: _saving ? null : _pickDate,
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16)),
              icon: const Icon(LucideIcons.calendar, size: 16),
              label: Text(_isoDate(_transactionDate)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _descCtrl,
          enabled: !_saving,
          decoration: InputDecoration(
            labelText: _entryKind == 'expense'
                ? 'Expense Description / Vendor *'
                : 'Description / Memo *',
            hintText: _entryKind == 'expense'
                ? 'e.g. ECG electricity bill, Sound mixer repair'
                : 'e.g. Thanksgiving special seed',
            prefixIcon: const Icon(LucideIcons.fileText),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _notesCtrl,
          enabled: !_saving,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Optional Notes / Receipt Ref',
          ),
        ),
        if (_entryKind == 'transfer')
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Inter-Branch Transfer (Eliminated in Church-Wide Rollup)'),
            value: _isInterBranch,
            onChanged: (v) => setState(() => _isInterBranch = v),
          ),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, style: const TextStyle(color: DesignTokens.danger, fontSize: 13)),
        ],
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _saving ? null : _submit,
          style: FilledButton.styleFrom(
            backgroundColor: _entryKind == 'expense' ? DesignTokens.danger : DesignTokens.primary,
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          icon: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : Icon(_entryKind == 'expense' ? LucideIcons.receiptText : LucideIcons.check, size: 17),
          label: Text(
            _saving
                ? 'Saving to Database...'
                : _entryKind == 'expense'
                    ? 'Save Expense'
                    : _entryKind == 'income'
                        ? 'Save Income'
                        : 'Save Transfer',
          ),
        ),
      ],
    );
  }
}

/// F03: Entry Approval, Separation-of-Duties Guard & Immutable Reversal
class EntryDetailScreen extends ConsumerStatefulWidget {
  final String entryId;
  const EntryDetailScreen({super.key, required this.entryId});

  @override
  ConsumerState<EntryDetailScreen> createState() => _EntryDetailScreenState();
}

class _EntryDetailScreenState extends ConsumerState<EntryDetailScreen> {
  final _reasonCtrl = TextEditingController(text: 'Audit correction reversal');
  String? _statusMsg;
  String? _error;

  @override
  void dispose() {
    _reasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _act(String action) async {
    setState(() { _error = null; _statusMsg = null; });
    try {
      final res = await ref.read(apiClientProvider).postJson(
        '/finance/entries/act',
        tenantId: ref.read(authSessionProvider).activeTenantId,
        body: {'journalEntryId': widget.entryId, 'action': action},
      );
      if (mounted) setState(() => _statusMsg = 'Updated status: ${res['status']}');
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = '${e.code}: ${e.message}');
    }
  }

  Future<void> _reverse() async {
    setState(() { _error = null; _statusMsg = null; });
    try {
      final res = await ref.read(apiClientProvider).postJson(
        '/finance/entries/reverse',
        tenantId: ref.read(authSessionProvider).activeTenantId,
        body: {'originalEntryId': widget.entryId, 'reason': _reasonCtrl.text.trim()},
      );
      if (mounted) setState(() => _statusMsg = 'Reversal entry created: ${res['reversalEntryId']}');
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = '${e.code}: ${e.message}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Journal Entry Controls')),
      body: ListView(
        padding: const EdgeInsets.all(DesignTokens.space16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(DesignTokens.space16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Entry ID: ${widget.entryId}', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ElevatedButton(onPressed: () => _act('approve'), child: const Text('Approve')),
                      ElevatedButton(onPressed: () => _act('post'), child: const Text('Approve & Post')),
                      OutlinedButton(onPressed: () => _act('return'), child: const Text('Return to Preparer')),
                      OutlinedButton(onPressed: () => _act('reject'), child: const Text('Reject')),
                    ],
                  ),
                  const Divider(height: 32),
                  Text('Immutable Reversal (For Posted Entries Only)', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  TextField(controller: _reasonCtrl, decoration: const InputDecoration(labelText: 'Reversal Reason *')),
                  const SizedBox(height: 8),
                  OutlinedButton(onPressed: _reverse, child: const Text('Post Offsetting Reversal Entry')),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: const TextStyle(color: DesignTokens.danger)),
                  ],
                  if (_statusMsg != null) ...[
                    const SizedBox(height: 12),
                    Text(_statusMsg!, style: const TextStyle(color: DesignTokens.success)),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// F04: Transaction Register
class TransactionRegisterScreen extends StatelessWidget {
  const TransactionRegisterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const FinanceOverviewScreen();
  }
}

/// F05: Bank Statement Reconciliation
class BankReconcileScreen extends ConsumerStatefulWidget {
  const BankReconcileScreen({super.key});

  @override
  ConsumerState<BankReconcileScreen> createState() => _BankReconcileScreenState();
}

class _BankReconcileScreenState extends ConsumerState<BankReconcileScreen> {
  final _balanceCtrl = TextEditingController(text: '0.00');
  String? _statusMsg;

  @override
  void dispose() {
    _balanceCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bank Reconciliation')),
      body: ListView(
        padding: const EdgeInsets.all(DesignTokens.space16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(DesignTokens.space16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Match Posted Entries Against Statement Closing Balance', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 12),
                  TextField(controller: _balanceCtrl, decoration: const InputDecoration(labelText: 'Statement Closing Balance (Major)')),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () => setState(() => _statusMsg = 'Select posted entries via /finance/reconcile API with accountId & matchedJournalEntryIds.'),
                    child: const Text('Check Reconciliation Readiness'),
                  ),
                  if (_statusMsg != null) ...[
                    const SizedBox(height: 8),
                    Text(_statusMsg!),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// F06: Restricted Funds, Budgets & Ghana MoMo/Paystack Integration Status
class BudgetsAndGatewaysScreen extends ConsumerWidget {
  const BudgetsAndGatewaysScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Funds & Payment Gateways')),
      body: ListView(
        padding: const EdgeInsets.all(DesignTokens.space16),
        children: const [
          Card(
            child: ListTile(
              leading: Icon(LucideIcons.wallet, color: DesignTokens.primary),
              title: Text('Restricted Funds Enforcement'),
              subtitle: Text('Designated Welfare & Building Funds require matching fund allocations on disbursement.'),
            ),
          ),
          SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: Icon(LucideIcons.shield, color: DesignTokens.warning),
              title: Text('Ghana MoMo / Paystack Webhook Adapter'),
              subtitle: Text('HMAC-SHA256 webhook verification implemented at /api/webhooks/payment. Awaiting live Paystack/MoMo merchant webhook secret.'),
            ),
          ),
        ],
      ),
    );
  }
}
