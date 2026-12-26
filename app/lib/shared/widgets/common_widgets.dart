import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/models/app_models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/design_tokens.dart';
import 'error_handling.dart';

class SyncStatusChip extends ConsumerWidget {
  const SyncStatusChip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.watch(syncOutboxProvider);

    if (sync.conflictCount > 0) {
      return ActionChip(
        avatar: const Icon(LucideIcons.alertTriangle, size: 16, color: DesignTokens.danger),
        label: Text('${sync.conflictCount} Conflict'),
        backgroundColor: DesignTokens.dangerSoft,
        onPressed: () => context.push('/settings'),
      );
    }

    if (sync.queuedCount > 0) {
      return ActionChip(
        avatar: sync.isSyncing
            ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(LucideIcons.wifiOff, size: 16, color: DesignTokens.warning),
        label: Text(sync.isSyncing ? 'Syncing...' : '${sync.queuedCount} Queued'),
        backgroundColor: DesignTokens.warningSoft,
        onPressed: () => ref.read(syncOutboxProvider.notifier).syncNow(),
      );
    }

    return const Chip(
      avatar: Icon(LucideIcons.checkCircle, size: 15, color: DesignTokens.success),
      label: Text('Synced'),
      backgroundColor: DesignTokens.successSoft,
      side: BorderSide.none,
    );
  }
}

/// Branch selector rendered ONLY when a workspace has more than one branch.
class ScopeSelector extends ConsumerWidget {
  final VoidCallback? onChanged;
  const ScopeSelector({super.key, this.onChanged});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authSessionProvider);
    final ctx = session.tenantContext;
    if (ctx == null || ctx.branches.length <= 1 || !ctx.isSeniorPastor) {
      return const SizedBox.shrink();
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 240),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: DesignTokens.space12),
        decoration: BoxDecoration(
          color: DesignTokens.surfaceFor(context),
          borderRadius: BorderRadius.circular(DesignTokens.radiusPill),
          border: Border.all(color: DesignTokens.borderFor(context)),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String?>(
            value: session.selectedBranchId,
            isExpanded: true,
            dropdownColor: DesignTokens.surfaceFor(context),
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: DesignTokens.ink(context)),
            icon: Icon(Icons.keyboard_arrow_down, size: 18, color: DesignTokens.ink(context)),
            borderRadius: BorderRadius.circular(DesignTokens.radiusCard),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text(
                  'All Branches',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
              ...ctx.branches.map(
                (b) => DropdownMenuItem<String?>(
                  value: b.id,
                  child: Text(
                    b.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
            onChanged: (branchId) {
              ref.read(authSessionProvider.notifier).selectScope(branchId: branchId);
              onChanged?.call();
            },
          ),
        ),
      ),
    );
  }
}

class MetricPanel extends StatelessWidget {
  final MetricPayload metric;
  final VoidCallback? onDrilldown;

  const MetricPanel({
    super.key,
    required this.metric,
    this.onDrilldown,
  });

