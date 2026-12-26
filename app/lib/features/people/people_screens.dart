import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/models/app_models.dart';
import '../../core/models/oversight_models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/api_client.dart';
import '../../core/theme/design_tokens.dart';
import '../../shared/widgets/common_widgets.dart';
import '../../shared/widgets/skeletons.dart';
import '../../shared/widgets/spatial_widgets.dart';

/// P01: Church Directory & People Search
class PeopleListScreen extends ConsumerStatefulWidget {
  const PeopleListScreen({super.key});

  @override
  ConsumerState<PeopleListScreen> createState() => _PeopleListScreenState();
}

class _PeopleListScreenState extends ConsumerState<PeopleListScreen> {
  final _searchCtrl = TextEditingController();
  String _stage = 'all';
  String _sortBy = 'name'; // name | branch | stage
  bool _sortAsc = true;
  bool _loading = true;
  String? _error;
  List<PersonItem> _people = const [];

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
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
      if (mounted) setState(() { _loading = false; _error = 'No workspace active.'; });
      return;
    }

    final cacheKey = 'people:$tenantId:${session.selectedBranchId ?? "all"}';
    try {
      final res = await ref.read(apiClientProvider).getJson(
        '/people',
        tenantId: tenantId,
        query: {
          if (session.selectedBranchId != null) 'branchId': session.selectedBranchId!,
          if (_stage != 'all') 'stage': _stage,
          if (_searchCtrl.text.trim().isNotEmpty) 'search': _searchCtrl.text.trim(),
        },
      );
      await ref.read(localDatabaseProvider).putSnapshot(cacheKey: cacheKey, tenantId: tenantId, userUid: uid, payload: res);
      final raw = res['people'] as List<dynamic>? ?? const [];
      if (mounted) {
        setState(() {
          _people = raw.map((e) => PersonItem.fromJson(e as Map<String, dynamic>)).toList();
          _loading = false;
        });
      }
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        final cached = await ref.read(localDatabaseProvider).getSnapshot(cacheKey: cacheKey, tenantId: tenantId, userUid: uid);
        if (cached != null && mounted) {
          final raw = cached['people'] as List<dynamic>? ?? const [];
          setState(() {
            _people = raw.map((e) => PersonItem.fromJson(e as Map<String, dynamic>)).toList();
            _loading = false;
          });
          return;
        }
      }
      if (mounted) setState(() { _error = e.message; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  String _branchName(TenantContextModel? ctx, String branchId) {
    if (ctx == null) return 'Main Branch';
    return ctx.branches
            .where((b) => b.id == branchId)
            .map((b) => b.name)
            .firstOrNull ??
        'Main Branch';
  }

  String _shepherdName(PersonItem person) {
    if (person.currentShepherdPersonId != null && person.currentShepherdPersonId!.isNotEmpty) {
      final match = _people.where((x) => x.id == person.currentShepherdPersonId).firstOrNull;
      if (match != null) return match.fullName;
    }
    final session = ref.read(authSessionProvider);
    final staff = session.tenantContext?.staffDirectory ?? const [];
    if (staff.isNotEmpty) return staff.first.displayName;
    return session.displayName ?? 'Unassigned';
  }

  List<PersonItem> _sortedPeople(TenantContextModel? ctx) {
    final list = List<PersonItem>.from(_people);
    list.sort((a, b) {
      final cmp = switch (_sortBy) {
        'branch' => _branchName(ctx, a.primaryBranchId).compareTo(_branchName(ctx, b.primaryBranchId)),
        'stage' => a.membershipStage.compareTo(b.membershipStage),
        _ => a.fullName.compareTo(b.fullName),
      };
      return _sortAsc ? cmp : -cmp;
    });
    return list;
  }

  void _toggleSort(String column) {
    setState(() {
      if (_sortBy == column) {
        _sortAsc = !_sortAsc;
      } else {
        _sortBy = column;
        _sortAsc = true;
      }
    });
  }

  void _openPersonQuickCard(BuildContext context, PersonItem person, TenantContextModel? ctx) {
    final branch = _branchName(ctx, person.primaryBranchId);
    final shepherd = _shepherdName(person);
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (dlgCtx) => _PersonDetailPopupDialog(
        person: person,
        branchName: branch,
        shepherdName: shepherd,
        tenantContext: ctx,
        onRefreshParent: _load,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AuthSessionState>(authSessionProvider, (prev, next) {
      if (prev?.activeTenantId != next.activeTenantId ||
          prev?.selectedBranchId != next.selectedBranchId) {
        Future.microtask(_load);
      }
    });
    final ctx = ref.watch(authSessionProvider).tenantContext;
    final canViewDirectory = ctx?.can('canViewPeopleDirectory') ?? false;
    final width = MediaQuery.sizeOf(context).width;
    final hideTopBar = width >= 840;
    final isDesktop = width >= 960;
    final sorted = _sortedPeople(ctx);

    final bodyContent = !canViewDirectory
        ? SpatialGlassPanel(
            title: 'My Profile & Personal Access',
            icon: LucideIcons.userCheck,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Church directory browsing is restricted to authorised leaders and administrators. You can review your own profile, joined groups, and personal support requests.',
                  style: TextStyle(color: DesignTokens.inkSecondary),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    FilledButton.icon(
                      onPressed: () => context.push('/groups'),
                      icon: const Icon(LucideIcons.users, size: 16),
                      label: const Text('My Groups'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => context.push('/support'),
                      icon: const Icon(LucideIcons.lifeBuoy, size: 16),
                      label: const Text('Support Requests'),
                    ),
                  ],
                ),
              ],
            ),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 8),
              // Top Toolbar matching uploaded reference image (Title left + Search & Actions right)
              Wrap(
                spacing: 12,
                runSpacing: 10,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'People',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: DesignTokens.ink(context),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: DesignTokens.glassOverlay(context),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: DesignTokens.glassOverlay(context, 0.14)),
                        ),
                        child: Text(
                          '${sorted.length}',
                          style: DesignTokens.tabularStyle.copyWith(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: DesignTokens.inkMutedFor(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: isDesktop ? 240 : 210,
                        height: 38,
                        child: TextField(
                          controller: _searchCtrl,
                          onSubmitted: (_) => _load(),
                          onChanged: (_) => setState(() {}),
                          style: TextStyle(fontSize: 12.5, color: DesignTokens.ink(context)),
                          decoration: InputDecoration(
                            hintText: 'Find People...',
                            hintStyle: const TextStyle(fontSize: 12.5, color: DesignTokens.inkMuted),
                            prefixIcon: const Icon(LucideIcons.search, size: 15),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                            isDense: true,
                            filled: true,
                            fillColor: DesignTokens.glassOverlay(context, 0.05),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(color: DesignTokens.borderFor(context)),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(color: DesignTokens.borderFor(context)),
                            ),
                          ),
                        ),
                      ),
                      if (ctx?.can('canRegisterFirstTimer') ?? false)
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: DesignTokens.accentGreen,
                            foregroundColor: DesignTokens.accentGreenInk,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          ),
                          onPressed: () => context.push('/people/add-first-timer').then((_) => _load()),
                          icon: const Icon(LucideIcons.plus, size: 15),
                          label: const Text('New Person'),
                        ),
                      if (ctx?.can('canViewCareQueue') ?? false)
                        OutlinedButton.icon(
                          onPressed: () => context.push('/care'),
                          icon: const Icon(LucideIcons.heartHandshake, size: 15),
                          label: const Text('Care Queue'),
                        ),
                      if (ctx?.can('canImportDuplicates') ?? false)
                        OutlinedButton.icon(
                          onPressed: () => context.push('/people/duplicates'),
                          icon: const Icon(LucideIcons.upload, size: 15),
                          label: const Text('Import'),
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Stage & Scope filter strip
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ScopeSelector(onChanged: _load),
                  for (final s in const ['all', 'first_timer', 'returning_visitor', 'member', 'inactive'])
                    ChoiceChip(
                      label: Text(s == 'all' ? 'All Stages' : humanizeLabel(s)),
                      selected: _stage == s,
                      onSelected: (_) {
                        setState(() => _stage = s);
                        _load();
                      },
                    ),
                ],
              ),
              const SizedBox(height: 14),
              DelayedSkeletonWrapper(
                isLoading: _loading,
                skeleton: const SkeletonCardList(),
                onRetry: _load,
                child: _error != null
                    ? ErrorRetryView(message: _error!, onRetry: _load)
                    : sorted.isEmpty
                        ? const EmptyStateView(
                            title: 'No matching people',
                            subtitle: 'Try clearing search filters or register a new visitor/member.',
                            icon: LucideIcons.users,
                          )
                        : SpatialGlassPanel(
                            padding: EdgeInsets.zero,
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                final wideTable = constraints.maxWidth >= 720;
                                if (!wideTable) {
                                  return Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        _MobileStageProportionStrip(
                                          people: sorted,
                                          selectedStage: _stage,
                                          onSelectStage: (st) {
                                            setState(() => _stage = _stage == st ? 'all' : st);
                                            _load();
                                          },
                                        ),
                                        const SizedBox(height: 12),
                                        for (var i = 0; i < sorted.length; i++) ...[
                                          if (i > 0) const SizedBox(height: 10),
                                          _MobilePersonTableRow(
                                            index: i + 1,
                                            person: sorted[i],
                                            branchName: _branchName(ctx, sorted[i].primaryBranchId),
                                            shepherdName: _shepherdName(sorted[i]),
                                            onTap: () => _openPersonQuickCard(context, sorted[i], ctx),
                                            onMoreTap: () => _openPersonQuickCard(context, sorted[i], ctx),
                                          ),
                                        ],
                                      ],
                                    ),
                                  );
                                }

                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    // Table Header Row matching reference image
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                      decoration: BoxDecoration(
                                        color: DesignTokens.glassOverlay(context, 0.03),
                                        border: Border(
                                          bottom: BorderSide(color: DesignTokens.glassOverlay(context, 0.10)),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          const SizedBox(
                                            width: 34,
                                            child: Text(
                                              '#',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                letterSpacing: 0.6,
                                                color: DesignTokens.inkMuted,
                                              ),
                                            ),
                                          ),
                                          Expanded(
                                            flex: 2,
                                            child: InkWell(
                                              onTap: () => _toggleSort('stage'),
                                              child: const Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Flexible(
                                                    child: Text(
                                                      'STAGE',
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 11,
                                                        fontWeight: FontWeight.w700,
                                                        letterSpacing: 0.6,
                                                        color: DesignTokens.inkMuted,
                                                      ),
                                                    ),
                                                  ),
                                                  SizedBox(width: 4),
                                                  Icon(LucideIcons.arrowUpDown, size: 11, color: DesignTokens.inkMuted),
                                                ],
                                              ),
                                            ),
                                          ),
                                          Expanded(
                                            flex: 3,
                                            child: InkWell(
                                              onTap: () => _toggleSort('name'),
                                              child: const Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Flexible(
                                                    child: Text(
                                                      'MEMBER NAME',
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 11,
                                                        fontWeight: FontWeight.w700,
                                                        letterSpacing: 0.6,
                                                        color: DesignTokens.inkMuted,
                                                      ),
                                                    ),
                                                  ),
                                                  SizedBox(width: 4),
                                                  Icon(LucideIcons.arrowUpDown, size: 11, color: DesignTokens.inkMuted),
                                                ],
                                              ),
                                            ),
                                          ),
                                          const Expanded(
                                            flex: 2,
                                            child: Text(
                                              'STATUS',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                letterSpacing: 0.6,
                                                color: DesignTokens.inkMuted,
                                              ),
                                            ),
                                          ),
                                          Expanded(
                                            flex: 3,
                                            child: InkWell(
                                              onTap: () => _toggleSort('branch'),
                                              child: const Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Flexible(
                                                    child: Text(
                                                      'SHEPHERD / BRANCH',
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 11,
                                                        fontWeight: FontWeight.w700,
                                                        letterSpacing: 0.6,
                                                        color: DesignTokens.inkMuted,
                                                      ),
                                                    ),
                                                  ),
                                                  SizedBox(width: 4),
                                                  Icon(LucideIcons.arrowUpDown, size: 11, color: DesignTokens.inkMuted),
                                                ],
                                              ),
                                            ),
                                          ),
                                          const Expanded(
                                            flex: 2,
                                            child: Text(
                                              'CONTACT',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                letterSpacing: 0.6,
                                                color: DesignTokens.inkMuted,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(
                                            width: 48,
                                            child: Text(
                                              'ACTION',
                                              textAlign: TextAlign.right,
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                letterSpacing: 0.6,
                                                color: DesignTokens.inkMuted,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    for (var i = 0; i < sorted.length; i++) ...[
                                      if (i > 0)
                                        Divider(height: 1, color: DesignTokens.glassOverlay(context, 0.08)),
                                      _DesktopPersonTableRow(
                                        index: i + 1,
                                        person: sorted[i],
                                        branchName: _branchName(ctx, sorted[i].primaryBranchId),
                                        shepherdName: _shepherdName(sorted[i]),
                                        onRowTap: () => _openPersonQuickCard(context, sorted[i], ctx),
                                        onPopoverTap: () => _openPersonQuickCard(context, sorted[i], ctx),
                                      ),
                                    ],
                                  ],
                                );
                              },
                            ),
                          ),
              ),
            ],
          );

    return Scaffold(
      appBar: hideTopBar
          ? null
          : AppBar(
              title: Text(canViewDirectory ? 'People' : 'My Profile'),
              actions: [
                if (ctx?.can('canViewCareQueue') ?? false)
                  IconButton(
                    tooltip: '48h Care Queue',
                    onPressed: () => context.push('/care'),
                    icon: const Icon(LucideIcons.heartHandshake),
                  ),
                if (ctx?.can('canImportDuplicates') ?? false)
                  IconButton(
                    tooltip: 'Duplicates & CSV Import',
                    onPressed: () => context.push('/people/duplicates'),
                    icon: const Icon(LucideIcons.users),
                  ),
              ],
            ),
      body: SpatialBackdropShell(
        child: isDesktop
            ? SpatialDesktopPageFrame(
                onRefresh: _load,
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

class _DesktopPersonTableRow extends StatelessWidget {
  final int index;
  final PersonItem person;
  final String branchName;
  final String shepherdName;
  final VoidCallback onRowTap;
  final VoidCallback onPopoverTap;

  const _DesktopPersonTableRow({
    required this.index,
    required this.person,
    required this.branchName,
    required this.shepherdName,
    required this.onRowTap,
    required this.onPopoverTap,
  });

  @override
  Widget build(BuildContext context) {
    final isInactive = person.participationStatus == 'inactive';
    final isFirstTimer = person.membershipStage == 'first_timer';
    final statusColor = isInactive
        ? DesignTokens.inkMuted
        : isFirstTimer
            ? DesignTokens.warning
            : DesignTokens.success;
    final statusText = isInactive
        ? 'Inactive'
        : isFirstTimer
            ? '48h Follow-Up'
            : 'Active';
    final initials = shepherdName
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();

    return InkWell(
      onTap: onRowTap,
      hoverColor: Colors.white.withValues(alpha: 0.04),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        child: Row(
          children: [
            SizedBox(
              width: 34,
              child: Text(
                '$index',
                style: DesignTokens.tabularStyle.copyWith(
                  fontSize: 12.5,
                  color: DesignTokens.inkSecondary,
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: DesignTokens.glassOverlay(context, 0.06),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: DesignTokens.glassOverlay(context, 0.14)),
                  ),
                  child: Text(
                    humanizeLabel(person.membershipStage),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: DesignTokens.ink(context),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 3,
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(
                  person.fullName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: DesignTokens.ink(context),
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: statusColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      statusText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, color: DesignTokens.ink(context)),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 3,
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: onPopoverTap,
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 13,
                      backgroundColor: DesignTokens.accentGreen,
                      child: Text(
                        initials.isEmpty ? 'P' : initials,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: DesignTokens.accentGreenInk,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            shepherdName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: DesignTokens.ink(context),
                            ),
                          ),
                          Text(
                            branchName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 10.5, color: DesignTokens.inkMuted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: Text(
                person.phoneE164 ?? person.email ?? 'Info needed',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DesignTokens.tabularStyle.copyWith(
                  fontSize: 12,
                  color: DesignTokens.inkSecondary,
                ),
              ),
            ),
            SizedBox(
              width: 48,
              child: Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  key: Key('person-more-${person.id}'),
                  tooltip: 'Member Quick View',
                  visualDensity: VisualDensity.compact,
                  onPressed: onPopoverTap,
                  icon: const Icon(LucideIcons.ellipsis, size: 16, color: DesignTokens.inkSecondary),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 4-segment proportional stage pill strip matching the mobile People screen
/// in `media_1794923992467_d8a5315b.jpg` (dark filled, bright yellow accent, hatched, outlined).
class _MobileStageProportionStrip extends StatelessWidget {
  final List<PersonItem> people;
  final String selectedStage;
  final ValueChanged<String> onSelectStage;

  const _MobileStageProportionStrip({
    required this.people,
    required this.selectedStage,
    required this.onSelectStage,
  });

  @override
  Widget build(BuildContext context) {
    final total = people.isEmpty ? 1 : people.length;
    final members = people.where((p) => p.membershipStage == 'member').length;
    final regular = people.where((p) => p.membershipStage == 'regular_attendee').length;
    final firstTimers = people.where((p) => p.membershipStage == 'first_timer').length;
    final visitors = (total - members - regular - firstTimers).clamp(0, total);

    final segments = [
      ('member', 'Members', ((members * 100) / total).round(), const Color(0xFF1E293B), Colors.white),
      ('regular_attendee', 'Regular', ((regular * 100) / total).round(), const Color(0xFFFACC15), const Color(0xFF111827)),
      ('first_timer', 'First-Timers', ((firstTimers * 100) / total).round(), DesignTokens.glassOverlay(context, 0.14), DesignTokens.ink(context)),
      ('returning_visitor', 'Visitors', ((visitors * 100) / total).round(), Colors.transparent, DesignTokens.inkMutedFor(context)),
    ];

    return Row(
      children: [
        for (var i = 0; i < segments.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            flex: segments[i].$3.clamp(16, 60),
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => onSelectStage(segments[i].$1),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    segments[i].$2,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10, color: DesignTokens.inkSecondary),
                  ),
                  const SizedBox(height: 3),
                  Container(
                    height: 30,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    alignment: Alignment.centerLeft,
                    decoration: BoxDecoration(
                      color: segments[i].$4,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: selectedStage == segments[i].$1
                            ? DesignTokens.accentGreenStrong
                            : DesignTokens.glassOverlay(context, 0.22),
                        width: selectedStage == segments[i].$1 ? 1.6 : 1.0,
                      ),
                    ),
                    child: Text(
                      '${segments[i].$3}%',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DesignTokens.tabularStyle.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: segments[i].$5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _MobilePersonTableRow extends StatelessWidget {
  final int index;
  final PersonItem person;
  final String branchName;
  final String shepherdName;
  final VoidCallback onTap;
  final VoidCallback onMoreTap;

  const _MobilePersonTableRow({
    required this.index,
    required this.person,
    required this.branchName,
    required this.shepherdName,
    required this.onTap,
    required this.onMoreTap,
  });

  @override
  Widget build(BuildContext context) {
    final isInactive = person.participationStatus == 'inactive';
    final isFirstTimer = person.membershipStage == 'first_timer';
    final statusDotColor = isInactive
        ? DesignTokens.inkMuted
        : isFirstTimer
            ? DesignTokens.warning
            : DesignTokens.success;
    final statusLabel = isInactive
        ? 'Inactive'
        : isFirstTimer
            ? '48h Follow-Up'
            : 'Active';
    final initials = person.fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();

    return Material(
      color: DesignTokens.glassOverlay(context, 0.04),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: DesignTokens.borderFor(context)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 19,
                    backgroundColor: DesignTokens.accentGreen,
                    child: Text(
                      initials.isEmpty ? '?' : initials,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: DesignTokens.accentGreenInk,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          person.fullName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: DesignTokens.ink(context),
                          ),
                        ),
                        Text(
                          humanizeLabel(person.membershipStage),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: DesignTokens.inkMutedFor(context)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusDotColor.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: statusDotColor.withValues(alpha: 0.4)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(color: statusDotColor, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          statusLabel,
                          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: statusDotColor),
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
                    child: _MobileMetaCell(label: 'Branch', value: branchName),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _MobileMetaCell(label: 'Leader', value: shepherdName),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _MobileMetaCell(
                      label: 'Contact',
                      value: person.phoneE164 ?? person.email ?? 'Info needed',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      'Member #$index · ${humanizeLabel(person.contactPreference)} preferred',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, color: DesignTokens.inkMuted),
                    ),
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: onMoreTap,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: DesignTokens.glassOverlay(context, 0.06),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: DesignTokens.borderFor(context)),
                      ),
                      child: Icon(LucideIcons.ellipsis, size: 14, color: DesignTokens.inkMutedFor(context)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MobileMetaCell extends StatelessWidget {
  final String label;
  final String value;

  const _MobileMetaCell({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 10, color: DesignTokens.inkMuted),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: DesignTokens.ink(context)),
        ),
      ],
    );
  }
}

class _PopoverDetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _PopoverDetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: DesignTokens.inkMuted),
        ),
        const SizedBox(height: 3),
        Row(
          children: [
            Icon(icon, size: 14, color: DesignTokens.inkSecondary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Colors.white),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// P02: Person Profile & Membership Movements
class PersonDetailScreen extends ConsumerStatefulWidget {
  final String personId;
  const PersonDetailScreen({super.key, required this.personId});

  @override
  ConsumerState<PersonDetailScreen> createState() => _PersonDetailScreenState();
}

class _PersonDetailScreenState extends ConsumerState<PersonDetailScreen> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _detail;
  Map<String, dynamic>? _timelineData;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final tid = ref.read(authSessionProvider).activeTenantId;
      final res = await ref.read(apiClientProvider).getJson(
        '/people/${widget.personId}',
        tenantId: tid,
      );
      Map<String, dynamic>? tlRes;
      try {
        tlRes = await ref.read(apiClientProvider).getJson(
          '/people/${widget.personId}/timeline',
          tenantId: tid,
        );
      } catch (_) {
        // Keep base profile usable if timeline fetch is unavailable offline
      }
      if (mounted) {
        setState(() {
          _detail = res;
          _timelineData = tlRes;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<void> _recordMovement() async {
    final ctx = ref.read(authSessionProvider).tenantContext;
    if (ctx == null) return;
    await ref.read(apiClientProvider).postJson(
      '/people/movements',
      tenantId: ctx.tenantId,
      body: {
        'personId': widget.personId,
        'movementType': 'stage_promoted_member',
        'effectiveDate': DateTime.now().toIso8601String().split('T').first,
        'notes': 'Promoted via profile review',
      },
    );
    await _load();
  }

  Color _timelineBadgeColor(String badge) {
    switch (badge) {
      case 'present':
      case 'joined':
        return DesignTokens.success;
      case 'absent':
      case 'left':
        return DesignTokens.danger;
      case 'excused':
      case 'not_held':
      case 'cancelled':
        return DesignTokens.warning;
      default:
        return DesignTokens.inkSecondary;
    }
  }

  IconData _timelineBadgeIcon(String kind, String badge) {
    if (kind == 'group_join' || badge == 'joined') return LucideIcons.userPlus;
    if (kind == 'group_leave' || badge == 'left') return LucideIcons.userMinus;
    if (badge == 'present') return LucideIcons.checkCircle;
    if (badge == 'absent') return LucideIcons.xCircle;
    if (badge == 'excused') return LucideIcons.clock;
    return LucideIcons.circle;
  }

  @override
  Widget build(BuildContext context) {
    final person = _detail?['person'] as Map<String, dynamic>?;
    final movements = _detail?['movements'] as List<dynamic>? ?? const [];
    final cases = _detail?['careCases'] as List<dynamic>? ?? const [];
    final ctx = ref.watch(authSessionProvider).tenantContext;
    final canNotes = (ctx?.can('canViewConfidentialCareNotes') ?? false) ||
        (ctx?.can('canAccessRestrictedCareNotes') ?? false);
    final tlSummary = _timelineData?['summary'] as Map<String, dynamic>?;
    final groupHistory =
        (_timelineData?['groupHistory'] as List<dynamic>? ?? const []).whereType<Map<String, dynamic>>().toList();
    final invitedPeople =
        (_timelineData?['invitedPeople'] as List<dynamic>? ?? const []).whereType<Map<String, dynamic>>().toList();
    final timelineEvents = (_timelineData?['timeline'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(PersonTimelineEvent.fromJson)
        .toList();

    return Scaffold(
      appBar: AppBar(title: Text(person?['fullName']?.toString() ?? 'Person Profile')),
      body: _loading
          ? const SpatialListSkeleton()
          : _error != null
              ? Padding(padding: const EdgeInsets.all(16), child: ErrorRetryView(message: _error!, onRetry: _load))
              : ListView(
                  padding: const EdgeInsets.all(DesignTokens.space16),
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(DesignTokens.space16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(person?['fullName']?.toString() ?? '', style: Theme.of(context).textTheme.headlineSmall),
                            const SizedBox(height: 6),
                            Text('Stage: ${person?['membershipStage']} · Phone: ${person?['phoneE164'] ?? 'None'}'),
                            const SizedBox(height: DesignTokens.space12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                ElevatedButton(
                                  onPressed: _recordMovement,
                                  child: const Text('Promote Stage / Log Movement'),
                                ),
                                if (canNotes)
                                  OutlinedButton.icon(
                                    onPressed: () => context.push('/care/notes/${widget.personId}'),
                                    icon: const Icon(LucideIcons.shield, size: 16),
                                    label: const Text('Restricted Pastoral Notes'),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (tlSummary != null) ...[
                      const SizedBox(height: DesignTokens.space12),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(DesignTokens.space16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Participation & Attendance Summary', style: Theme.of(context).textTheme.titleMedium),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  Chip(
                                    label: Text(
                                      'Rate: ${tlSummary['attendanceRatePercent'] != null ? '${tlSummary['attendanceRatePercent']}%' : 'N/A'}',
                                    ),
                                  ),
                                  Chip(label: Text('Present: ${tlSummary['presentCount'] ?? 0}')),
                                  Chip(label: Text('Absent: ${tlSummary['absentCount'] ?? 0}')),
                                  Chip(label: Text('Excused: ${tlSummary['excusedCount'] ?? 0}')),
                                  Chip(label: Text('Unknown: ${tlSummary['unknownCount'] ?? 0}')),
                                  Chip(label: Text('Invited Attended: ${tlSummary['peopleInvitedCount'] ?? 0}')),
                                ],
                              ),
                              if (((tlSummary['excludedCancelledOrNotHeld'] as num?)?.toInt() ?? 0) > 0) ...[
                                const SizedBox(height: 6),
                                Text(
                                  '${tlSummary['excludedCancelledOrNotHeld']} cancelled / not-held activity occurrences excluded from rate denominator.',
                                  style: const TextStyle(fontSize: 12, color: DesignTokens.inkSecondary),
                                ),
                              ],
                              if (invitedPeople.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  'Brought / Invited Attendees: ${invitedPeople.map((ip) => ip['fullName']).join(', ')}',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                    if (groupHistory.isNotEmpty) ...[
                      const SizedBox(height: DesignTokens.space12),
                      Text('Group Membership History (${groupHistory.length})', style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 6),
                      ...groupHistory.map((gh) {
                        final isActive = gh['isActive'] == true || gh['leftAt'] == null;
                        final joinedDate = gh['joinedAt']?.toString().split('T').first ?? '';
                        final leftDate = gh['leftAt']?.toString().split('T').first;
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: Icon(
                              isActive ? LucideIcons.users : LucideIcons.history,
                              color: isActive ? DesignTokens.primary : DesignTokens.inkSecondary,
                            ),
                            title: Text('${gh['groupName'] ?? 'Group'} (${gh['role'] ?? 'member'})',
                                style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: Text(
                              'Joined: $joinedDate${leftDate != null ? ' · Left: $leftDate' : ' · Active'}',
                            ),
                            trailing: const Icon(LucideIcons.chevronRight, size: 16),
                            onTap: gh['groupId'] != null ? () => context.push('/groups/${gh['groupId']}') : null,
                          ),
                        );
                      }),
                    ],
                    if (timelineEvents.isNotEmpty) ...[
                      const SizedBox(height: DesignTokens.space12),
                      Text('Mobile Participation Timeline (${timelineEvents.length})',
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 6),
                      ...timelineEvents.map((ev) {
                        final col = _timelineBadgeColor(ev.badge);
                        final dateStr = ev.timestamp.split('T').first;
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: Icon(_timelineBadgeIcon(ev.kind, ev.badge), color: col),
                            title: Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(ev.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                                ReportStatusChip(status: ev.badge),
                              ],
                            ),
                            subtitle: Text('$dateStr · ${ev.subtitle}'),
                          ),
                        );
                      }),
                    ],
                    const SizedBox(height: DesignTokens.space12),
                    Text('Care Cases (${cases.length})', style: Theme.of(context).textTheme.titleMedium),
                    ...cases.map((c) {
                      final m = c as Map<String, dynamic>;
                      return Card(
                        child: ListTile(
                          title: Text('${m['caseType']} · ${m['status']}'),
                          subtitle: Text('Visit: ${m['visitStatus']}'),
                          onTap: () => context.push('/care/${m['id']}'),
                        ),
                      );
                    }),
                    const SizedBox(height: DesignTokens.space12),
                    Text('Membership Movements (${movements.length})', style: Theme.of(context).textTheme.titleMedium),
                    ...movements.map((mv) {
                      final m = mv as Map<String, dynamic>;
                      return Card(
                        child: ListTile(
                          title: Text(m['movementType']?.toString() ?? ''),
                          subtitle: Text('${m['effectiveDate']} · ${m['notes'] ?? ''}'),
                        ),
                      );
                    }),
                    const SizedBox(height: 24),
                  ],
                ),
    );
  }
}

/// P03: Register First-Timer / Add Person with Live Duplicate Detection & Offline Queue
class AddFirstTimerScreen extends ConsumerStatefulWidget {
  const AddFirstTimerScreen({super.key});

  @override
  ConsumerState<AddFirstTimerScreen> createState() => _AddFirstTimerScreenState();
}

class _AddFirstTimerScreenState extends ConsumerState<AddFirstTimerScreen> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  String _contactPref = 'call';
  String _decisionType = 'first_visit';
  List<dynamic> _duplicates = const [];
  bool _saving = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _restoreDraft();
  }

  Future<void> _restoreDraft() async {
    final session = ref.read(authSessionProvider);
    if (session.activeTenantId == null || session.uid == null) return;
    final draft = await ref.read(localDatabaseProvider).getDraft(
          draftKey: 'first_timer:${session.activeTenantId}:${session.uid}',
          tenantId: session.activeTenantId!,
          userUid: session.uid!,
        );
    if (draft != null && mounted) {
      setState(() {
        _nameCtrl.text = (draft['fullName'] ?? '') as String;
        _phoneCtrl.text = (draft['phone'] ?? '') as String;
        _emailCtrl.text = (draft['email'] ?? '') as String;
      });
    }
  }

  Future<void> _saveDraft() async {
    final session = ref.read(authSessionProvider);
    if (session.activeTenantId == null || session.uid == null) return;
    await ref.read(localDatabaseProvider).saveDraft(
      draftKey: 'first_timer:${session.activeTenantId}:${session.uid}',
      tenantId: session.activeTenantId!,
      userUid: session.uid!,
      payload: {'fullName': _nameCtrl.text, 'phone': _phoneCtrl.text, 'email': _emailCtrl.text},
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _checkDuplicates() async {
    final tid = ref.read(authSessionProvider).activeTenantId;
    if (tid == null || _nameCtrl.text.trim().isEmpty) return;
    try {
      final res = await ref.read(apiClientProvider).postJson(
        '/people/duplicates/check',
        tenantId: tid,
        body: {
          'fullName': _nameCtrl.text.trim(),
          'phone': _phoneCtrl.text.trim().isEmpty ? null : _phoneCtrl.text.trim(),
          'email': _emailCtrl.text.trim().isEmpty ? null : _emailCtrl.text.trim(),
        },
      );
      if (mounted) {
        setState(() => _duplicates = res['candidates'] as List<dynamic>? ?? const []);
      }
    } catch (_) {
      // Offline during duplicate lookup is non-blocking; server validates again on submit.
    }
  }

  Future<void> _submit({bool confirmNotDup = false}) async {
    final session = ref.read(authSessionProvider);
    final branches = session.tenantContext?.branches ?? const [];
    final branchId = session.selectedBranchId ?? (branches.isNotEmpty ? branches.first.id : null);
    if (branchId == null) {
      setState(() => _message = 'Select or create a branch first.');
      return;
    }
    setState(() { _saving = true; _message = null; });
    try {
      final res = await ref.read(syncOutboxProvider.notifier).submitOrQueue(
        actionType: 'register_first_timer',
        endpointPath: '/people/first-timers',
        payload: {
          'branchId': branchId,
          'fullName': _nameCtrl.text.trim(),
          if (_phoneCtrl.text.trim().isNotEmpty) 'phone': _phoneCtrl.text.trim(),
          if (_emailCtrl.text.trim().isNotEmpty) 'email': _emailCtrl.text.trim(),
          'contactPreference': _contactPref,
          'decisionType': _decisionType,
          'firstAttendedAtIso': DateTime.now().toUtc().toIso8601String(),
          if (confirmNotDup && _duplicates.isNotEmpty)
            'confirmNotDuplicateOfPersonId': (_duplicates.first as Map<String, dynamic>)['personId'],
        },
      );
      if (!mounted) return;
      if (res?['status'] == 'duplicate_review_required') {
        setState(() {
          _duplicates = res?['candidates'] as List<dynamic>? ?? const [];
          _message = 'Matching phone/name found. Review candidates below or confirm this is a distinct person.';
          _saving = false;
        });
        return;
      }
      if (session.activeTenantId != null && session.uid != null) {
        await ref.read(localDatabaseProvider).deleteDraft(
              draftKey: 'first_timer:${session.activeTenantId}:${session.uid}',
              tenantId: session.activeTenantId!,
              userUid: session.uid!,
            );
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res?['queuedOffline'] == true ? 'Saved offline — queued for sync' : 'First-timer & 48h care case created')),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) setState(() { _message = e.toString(); _saving = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Register First-Timer / Person')),
      body: ListView(
        padding: const EdgeInsets.all(DesignTokens.space16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(DesignTokens.space16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _nameCtrl,
                    onChanged: (_) => _saveDraft(),
                    decoration: const InputDecoration(labelText: 'Full Name *'),
                  ),
                  const SizedBox(height: DesignTokens.space12),
                  TextField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    onChanged: (_) => _saveDraft(),
                    onEditingComplete: _checkDuplicates,
                    decoration: const InputDecoration(
                      labelText: 'Phone Number (Ghana 024... or +233...)',
                      hintText: 'Leave blank if unavailable (marks Info Needed)',
                    ),
                  ),
                  const SizedBox(height: DesignTokens.space12),
                  TextField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    onChanged: (_) => _saveDraft(),
                    decoration: const InputDecoration(labelText: 'Email (Optional)'),
                  ),
                  const SizedBox(height: DesignTokens.space12),
                  DropdownButtonFormField<String>(
                    initialValue: _contactPref,
                    decoration: const InputDecoration(labelText: 'Preferred Contact Method'),
                    items: const [
                      DropdownMenuItem(value: 'call', child: Text('Phone Call')),
                      DropdownMenuItem(value: 'whatsapp', child: Text('WhatsApp')),
                      DropdownMenuItem(value: 'sms', child: Text('SMS')),
                      DropdownMenuItem(value: 'visit', child: Text('In-Person Visit')),
                    ],
                    onChanged: (v) => setState(() => _contactPref = v ?? 'call'),
                  ),
                  const SizedBox(height: DesignTokens.space12),
                  DropdownButtonFormField<String>(
                    initialValue: _decisionType,
                    decoration: const InputDecoration(labelText: 'Decision / Interest'),
                    items: const [
                      DropdownMenuItem(value: 'first_visit', child: Text('First-Time Visit')),
                      DropdownMenuItem(value: 'salvation', child: Text('Salvation Decision')),
                      DropdownMenuItem(value: 'rededication', child: Text('Rededication')),
                      DropdownMenuItem(value: 'membership_interest', child: Text('Membership Interest')),
                      DropdownMenuItem(value: 'prayer_request', child: Text('Prayer Request')),
                    ],
                    onChanged: (v) => setState(() => _decisionType = v ?? 'first_visit'),
                  ),
                  const SizedBox(height: DesignTokens.space12),
                  OutlinedButton.icon(
                    onPressed: _checkDuplicates,
                    icon: const Icon(LucideIcons.search, size: 16),
                    label: const Text('Check Possible Duplicates'),
                  ),
                  if (_duplicates.isNotEmpty) ...[
                    const SizedBox(height: DesignTokens.space12),
                    Container(
                      padding: const EdgeInsets.all(DesignTokens.space12),
                      decoration: BoxDecoration(
                        color: DesignTokens.warningSoft,
                        borderRadius: BorderRadius.circular(DesignTokens.radiusCard),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Possible Shared Phone or Existing Person:', style: TextStyle(fontWeight: FontWeight.w700)),
                          ..._duplicates.map((d) {
                            final m = d as Map<String, dynamic>;
                            return Text('• ${m['fullName']} (${m['phoneE164'] ?? 'no phone'}) — ${m['matchReason']}');
                          }),
                          const SizedBox(height: 8),
                          OutlinedButton(
                            onPressed: _saving ? null : () => _submit(confirmNotDup: true),
                            child: const Text('Confirm Separate Person & Save'),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (_message != null) ...[
                    const SizedBox(height: DesignTokens.space12),
                    Text(_message!, style: const TextStyle(color: DesignTokens.danger)),
                  ],
                  const SizedBox(height: DesignTokens.space16),
                  ElevatedButton(
                    onPressed: _saving ? null : () => _submit(),
                    child: Text(_saving ? 'Saving...' : 'Save & Start 48h Follow-Up'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// P04: Duplicate Merge & CSV People Import
class DuplicateReviewScreen extends ConsumerStatefulWidget {
  const DuplicateReviewScreen({super.key});

  @override
  ConsumerState<DuplicateReviewScreen> createState() => _DuplicateReviewScreenState();
}

class _DuplicateReviewScreenState extends ConsumerState<DuplicateReviewScreen> {
  final _csvCtrl = TextEditingController(
    text: 'full_name,phone,membership_stage\nAkosuaFrimpong,0249988776,member',
  );
  final _sourceCtrl = TextEditingController();
  final _targetCtrl = TextEditingController();
  String? _result;

  @override
  void dispose() {
    _csvCtrl.dispose();
    _sourceCtrl.dispose();
    _targetCtrl.dispose();
    super.dispose();
  }

  Future<void> _importCsv({required bool commit}) async {
    final session = ref.read(authSessionProvider);
    final branches = session.tenantContext?.branches ?? const [];
    final branchId = session.selectedBranchId ?? (branches.isNotEmpty ? branches.first.id : null);
    if (session.activeTenantId == null || branchId == null) return;
    final res = await ref.read(apiClientProvider).postJson(
      '/imports/csv',
      tenantId: session.activeTenantId,
      body: {
        'importType': 'people',
        'branchId': branchId,
        'csvText': _csvCtrl.text,
        'commit': commit,
      },
    );
    if (mounted) setState(() => _result = res.toString());
  }

  Future<void> _merge() async {
    final tid = ref.read(authSessionProvider).activeTenantId;
    if (tid == null) return;
    final res = await ref.read(apiClientProvider).postJson(
      '/people/merge',
      tenantId: tid,
      body: {
        'sourcePersonId': _sourceCtrl.text.trim(),
        'targetPersonId': _targetCtrl.text.trim(),
        'reason': 'Verified duplicate person merge',
      },
    );
    if (mounted) setState(() => _result = 'Merged: $res');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Duplicate Merge & CSV Import')),
      body: ListView(
        padding: const EdgeInsets.all(DesignTokens.space16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(DesignTokens.space16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Safe Manual Person Merge', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  TextField(controller: _sourceCtrl, decoration: const InputDecoration(labelText: 'Duplicate Source Person ID')),
                  const SizedBox(height: 8),
                  TextField(controller: _targetCtrl, decoration: const InputDecoration(labelText: 'Target Survivor Person ID')),
                  const SizedBox(height: 12),
                  ElevatedButton(onPressed: _merge, child: const Text('Merge Duplicate Record')),
                ],
              ),
            ),
          ),
          const SizedBox(height: DesignTokens.space16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(DesignTokens.space16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('People CSV Import (Preview -> Commit)', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  TextField(controller: _csvCtrl, maxLines: 5),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton(onPressed: () => _importCsv(commit: false), child: const Text('Preview CSV')),
                      ElevatedButton(onPressed: () => _importCsv(commit: true), child: const Text('Commit Import')),
                    ],
                  ),
                  if (_result != null) ...[
                    const SizedBox(height: 12),
                    Text(_result!, style: const TextStyle(fontSize: 12)),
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

class _PersonDetailPopupDialog extends ConsumerStatefulWidget {
  final PersonItem person;
  final String branchName;
  final String shepherdName;
  final TenantContextModel? tenantContext;
  final VoidCallback onRefreshParent;

  const _PersonDetailPopupDialog({
    required this.person,
    required this.branchName,
    required this.shepherdName,
    required this.tenantContext,
    required this.onRefreshParent,
  });

  @override
  ConsumerState<_PersonDetailPopupDialog> createState() =>
      _PersonDetailPopupDialogState();
}

class _PersonDetailPopupDialogState
    extends ConsumerState<_PersonDetailPopupDialog> {
  bool _loading = true;
  bool _promoting = false;
  String? _error;
  int _selectedSection = 0; // 0: Overview, 1: Timeline, 2: Groups, 3: Care & Moves
  Map<String, dynamic>? _detail;
  Map<String, dynamic>? _timelineData;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final tid = ref.read(authSessionProvider).activeTenantId;
      final res = await ref.read(apiClientProvider).getJson(
        '/people/${widget.person.id}',
        tenantId: tid,
      );
      Map<String, dynamic>? tlRes;
      try {
        tlRes = await ref.read(apiClientProvider).getJson(
          '/people/${widget.person.id}/timeline',
          tenantId: tid,
        );
      } catch (_) {}
      if (mounted) {
        setState(() {
          _detail = res;
          _timelineData = tlRes;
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

  Future<void> _promoteToMember() async {
    if (_promoting) return;
    final ctx = ref.read(authSessionProvider).tenantContext;
    if (ctx == null) return;
    setState(() => _promoting = true);
    try {
      await ref.read(apiClientProvider).postJson(
        '/people/movements',
        tenantId: ctx.tenantId,
        body: {
          'personId': widget.person.id,
          'movementType': 'stage_promoted_member',
          'effectiveDate': DateTime.now().toIso8601String().split('T').first,
          'notes': 'Promoted via profile popup',
        },
      );
      await _load();
      widget.onRefreshParent();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not promote: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _promoting = false);
    }
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.person;
    final ctx = widget.tenantContext;
    final personMap = _detail?['person'] as Map<String, dynamic>?;
    final movements = _detail?['movements'] as List<dynamic>? ?? const [];
    final cases = _detail?['careCases'] as List<dynamic>? ?? const [];
    final tlSummary = _timelineData?['summary'] as Map<String, dynamic>?;
    final groupHistory =
        (_timelineData?['groupHistory'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();
    final invitedPeople =
        (_timelineData?['invitedPeople'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();
    final timelineEvents =
        (_timelineData?['timeline'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(PersonTimelineEvent.fromJson)
            .toList();

    final presentCount = (tlSummary?['presentCount'] as num?)?.toInt() ?? 0;
    final absentCount = (tlSummary?['absentCount'] as num?)?.toInt() ?? 0;
    final excusedCount = (tlSummary?['excusedCount'] as num?)?.toInt() ?? 0;
    final unknownCount = (tlSummary?['unknownCount'] as num?)?.toInt() ?? 0;
    final invitedCount = (tlSummary?['peopleInvitedCount'] as num?)?.toInt() ?? 0;
    final rateNum = (tlSummary?['attendanceRatePercent'] as num?)?.toDouble();
    final rateFraction = ((rateNum ?? 0) / 100).clamp(0.0, 1.0);
    final totalMarks =
        (presentCount + excusedCount + absentCount + unknownCount).clamp(1, 999999);
    final presentFlex = presentCount > 0 ? presentCount : 0;
    final excusedFlex = excusedCount > 0 ? excusedCount : 0;
    final absentFlex = (absentCount + unknownCount) > 0
        ? (absentCount + unknownCount)
        : (presentCount == 0 && excusedCount == 0 ? 1 : 0);

    final email = personMap?['email']?.toString() ??
        p.email ??
        '${p.fullName.toLowerCase().replaceAll(' ', '.')}@church.local';
    final phone = personMap?['phoneE164']?.toString() ?? p.phoneE164 ?? 'Not provided';
    final stage = personMap?['membershipStage']?.toString() ?? p.membershipStage;
    final status =
        personMap?['participationStatus']?.toString() ?? p.participationStatus;
    final canManagePeople = (ctx?.can('canManagePeopleDirectory') ?? false) ||
        (ctx?.can('canRegisterFirstTimer') ?? false);
    final canPromote = canManagePeople && stage != 'member';

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 460,
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: const Color(0xFF1F2128),
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.65),
                blurRadius: 36,
                offset: const Offset(0, 18),
              ),
            ],
          ),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF14151A),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Header Row: Avatar + Subtitle/Name + Circular ... / Close Menu
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 25,
                        backgroundColor: const Color(0xFFF97316).withValues(alpha: 0.22),
                        child: Text(
                          _initials(p.fullName),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${humanizeLabel(stage)} · ${widget.branchName}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: DesignTokens.inkSecondary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              p.fullName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      PopupMenuButton<String>(
                        color: const Color(0xFF1F2128),
                        onSelected: (val) {
                          if (val == 'close') {
                            Navigator.of(context).pop();
                          } else if (val == 'promote') {
                            _promoteToMember();
                          }
                        },
                        itemBuilder: (_) => [
                          if (canPromote)
                            const PopupMenuItem(
                              value: 'promote',
                              child: Text('Promote Stage'),
                            ),
                          const PopupMenuItem(
                            value: 'close',
                            child: Text('Close'),
                          ),
                        ],
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.08),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
                          ),
                          child: const Icon(
                            LucideIcons.moreHorizontal,
                            size: 18,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),

                  // Hero Metric + Circular Gauge Row
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final stackHero = constraints.maxWidth < 330;
                      final leftMetrics = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Services Attended',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: DesignTokens.inkSecondary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _loading ? '...' : '$presentCount / $totalMarks',
                            style: DesignTokens.tabularStyle.copyWith(
                              fontSize: 34,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: -1.0,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  'Shepherd: ${widget.shepherdName}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: DesignTokens.inkSecondary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                width: 5,
                                height: 5,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFF97316),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  phone,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      );

                      final gaugeWidget = Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 108,
                            height: 108,
                            child: CustomPaint(
                              painter: _CircularAttendanceGaugePainter(
                                fraction: rateFraction,
                                activeColor: const Color(0xFFF97316),
                                trackColor: Colors.white.withValues(alpha: 0.12),
                              ),
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      rateNum == null
                                          ? 'N/A'
                                          : '${rateNum.toStringAsFixed(0)}%',
                                      style: DesignTokens.tabularStyle.copyWith(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                    const Text(
                                      'Attendance',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: DesignTokens.inkSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFF97316),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                '$invitedCount invited',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: DesignTokens.inkSecondary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      );

                      if (stackHero) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            leftMetrics,
                            const SizedBox(height: 14),
                            Center(child: gaugeWidget),
                          ],
                        );
                      }
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(child: leftMetrics),
                          const SizedBox(width: 12),
                          gaugeWidget,
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 20),

                  // Segmented Participation Allocation Bar
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Flexible(
                        child: Text(
                          'Participation breakdown',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        rateNum == null
                            ? '0% present'
                            : '${rateNum.toStringAsFixed(0)}% present',
                        style: const TextStyle(
                          fontSize: 12,
                          color: DesignTokens.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: SizedBox(
                      height: 9,
                      child: Row(
                        children: [
                          if (presentFlex > 0)
                            Expanded(
                              flex: presentFlex,
                              child: Container(color: const Color(0xFFF97316)),
                            ),
                          if (presentFlex > 0 && (excusedFlex > 0 || absentFlex > 0))
                            const SizedBox(width: 2),
                          if (excusedFlex > 0)
                            Expanded(
                              flex: excusedFlex,
                              child: Container(color: const Color(0xFFD9F99D)),
                            ),
                          if (excusedFlex > 0 && absentFlex > 0)
                            const SizedBox(width: 2),
                          if (absentFlex > 0)
                            Expanded(
                              flex: absentFlex,
                              child: Container(color: Colors.white.withValues(alpha: 0.35)),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      _LegendDotLabel(
                        color: const Color(0xFFF97316),
                        text: 'Present ($presentCount)',
                      ),
                      _LegendDotLabel(
                        color: const Color(0xFFD9F99D),
                        text: 'Excused ($excusedCount)',
                      ),
                      _LegendDotLabel(
                        color: Colors.white.withValues(alpha: 0.45),
                        text: 'Absent (${absentCount + unknownCount})',
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // Action Pill Buttons
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      _PopupActionPill(
                        icon: LucideIcons.phoneCall,
                        label: 'Call',
                        onTap: p.phoneE164 == null
                            ? () {}
                            : () async {
                                try {
                                  await launchUrl(
                                    Uri.parse('tel:${p.phoneE164}'),
                                    mode: LaunchMode.externalApplication,
                                  );
                                } catch (_) {}
                              },
                      ),
                      if (canManagePeople)
                        _PopupActionPill(
                          icon: LucideIcons.arrowUpRight,
                          label: _promoting ? 'Promoting...' : 'Promote Stage',
                          onTap: _promoting
                              ? () {}
                              : () {
                                  if (stage == 'member') {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('This person is already at the Member stage.'),
                                      ),
                                    );
                                    return;
                                  }
                                  _promoteToMember();
                                },
                        ),
                      if ((ctx?.can('canViewConfidentialCareNotes') ?? false) ||
                          (ctx?.can('canAccessRestrictedCareNotes') ?? false))
                        _PopupActionPill(
                          icon: LucideIcons.shield,
                          label: 'Restricted Pastoral Notes',
                          onTap: () {
                            Navigator.of(context).pop();
                            context.push('/care/notes/${p.id}');
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Section Switcher for All Member Details
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final tab in [
                          (0, 'Overview'),
                          (1, 'Timeline (${timelineEvents.length})'),
                          (2, 'Groups (${groupHistory.length})'),
                          (3, 'Care & Moves (${cases.length + movements.length})'),
                        ]) ...[
                          if (tab.$1 > 0) const SizedBox(width: 6),
                          ChoiceChip(
                            visualDensity: VisualDensity.compact,
                            label: Text(tab.$2, style: const TextStyle(fontSize: 11.5)),
                            selected: _selectedSection == tab.$1,
                            onSelected: (_) => setState(() => _selectedSection = tab.$1),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        _error!,
                        style: const TextStyle(fontSize: 12, color: DesignTokens.danger),
                      ),
                    )
                  else if (_selectedSection == 0) ...[
                    _PopoverDetailRow(icon: LucideIcons.mail, label: 'Email', value: email),
                    const SizedBox(height: 8),
                    _PopoverDetailRow(icon: LucideIcons.phone, label: 'Mobile', value: phone),
                    const SizedBox(height: 8),
                    _PopoverDetailRow(icon: LucideIcons.mapPin, label: 'Branch', value: widget.branchName),
                    const SizedBox(height: 8),
                    _PopoverDetailRow(icon: LucideIcons.userCheck, label: 'Shepherd', value: widget.shepherdName),
                    const SizedBox(height: 8),
                    _PopoverDetailRow(
                      icon: LucideIcons.activity,
                      label: 'Status',
                      value: '${humanizeLabel(stage)} · ${humanizeLabel(status)}',
                    ),
                    if (invitedPeople.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        'Brought / Invited: ${invitedPeople.map((ip) => ip['fullName']).join(', ')}',
                        style: const TextStyle(fontSize: 12, color: DesignTokens.inkSecondary),
                      ),
                    ],
                  ] else if (_selectedSection == 1) ...[
                    if (timelineEvents.isEmpty)
                      const Text(
                        'No participation events recorded yet.',
                        style: TextStyle(fontSize: 12, color: DesignTokens.inkMuted),
                      )
                    else
                      for (final ev in timelineEvents.take(10))
                        Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.04),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      ev.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                    Text(
                                      '${ev.timestamp.split('T').first} · ${ev.subtitle}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: DesignTokens.inkSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              ReportStatusChip(status: ev.badge),
                            ],
                          ),
                        ),
                  ] else if (_selectedSection == 2) ...[
                    if (groupHistory.isEmpty)
                      const Text(
                        'No group membership history.',
                        style: TextStyle(fontSize: 12, color: DesignTokens.inkMuted),
                      )
                    else
                      for (final gh in groupHistory)
                        Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.04),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                          ),
                          child: Row(
                            children: [
                              const Icon(LucideIcons.users, size: 15, color: DesignTokens.inkSecondary),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${gh['groupName'] ?? 'Group'} (${gh['role'] ?? 'member'})',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                    Text(
                                      'Joined: ${gh['joinedAt']?.toString().split('T').first ?? ''}'
                                      '${gh['leftAt'] != null ? ' · Left: ${gh['leftAt'].toString().split('T').first}' : ' · Active'}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: DesignTokens.inkSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                  ] else ...[
                    if (cases.isEmpty && movements.isEmpty)
                      const Text(
                        'No care cases or membership movements recorded.',
                        style: TextStyle(fontSize: 12, color: DesignTokens.inkMuted),
                      )
                    else ...[
                      for (final c in cases)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(LucideIcons.heartHandshake, size: 16),
                          title: Text('${(c as Map)['caseType']} · ${c['status']}'),
                          subtitle: Text('Visit: ${c['visitStatus']}'),
                          onTap: () {
                            Navigator.of(context).pop();
                            context.push('/care/${c['id']}');
                          },
                        ),
                      for (final mv in movements)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(LucideIcons.gitCommitHorizontal, size: 16),
                          title: Text('${(mv as Map)['movementType'] ?? ''}'),
                          subtitle: Text('${mv['effectiveDate']} · ${mv['notes'] ?? ''}'),
                        ),
                    ],
                  ],

                  const SizedBox(height: 16),
                  // Footer matching "AS OF ... | REFRESHED ..."
                  Text(
                    '${widget.branchName.toUpperCase()}  |  ${humanizeLabel(status).toUpperCase()}',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10.5,
                      letterSpacing: 0.8,
                      fontWeight: FontWeight.w600,
                      color: DesignTokens.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CircularAttendanceGaugePainter extends CustomPainter {
  final double fraction;
  final Color activeColor;
  final Color trackColor;

  _CircularAttendanceGaugePainter({
    required this.fraction,
    required this.activeColor,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide - 12) / 2;
    const strokeWidth = 10.0;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    if (fraction > 0) {
      final activePaint = Paint()
        ..color = activeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -1.57079632679, // -pi/2 (12 o'clock)
        6.28318530718 * fraction.clamp(0.0, 1.0),
        false,
        activePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CircularAttendanceGaugePainter oldDelegate) =>
      oldDelegate.fraction != fraction || oldDelegate.activeColor != activeColor;
}

class _LegendDotLabel extends StatelessWidget {
  final Color color;
  final String text;

  const _LegendDotLabel({required this.color, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          text,
          style: const TextStyle(fontSize: 11, color: DesignTokens.inkSecondary),
        ),
      ],
    );
  }
}

class _PopupActionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _PopupActionPill({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: Colors.white),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
