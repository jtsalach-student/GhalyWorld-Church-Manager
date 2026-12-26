import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/design_tokens.dart';
import '../../shared/widgets/common_widgets.dart';
import '../../shared/widgets/spatial_widgets.dart';

const Map<String, (String, String, String)> kP2ModulesCatalog = {
  'child_checkin': (
    'Child Check-In & Security Pick-Up',
    '/modules/child-checkin',
    'Unique daily guardian pickup codes and nursery roster.',
  ),
  'discipleship': (
    'Discipleship Milestones',
    '/modules/discipleship',
    'Membership class, baptism, and growth pathway tracking.',
  ),
  'welfare': (
    'Welfare & Benevolence',
    '/modules/welfare',
    'Benevolence case review linked to designated Finance vouchers.',
  ),
  'assets': (
    'Church Assets & Maintenance',
    '/modules/assets',
    'Sound, media, instruments, and preventive maintenance log.',
  ),
  'custom_forms': (
    'Custom Forms & Registrations',
    '/modules/custom-forms',
    'Event registration forms, retreats, and submissions.',
  ),
  'sermon_media': (
    'Sermon Media & Transcripts',
    '/modules/sermon-media',
    'Sermon audio/video catalog and structured notes.',
  ),
  'live_broadcast': (
    'Church-Wide Live Broadcasts',
    '/modules/live-broadcast',
    'Large-scale Sunday livestream coordination via LiveKit.',
  ),
};

/// Optional modules directory gated by tenantContext.enabledModules.
class OptionalModulesHubScreen extends ConsumerWidget {
  const OptionalModulesHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mods =
        ref.watch(authSessionProvider).tenantContext?.enabledModules ??
        const {};

    return SpatialSecondaryShell(
      title: 'More features',
      child: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: kP2ModulesCatalog.entries.map((entry) {
          final enabled = mods[entry.key] == true;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SpatialGlassPanel(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  enabled ? LucideIcons.checkCircle : LucideIcons.layoutGrid,
                  color: enabled ? DesignTokens.success : DesignTokens.inkMuted,
                ),
                title: Text(
                  entry.value.$1,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  enabled ? entry.value.$3 : 'Not enabled for this church.',
                ),
                trailing: const Icon(LucideIcons.chevronRight),
                onTap: () => context.push('/modules/${entry.key}'),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// Shows module availability without presenting unavailable actions as working.
class OptionalModuleWorkspaceScreen extends ConsumerWidget {
  final String moduleKey;
  const OptionalModuleWorkspaceScreen({super.key, required this.moduleKey});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled =
        ref
            .watch(authSessionProvider)
            .tenantContext
            ?.moduleEnabled(moduleKey) ??
        false;
    final info = kP2ModulesCatalog[moduleKey];

    return Scaffold(
      appBar: AppBar(title: Text(info?.$1 ?? moduleKey)),
      body: ListView(
        padding: const EdgeInsets.all(DesignTokens.space16),
        children: [
          if (!enabled)
            EmptyStateView(
              title: 'Module Not Enabled',
              subtitle:
                  'Enable "${info?.$1 ?? moduleKey}" in Branches & Module Governance to activate this feature.',
              actionLabel: 'Open Module Settings',
              onAction: () => context.push('/branches/settings'),
            )
          else
            EmptyStateView(
              title: 'Not available yet',
              subtitle: 'This feature is enabled, but it is not available in this release.',
            ),
        ],
      ),
    );
  }
}