  @override
  Widget build(BuildContext context) {
    final incomplete = metric.completenessStatus != 'complete';
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(DesignTokens.radiusCard),
        onTap: onDrilldown,
        child: Padding(
          padding: const EdgeInsets.all(DesignTokens.space16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      metric.displayName,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  if (incomplete)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: DesignTokens.warningSoft,
                        borderRadius: BorderRadius.circular(DesignTokens.radiusPill),
                      ),
                      child: const Text(
                        'Incomplete Data',
                        style: TextStyle(color: DesignTokens.warning, fontSize: 11, fontWeight: FontWeight.w700),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: DesignTokens.space8),
              Text(
                metric.displaySummary,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: DesignTokens.accentGreenStrong,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              if (metric.incompleteReasons.isNotEmpty) ...[
                const SizedBox(height: DesignTokens.space8),
                Text(
                  metric.incompleteReasons.join(' • '),
                  style: const TextStyle(color: DesignTokens.warning, fontSize: 12),
                ),
              ],
              const SizedBox(height: DesignTokens.space8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'TZ: ${metric.branchTimezone}',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12),
                    ),
                  ),
                  if (onDrilldown != null)
                    const Icon(LucideIcons.chevronRight, size: 18, color: DesignTokens.inkMuted),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ErrorRetryView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  final VoidCallback? onRefresh;

  const ErrorRetryView({
    super.key,
    required this.message,
    required this.onRetry,
    this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return TypedErrorBanner(
      error: message,
      onRetry: onRetry,
      onRefresh: onRefresh ?? onRetry,
    );
  }
}

class EmptyStateView extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyStateView({
    super.key,
    required this.title,
    required this.subtitle,
    this.icon = LucideIcons.sun,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(DesignTokens.space24),
      decoration: BoxDecoration(
        color: DesignTokens.surfaceFor(context),
        borderRadius: BorderRadius.circular(DesignTokens.radiusCard),
        border: Border.all(color: DesignTokens.borderFor(context)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 36, color: DesignTokens.accentGreenStrong),
          const SizedBox(height: DesignTokens.space12),
          Text(title, style: Theme.of(context).textTheme.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: DesignTokens.space4),
          Text(subtitle, style: Theme.of(context).textTheme.bodyMedium, textAlign: TextAlign.center),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: DesignTokens.space16),
            ElevatedButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

/// Accessible bar chart with toggleable tabular [DataTable] equivalent for
/// screen readers and keyboard navigation.
class AccessibleBarChart extends StatefulWidget {
  final String title;
  final List<ChartPointItem> items;
  final String valueLabel;

  const AccessibleBarChart({
    super.key,
    required this.title,
    required this.items,
    this.valueLabel = 'Value',
  });

  @override
  State<AccessibleBarChart> createState() => _AccessibleBarChartState();
}

class ChartPointItem {
  final String label;
  final double value;
  final String formattedValue;

  const ChartPointItem({
    required this.label,
    required this.value,
    required this.formattedValue,
  });
}

class _AccessibleBarChartState extends State<AccessibleBarChart> {
  bool _showTable = false;

  @override
  Widget build(BuildContext context) {
    final maxVal = widget.items.fold<double>(1.0, (m, e) => e.value > m ? e.value : m);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(DesignTokens.space16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(widget.title, style: Theme.of(context).textTheme.titleMedium)),
                TextButton(
                  key: const Key('toggle-chart-table'),
                  onPressed: () => setState(() => _showTable = !_showTable),
                  child: Text(_showTable ? 'Show Chart' : 'Table View'),
                ),
              ],
            ),
            const SizedBox(height: DesignTokens.space12),
            if (widget.items.isEmpty)
              const Text('No data points available for the selected range.')
            else if (_showTable)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columns: [
                    const DataColumn(label: Text('Category')),
                    DataColumn(label: Text(widget.valueLabel), numeric: true),
                  ],
                  rows: widget.items
                      .map(
                        (item) => DataRow(
                          cells: [
                            DataCell(Text(item.label)),
                            DataCell(Text(item.formattedValue)),
                          ],
                        ),
                      )
                      .toList(),
                ),
              )
            else
              Column(
                children: widget.items.map((item) {
                  final fraction = (item.value / maxVal).clamp(0.0, 1.0);
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: DesignTokens.space4),
                    child: Semantics(
                      label: '${item.label}: ${item.formattedValue}',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(child: Text(item.label, style: const TextStyle(fontSize: 13))),
                              Text(
                                item.formattedValue,
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(DesignTokens.radiusPill),
                            child: LinearProgressIndicator(
                              value: fraction,
                              minHeight: 8,
                              backgroundColor: DesignTokens.surfaceAlt,
                              color: DesignTokens.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
          ],
        ),
      ),
    );
  }
}

String formatMoneyMinor(int minor, String currency) {
  final sign = minor < 0 ? '-' : '';
  final abs = minor.abs();
  final major = abs ~/ 100;
  final cents = (abs % 100).toString().padLeft(2, '0');
  return '$sign$currency $major.$cents';
}

class ReportStatusChip extends StatelessWidget {
  final String status;
  final bool overdue;

  const ReportStatusChip({
    super.key,
    required this.status,
    this.overdue = false,
  });

