import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/service_stats_importer.dart';
import '../../core/theme/design_tokens.dart';

/// One-time onboarding dialog shown on the Senior Pastor's first login.
/// Lets them assign or create the Branch Pastor account (or mark themselves
/// as Branch Pastor for smaller congregations) and optionally upload initial
/// church service stats for the dashboard.
class FirstLoginSetupDialog extends ConsumerStatefulWidget {
  final VoidCallback onCompleted;

  const FirstLoginSetupDialog({super.key, required this.onCompleted});

  @override
  ConsumerState<FirstLoginSetupDialog> createState() =>
      _FirstLoginSetupDialogState();
}

class _FirstLoginSetupDialogState extends ConsumerState<FirstLoginSetupDialog> {
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  bool _sameAsSeniorPastor = false;
  bool _submitting = false;
  bool _obscurePassword = true;
  String? _error;
  String? _pickedFileName;
  List<ImportedServiceStatsRow> _parsedRows = const [];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickStatsFile() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['csv', 'xlsx', 'xls'],
      );
      if (files.isEmpty) return;
      final file = files.first;
      final bytes = await file.xFile.readAsBytes();
      if (bytes.isEmpty) {
        setState(() => _error = 'Selected file is empty or unreadable.');
        return;
      }
      final rows = ServiceStatsImporter.parseBytes(
        bytes: bytes,
        fileName: file.name,
      );
      setState(() {
        _pickedFileName = file.name;
        _parsedRows = rows;
        _error = rows.isEmpty
            ? 'No service stats rows detected in ${file.name}.'
            : null;
      });
    } catch (e) {
      setState(() => _error = 'Failed to parse spreadsheet: $e');
    }
  }

  Future<void> _submit() async {
    if (!_sameAsSeniorPastor) {
      final name = _nameCtrl.text.trim();
      final email = _emailCtrl.text.trim();
      final password = _passwordCtrl.text;
      if (name.isEmpty) {
        setState(() => _error = 'Enter the Branch Pastor full name.');
        return;
      }
      if (!email.contains('@')) {
        setState(() => _error = 'Enter a valid Branch Pastor email.');
        return;
      }
      if (password.length < 8) {
        setState(
          () => _error = 'Branch Pastor password must be at least 8 characters.',
        );
        return;
      }
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final ctx = ref.read(authSessionProvider).tenantContext;
      final primaryBranchId =
          (ctx != null && ctx.branches.isNotEmpty) ? ctx.branches.first.id : null;
      final todayIso = DateTime.now().toIso8601String().substring(0, 10);

      final statsRows = _parsedRows
          .map((row) {
            final above = row.attendeesAbove12 ?? 0;
            final below = row.attendeesBelow12 ?? 0;
            final total = row.totalAttendance ?? (above + below);
            return <String, dynamic>{
              'branchId': primaryBranchId,
              'serviceDateLocal': row.serviceDate ?? todayIso,
              'activityType': 'sunday_service',
              'attendeesAbove12': above,
              'attendeesBelow12': below,
              'totalAttendance': total,
              'newConvertsCount': row.newConverts ?? 0,
              'firstTimersCount': row.firstTimers ?? 0,
              'titheAmount': row.titheAmount ?? 0.0,
              'offeringAmount': row.offeringAmount ?? 0.0,
            };
          })
          .toList();

      await ref.read(apiClientProvider).postJson(
        '/tenant/first-login-setup',
        tenantId: ref.read(authSessionProvider).activeTenantId,
        body: {
          'sameAsSeniorPastor': _sameAsSeniorPastor,
          'branchId': primaryBranchId,
          if (!_sameAsSeniorPastor) ...{
            'branchPastorName': _nameCtrl.text.trim(),
            'branchPastorEmail': _emailCtrl.text.trim(),
            'branchPastorPassword': _passwordCtrl.text,
          },
          'statsRows': statsRows,
        },
      );

      await ref.read(authSessionProvider.notifier).reloadTenantContext();
      if (!mounted) return;
      Navigator.of(context).pop(true);
      widget.onCompleted();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authSessionProvider);
    final churchName = session.tenantContext?.name ?? 'Your Church';
    final branchName = (session.tenantContext?.branches.isNotEmpty ?? false)
        ? session.tenantContext!.branches.first.name
        : 'Main Campus';

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: DesignTokens.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      LucideIcons.church,
                      color: DesignTokens.primary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Complete First-Time Setup',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '$churchName · $branchName',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'This one-time setup configures your Branch Pastor and loads any initial service stats so your Senior Pastor dashboard charts populate right away. Other details can be added anytime as you use the app.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: DesignTokens.inkMuted,
                    ),
              ),
              const SizedBox(height: 18),
              Text(
                '1. Branch Pastor Account',
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: _sameAsSeniorPastor,
                onChanged: _submitting
                    ? null
                    : (v) => setState(() {
                          _sameAsSeniorPastor = v;
                          _error = null;
                        }),
                title: const Text(
                  'I am also the Branch Pastor (same as Senior Pastor)',
                ),
                subtitle: const Text(
                  'Recommended for smaller or single-campus congregations.',
                ),
              ),
              if (!_sameAsSeniorPastor) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _nameCtrl,
                  enabled: !_submitting,
                  decoration: const InputDecoration(
                    labelText: 'Branch Pastor Full Name',
                    prefixIcon: Icon(LucideIcons.user),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _emailCtrl,
                  enabled: !_submitting,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Branch Pastor Email',
                    prefixIcon: Icon(LucideIcons.mail),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _passwordCtrl,
                  enabled: !_submitting,
                  obscureText: _obscurePassword,
                  decoration: InputDecoration(
                    labelText: 'Branch Pastor Password (min 6 chars)',
                    prefixIcon: const Icon(LucideIcons.lock),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? LucideIcons.eye
                            : LucideIcons.eyeOff,
                      ),
                      onPressed: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              Text(
                '2. Initial Dashboard Data (Optional)',
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'Upload your existing Excel (.xlsx) or CSV service stats to populate attendance & offering charts immediately.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: DesignTokens.inkMuted,
                    ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _submitting ? null : _pickStatsFile,
                icon: const Icon(LucideIcons.fileSpreadsheet, size: 18),
                label: Text(
                  _pickedFileName == null
                      ? 'Upload Service Stats (.xlsx / .csv)'
                      : '$_pickedFileName (${_parsedRows.length} rows ready)',
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: DesignTokens.danger.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      color: DesignTokens.danger,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _submitting ? null : _submit,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: _submitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Save & Open Dashboard'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
