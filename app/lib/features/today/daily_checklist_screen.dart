import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/app_providers.dart';
import '../../core/services/api_client.dart';
import '../../shared/widgets/spatial_widgets.dart';
import 'actor_todo_checklist_card.dart';

class DailyChecklistScreen extends ConsumerStatefulWidget {
  const DailyChecklistScreen({super.key});

  @override
  ConsumerState<DailyChecklistScreen> createState() =>
      _DailyChecklistScreenState();
}

class _DailyChecklistScreenState extends ConsumerState<DailyChecklistScreen> {
  bool _loading = true;
  String? _error;
  String _roleCode = 'member';
  List<dynamic> _checklist = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final session = ref.read(authSessionProvider);
    final tenantId = session.activeTenantId;
    if (tenantId == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Choose a church workspace before completing your tasks.';
        });
      }
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final response = await ref
          .read(apiClientProvider)
          .getJson(
            '/today',
            tenantId: tenantId,
            query: {
              if (session.selectedBranchId != null)
                'branchId': session.selectedBranchId!,
            },
          );
      final roleCode =
          response['activityChecklistRole']?.toString() ??
          session.tenantContext?.primaryRole ??
          'member';
      final checklist =
          response['activityChecklist'] as List<dynamic>? ?? const [];
      final items = parseRoleTodoItems(checklist, roleCode: roleCode);
      final activeItems = items
          .where(
            (item) => evaluateTodoActivityWindow(item, DateTime.now()).isActive,
          )
          .toList();

      if (!mounted) return;
      if (activeItems.isEmpty || activeItems.every((item) => item.completed)) {
        _finishChecklist();
        return;
      }

      setState(() {
        _roleCode = roleCode;
        _checklist = checklist;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.message;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.toString();
        });
      }
    }
  }

  void _finishChecklist() {
    ref.read(authSessionProvider.notifier).completeDailyChecklist();
    context.go('/today');
  }

  Future<void> _signOut() async {
    await ref.read(authSessionProvider.notifier).signOut();
    if (mounted) context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authSessionProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(session.tenantContext?.name ?? 'Your Tasks'),
        actions: [
          TextButton.icon(
            onPressed: _signOut,
            icon: const Icon(Icons.logout),
            label: const Text('Log out'),
          ),
        ],
      ),
      body: SpatialBackdropShell(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'We couldn’t load your tasks.',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 8),
                          Text(_error!, textAlign: TextAlign.center),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: _load,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Try again'),
                          ),
                        ],
                      ),
                    ),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Your tasks for today',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Complete the active tasks below to unlock your dashboard.',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 20),
                        ActorTodoChecklistCard(
                          key: const Key('daily-required-checklist'),
                          roleCode: _roleCode,
                          rawChecklist: _checklist,
                          onAllActiveCompleted: _finishChecklist,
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