  @override
  Widget build(BuildContext context) {
    final effective = (overdue && status != 'complete' && status != 'cancelled')
        ? 'overdue'
        : status;
    final (String label, Color bg, Color fg) = switch (effective) {
      'complete' => ('Complete', DesignTokens.successSoft, DesignTokens.success),
      'submitted' => ('Submitted', DesignTokens.softSurface, DesignTokens.primaryPressed),
      'awaiting_review' => ('Awaiting Review', DesignTokens.softSurface, DesignTokens.primaryPressed),
      'returned_for_correction' => ('Returned', DesignTokens.warningSoft, DesignTokens.warning),
      'overdue' => ('Overdue', DesignTokens.dangerSoft, DesignTokens.danger),
      'cancelled' => ('Cancelled', DesignTokens.surfaceAlt, DesignTokens.inkMuted),
      'not_held' => ('Not Held', DesignTokens.surfaceAlt, DesignTokens.inkMuted),
      'published' => ('Published', DesignTokens.successSoft, DesignTokens.success),
      'held' => ('Held', DesignTokens.successSoft, DesignTokens.success),
      'scheduled' => ('Scheduled', DesignTokens.softSurface, DesignTokens.primaryPressed),
      'present' => ('Present', DesignTokens.successSoft, DesignTokens.success),
      'absent' => ('Absent', DesignTokens.dangerSoft, DesignTokens.danger),
      'excused' => ('Excused', DesignTokens.warningSoft, DesignTokens.warning),
      'unknown' => ('Unknown', DesignTokens.surfaceAlt, DesignTokens.inkSecondary),
      'joined' => ('Joined Group', DesignTokens.softSurface, DesignTokens.primaryPressed),
      'left' => ('Left Group', DesignTokens.surfaceAlt, DesignTokens.inkSecondary),
      'approved' => ('Approved', DesignTokens.successSoft, DesignTokens.success),
      'rejected' => ('Rejected', DesignTokens.dangerSoft, DesignTokens.danger),
      'draft' => ('Draft', DesignTokens.surfaceAlt, DesignTokens.inkSecondary),
      _ => (
        effective
            .split('_')
            .where((s) => s.isNotEmpty)
            .map((s) => '${s[0].toUpperCase()}${s.substring(1)}')
            .join(' '),
        DesignTokens.surfaceAlt,
        DesignTokens.inkSecondary,
      ),
    };

    return Semantics(
      label: 'Status: $label',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(DesignTokens.radiusPill),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: fg,
          ),
        ),
      ),
    );
  }
}

class ScheduleReminderPreviewCard extends StatelessWidget {
  final ServiceSchedulePreview preview;
  final String heading;

  const ScheduleReminderPreviewCard({
    super.key,
    required this.preview,
    this.heading = 'Local Reminder Schedule Preview',
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(DesignTokens.space12),
      decoration: BoxDecoration(
        color: preview.valid ? DesignTokens.surfaceAlt : DesignTokens.dangerSoft,
        borderRadius: BorderRadius.circular(DesignTokens.radiusCard),
        border: Border.all(
          color: preview.valid
              ? DesignTokens.border
              : DesignTokens.danger.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                preview.valid ? LucideIcons.clock : LucideIcons.alertTriangle,
                size: 16,
                color: preview.valid ? DesignTokens.primary : DesignTokens.danger,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  heading,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
              ),
              ReportStatusChip(status: preview.scheduleStatus),
            ],
          ),
          const SizedBox(height: 8),
          if (!preview.valid)
            Text(
              preview.validationError ?? 'Invalid service schedule configuration.',
              style: const TextStyle(color: DesignTokens.danger, fontSize: 13),
            )
          else ...[
            if (preview.startsAtLocal != null || preview.endsAtLocal != null)
              Text(
                'Service: ${preview.startsAtLocal ?? 'Not set'} – ${preview.endsAtLocal ?? 'Not set'} (${preview.timezone})',
                style: const TextStyle(fontSize: 12, color: DesignTokens.inkSecondary),
              ),
            const SizedBox(height: 4),
            if (preview.useActualClosingForReminders)
              const Padding(
                padding: EdgeInsets.only(bottom: 4),
                child: Text(
                  'Policy: Reminder delays anchor to recorded actual closing time when available.',
                  style: TextStyle(fontSize: 12, color: DesignTokens.primaryPressed),
                ),
              ),
            if (!preview.canGenerateReminders)
              Text(
                preview.remindersSuppressedReason ??
                    'No reminders scheduled until valid start and closing times are published.',
                style: const TextStyle(fontSize: 12, color: DesignTokens.inkSecondary),
              )
            else ...[
              ...preview.stages.map(
                (st) => Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    children: [
                      const Icon(LucideIcons.bell, size: 13, color: DesignTokens.primary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(st.label, style: const TextStyle(fontSize: 12)),
                      ),
                      Text(
                        st.triggerAtLocal,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: DesignTokens.inkPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (preview.deadlineAtLocal != null) ...[
                const Divider(height: 14),
                Row(
                  children: [
                    const Icon(LucideIcons.shieldAlert, size: 14, color: DesignTokens.warning),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Submission deadline (${preview.deadlineLabel})',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text(
                      preview.deadlineAtLocal!,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: DesignTokens.warning,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ],
        ],
      ),
    );
  }
}
