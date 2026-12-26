import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/models/app_models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/file_export_helper.dart';
import '../../core/theme/design_tokens.dart';
import '../../shared/widgets/common_widgets.dart';
import '../../shared/widgets/spatial_widgets.dart';

const List<(String, String)> kStandardReports = [
  ('REP-01', 'Attendance Summary & Trend'),
  ('REP-02', 'First-Timer Follow-Up Compliance'),
  ('REP-03', 'Shepherding & Visit Completion'),
  ('REP-04', 'Confirmed Absence & At-Risk Members'),
  ('REP-05', 'Membership Directory & Movement'),
  ('REP-06', 'Outreach & Inviter Effectiveness'),
  ('REP-07', 'Group Health & Roster Integrity'),
  ('REP-08', 'Leader & Worker Completion Leaderboard'),
  ('REP-09', 'Income Statement / Receipts & Payments'),
  ('REP-10', 'Expense vs Budget Report'),
  ('REP-11', 'Fund Balance & Restricted Fund Summary'),
  ('REP-12', 'Branch Financial Comparison'),
  ('REP-13', 'Weekly / Monthly Executive Leadership Pack'),
];

/// R01: Reports & Church Metrics Hub
class ReportsHubScreen extends ConsumerWidget {
  const ReportsHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Widget buildGroupPanel(String title, IconData icon, List<(String, String)> reports) {
      return SpatialGlassPanel(
        title: title,
        icon: icon,
        child: Column(
          children: [
            for (var i = 0; i < reports.length; i++) ...[
              if (i > 0) const Divider(height: 1),
              ListTile(
                leading: const Icon(LucideIcons.fileBarChart, color: DesignTokens.primaryPressed, size: 19),
                title: Text('${reports[i].$1} · ${reports[i].$2}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                trailing: const Icon(LucideIcons.chevronRight, size: 18),
                onTap: () => context.push('/reports/${reports[i].$1}'),
              ),
            ],
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Reports & Church Metrics'),
        actions: [
          IconButton(
            tooltip: 'Saved Views & Revisions',
            onPressed: () => context.push('/reports/revisions'),
            icon: const Icon(LucideIcons.fileBarChart),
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
                    const SizedBox(height: 8),
                    SpatialGlassPanel(
                      title: 'Church-Wide & Branch Participation Oversight',
                      subtitle: 'Filter activities, inspect member-by-meeting matrix, track confirmed absences, staff duties & export supported reports as CSV.',
                      icon: LucideIcons.clipboardList,
                      onTap: () => context.push('/oversight'),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ElevatedButton.icon(
                            onPressed: () => context.push('/oversight'),
                            icon: const Icon(LucideIcons.barChart3, size: 16),
                            label: const Text('Participation Oversight & Matrix'),
                          ),
                          OutlinedButton(onPressed: () => context.push('/reports/revisions'), child: const Text('Saved Views & Snapshots')),
                          OutlinedButton(onPressed: () => context.push('/reports/branches'), child: const Text('Branch Comparison')),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    buildGroupPanel('Attendance, People & Pastoral Care (REP-01 to REP-05)', LucideIcons.users, kStandardReports.sublist(0, 5)),
                    const SizedBox(height: 16),
                    buildGroupPanel('Outreach, Groups & Worker Accountability (REP-06 to REP-08)', LucideIcons.heartHandshake, kStandardReports.sublist(5, 8)),
                    const SizedBox(height: 16),
                    buildGroupPanel('Finance & Executive Packs (REP-09 to REP-13)', LucideIcons.wallet, kStandardReports.sublist(8)),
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

/// R02: Interactive Standard Report Viewer (Chart/Table Toggle, Formal Snapshot & Export)
class ReportDetailScreen extends ConsumerStatefulWidget {
  final String reportKey;
  const ReportDetailScreen({super.key, required this.reportKey});

  @override
  ConsumerState<ReportDetailScreen> createState() => _ReportDetailScreenState();
}

class _ReportDetailScreenState extends ConsumerState<ReportDetailScreen> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _report;
  String? _statusMsg;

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
        '/reports/${widget.reportKey}',
        tenantId: session.activeTenantId,
        query: {if (session.selectedBranchId != null) 'branchId': session.selectedBranchId!},
      );
      if (mounted) {
        setState(() {
          _report = res;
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

  Future<void> _export(String format) async {
    try {
      final session = ref.read(authSessionProvider);
      final res = await ref.read(apiClientProvider).postJson(
        '/reports/export',
        tenantId: session.activeTenantId,
        body: {
          'reportKey': widget.reportKey,
          'format': format,
          if (session.selectedBranchId != null) 'branchId': session.selectedBranchId,
          'immediate': true,
        },
      );
      final b64 = res['contentBase64'] as String? ?? '';
      final fileName = res['fileName'] as String? ?? '${widget.reportKey.toLowerCase()}.$format';
      final mimeType = res['mimeType'] as String? ?? 'application/octet-stream';
      if (b64.isEmpty) {
        if (mounted) {
          setState(() => _statusMsg = 'Exported $format (${res['status']}) with no immediate payload.');
        }
        return;
      }
      final saved = await saveBase64ExportFile(
        base64Content: b64,
        fileName: fileName,
        mimeType: mimeType,
      );
      if (mounted) {
        setState(() => _statusMsg = saved.userMessage);
      }
    } catch (e) {
      if (mounted) setState(() => _statusMsg = 'Export failed: $e');
    }
  }

  Future<void> _snapshot() async {
    try {
      final session = ref.read(authSessionProvider);
      final res = await ref.read(apiClientProvider).postJson(
        '/reports/snapshots',
        tenantId: session.activeTenantId,
        body: {
          'reportKey': widget.reportKey,
          if (session.selectedBranchId != null) 'branchId': session.selectedBranchId,
          'revisionReason': 'Formal governance snapshot',
        },
      );
      if (mounted) {
        setState(() => _statusMsg = 'Formal snapshot saved (revision ${res['revisionNumber']}).');
      }
    } catch (e) {
      if (mounted) setState(() => _statusMsg = 'Snapshot failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final metricsRaw = _report?['metrics'] as List<dynamic>? ?? const [];
    final columns = (_report?['columns'] as List<dynamic>? ?? const []).map((c) => c.toString()).toList();
    final rows = (_report?['rows'] as List<dynamic>? ?? const [])
        .map((r) => (r as List<dynamic>).map((cell) => cell?.toString() ?? '').toList())
        .toList();
    final summaryHeadline = _report?['summaryHeadline']?.toString();
    final completeness = _report?['completenessStatus']?.toString() ?? 'complete';
    final incompleteReasons = (_report?['incompleteReasons'] as List<dynamic>? ?? const []).map((e) => e.toString()).toList();

    final List<ChartPointItem> chartPoints = metricsRaw.isNotEmpty
        ? metricsRaw.map((m) {
            final mp = MetricPayload.fromJson(m as Map<String, dynamic>);
            return ChartPointItem(
              label: mp.displayName,
              value: mp.percentage ?? mp.numerator.toDouble(),
              formattedValue: mp.displaySummary,
            );
          }).toList()
        : rows.take(8).map((row) {
            final label = row.isNotEmpty ? row.first : 'Item';
            final valStr = row.length > 1 ? row[1] : '0';
            final numeric = double.tryParse(valStr.replaceAll(RegExp(r'[^0-9.-]'), '')) ?? 0.0;
            return ChartPointItem(
              label: label,
              value: numeric.abs(),
              formattedValue: row.length > 1 ? row.skip(1).join(' · ') : valStr,
            );
          }).toList();

    return Scaffold(
      appBar: AppBar(title: Text(_report?['title']?.toString() ?? widget.reportKey)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Padding(padding: const EdgeInsets.all(16), child: ErrorRetryView(message: _error!, onRetry: _load))
              : ListView(
                  padding: const EdgeInsets.all(DesignTokens.space16),
                  children: [
                    if (summaryHeadline != null && summaryHeadline.isNotEmpty) ...[
                      Text(summaryHeadline, style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 6),
                    ],
                    if (completeness == 'incomplete' || incompleteReasons.isNotEmpty) ...[
                      Card(
                        color: DesignTokens.warningSoft,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(
                            'Incomplete data disclosure: ${incompleteReasons.isEmpty ? 'Some source branch records are not yet finalised.' : incompleteReasons.join('; ')}',
                            style: const TextStyle(color: DesignTokens.warning, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ElevatedButton.icon(
                          onPressed: () => _export('csv'),
                          icon: const Icon(LucideIcons.download, size: 16),
                          label: const Text('Export CSV'),
                        ),
                        OutlinedButton(onPressed: _snapshot, child: const Text('Formal Snapshot')),
                      ],
                    ),
                    if (_statusMsg != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _statusMsg!,
                        style: TextStyle(
                          color: _statusMsg!.contains('failed') ? DesignTokens.danger : DesignTokens.success,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    if (chartPoints.isNotEmpty) ...[
                      AccessibleBarChart(
                        title: '${widget.reportKey} Summary Visualization & Data Table',
                        items: chartPoints,
                        valueLabel: 'Summary',
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (columns.isNotEmpty) ...[
                      Card(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: DataTable(
                            columns: columns.map((c) => DataColumn(label: Text(c))).toList(),
                            rows: rows
                                .map(
                                  (r) => DataRow(
                                    cells: List<DataCell>.generate(
                                      columns.length,
                                      (idx) => DataCell(Text(idx < r.length ? r[idx] : '')),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    ...metricsRaw.map(
                      (m) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: MetricPanel(metric: MetricPayload.fromJson(m as Map<String, dynamic>)),
                      ),
                    ),
                  ],
                ),
    );
  }
}

/// R03: Saved Report Views & Formal Snapshot Revisions
class SavedViewsAndRevisionsScreen extends ConsumerStatefulWidget {
  const SavedViewsAndRevisionsScreen({super.key});

  @override
  ConsumerState<SavedViewsAndRevisionsScreen> createState() => _SavedViewsAndRevisionsScreenState();
}

class _SavedViewsAndRevisionsScreenState extends ConsumerState<SavedViewsAndRevisionsScreen> {
  Map<String, dynamic>? _meta;
  bool _loading = true;
  String? _error;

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
      final res = await ref.read(apiClientProvider).getJson('/reports/meta', tenantId: ref.read(authSessionProvider).activeTenantId);
      if (mounted) {
        setState(() {
          _meta = res;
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
    final views = _meta?['savedViews'] as List<dynamic>? ?? const [];
    final snaps = _meta?['snapshots'] as List<dynamic>? ?? const [];
    final jobs = _meta?['exportJobs'] as List<dynamic>? ?? const [];

    return Scaffold(
      appBar: AppBar(title: const Text('Saved Views & Revisions')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Padding(padding: const EdgeInsets.all(16), child: ErrorRetryView(message: _error!, onRetry: _load))
              : ListView(
                  padding: const EdgeInsets.all(DesignTokens.space16),
                  children: [
                    Text('Saved Views (${views.length})', style: Theme.of(context).textTheme.titleMedium),
                    if (views.isEmpty) const ListTile(title: Text('No saved views yet.')),
                    ...views.map((v) {
                      final m = v as Map;
                      return Card(child: ListTile(title: Text('${m['title'] ?? m['name'] ?? 'View'} (${m['reportKey']})')));
                    }),
                    const SizedBox(height: 16),
                    Text('Formal Snapshots (${snaps.length})', style: Theme.of(context).textTheme.titleMedium),
                    if (snaps.isEmpty) const ListTile(title: Text('No formal snapshots generated yet.')),
                    ...snaps.map((s) {
                      final m = s as Map;
                      return Card(
                        child: ListTile(
                          title: Text('${m['reportKey']} · Rev ${m['revisionNumber']} (${m['completenessStatus']})'),
                          subtitle: Text('${m['dataAsOfUtc'] ?? m['createdAt'] ?? ''}'),
                        ),
                      );
                    }),
                    const SizedBox(height: 16),
                    Text('Export Jobs (${jobs.length})', style: Theme.of(context).textTheme.titleMedium),
                    if (jobs.isEmpty) const ListTile(title: Text('No export jobs yet.')),
                    ...jobs.map((j) {
                      final m = j as Map;
                      return Card(
                        child: ListTile(
                          title: Text('${m['reportKey']} · ${(m['format'] ?? '').toString().toUpperCase()} (${m['status']})'),
                          subtitle: Text('${m['createdAt'] ?? ''}'),
                        ),
                      );
                    }),
                  ],
                ),
    );
  }
}

/// R04: Branch Comparison View
class BranchComparisonScreen extends StatelessWidget {
  const BranchComparisonScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ReportDetailScreen(reportKey: 'REP-12');
  }
}
