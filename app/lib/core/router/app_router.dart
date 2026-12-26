import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/models/app_models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/design_tokens.dart';
import '../../features/activities/activities_screens.dart';
import '../../features/auth/auth_screens.dart';
import '../../features/care/care_screens.dart';
import '../../features/finance/finance_screens.dart';
import '../../features/groups/groups_screens.dart';
import '../../features/meetings/meetings_screens.dart';
import '../../features/messages/messages_screens.dart';
import '../../features/modules/optional_modules_screens.dart';
import '../../features/more_admin/admin_screens.dart';
import '../../features/people/people_screens.dart';
import '../../features/reports/oversight_screens.dart';
import '../../features/reports/reports_screens.dart';
import '../../features/today/daily_checklist_screen.dart';
import '../../features/today/today_screens.dart';
import '../../shared/widgets/floating_glass_nav_bar.dart';
import '../../shared/widgets/spatial_widgets.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

CustomTransitionPage<void> _buildSmoothPage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 220),
    reverseTransitionDuration: const Duration(milliseconds: 180),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.025),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/',
    redirect: (context, state) {
      final session = ref.read(authSessionProvider);
      final loc = state.matchedLocation;
      if (session.isInitializing) {
        return loc == '/session-restoring' ? null : '/session-restoring';
      }
      if (loc == '/session-restoring') {
        return session.isAuthenticated ? '/today' : '/';
      }
      const publicRoutes = {
        '/',
        '/auth',
        '/signin',
        '/setup',
        '/accept-invite',
      };
      if (!session.isAuthenticated && !publicRoutes.contains(loc)) {
        return '/';
      }
      if (session.isAuthenticated &&
          session.activeTenantId != null &&
          !session.dailyChecklistComplete &&
          !const {
            '/daily-checklist',
            '/setup',
            '/accept-invite',
          }.contains(loc)) {
        return '/daily-checklist';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/session-restoring',
        builder: (_, _) =>
            const Scaffold(body: Center(child: CircularProgressIndicator())),
      ),
      // Home Page = Login Page (A01-A04)
      GoRoute(path: '/', builder: (_, _) => const SignInScreen()),
      GoRoute(path: '/auth', redirect: (_, _) => '/'),
      GoRoute(path: '/signin', redirect: (_, _) => '/'),
      GoRoute(
        path: '/setup',
        pageBuilder: (_, st) => _buildSmoothPage(st, const ChurchSetupScreen()),
      ),
      GoRoute(
        path: '/accept-invite',
        pageBuilder: (_, st) => _buildSmoothPage(
          st,
          AcceptInviteScreen(initialToken: st.uri.queryParameters['token']),
        ),
      ),
      GoRoute(
        path: '/workspaces',
        pageBuilder: (_, st) => _buildSmoothPage(st, const WorkspacesScreen()),
      ),
      GoRoute(
        path: '/daily-checklist',
        builder: (_, _) => const DailyChecklistScreen(),
      ),

      // Primary 5-Destination Floating Glass Shell
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          final outerKeyboardOpen =
              MediaQuery.viewInsetsOf(context).bottom > 0 ||
              View.of(context).viewInsets.bottom > 0;

          return Consumer(
            builder: (context, ref, _) {
              final session = ref.watch(authSessionProvider);
              final name = (session.displayName ?? session.email ?? 'GW')
                  .trim();
              final parts = name
                  .split(RegExp(r'\s+'))
                  .where((p) => p.isNotEmpty)
                  .toList();
              final initials = parts.length >= 2
                  ? '${parts[0][0]}${parts[1][0]}'.toUpperCase()
                  : (name.length >= 2
                        ? name.substring(0, 2).toUpperCase()
                        : 'GW');

              return LayoutBuilder(
                builder: (context, constraints) {
                  final isWide =
                      constraints.maxWidth >= DesignTokens.desktopBreakpoint;
                  if (isWide) {
                    final tenantContext = session.tenantContext;
                    final showScopeBar =
                        tenantContext != null &&
                        tenantContext.isSeniorPastor &&
                        tenantContext.branches.isNotEmpty;
                    return Scaffold(
                      body: SpatialBackdropShell(
                        child: SafeArea(
                          child: Row(
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  14,
                                  6,
                                  14,
                                ),
                                child: SpatialSideRail(
                                  currentIndex: navigationShell.currentIndex,
                                  userInitials: initials,
                                  destinations: [
                                    for (final d in kPrimaryNavDestinations)
                                      SpatialNavDestination(
                                        icon: d.icon,
                                        label: d.label,
                                      ),
                                  ],
                                  onSelectIndex: (idx) {
                                    final reselect =
                                        idx == navigationShell.currentIndex;
                                    navigationShell.goBranch(
                                      idx,
                                      initialLocation: reselect,
                                    );
                                  },
                                  onSettingsTap: () =>
                                      context.push('/settings'),
                                  onProfileTap: () =>
                                      context.push('/workspace-account'),
                                  onLogoutTap: () async {
                                    final router = GoRouter.of(context);
                                    await ref
                                        .read(authSessionProvider.notifier)
                                        .signOut();
                                    router.go('/');
                                  },
                                ),
                              ),
                              Expanded(
                                child: Center(
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: DesignTokens.maxContentWidth,
                                    ),
                                    child: Column(
                                      children: [
                                        Expanded(child: navigationShell),
                                        if (showScopeBar && !outerKeyboardOpen)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              bottom: 12,
                                            ),
                                            child: SpatialBottomScopeBar(
                                              onQuickAdd: () =>
                                                  context.go('/activities'),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }

                  return Scaffold(
                    body: SpatialBackdropShell(
                      child: Column(
                        children: [
                          Expanded(child: navigationShell),
                          FloatingGlassNavBar(
                            currentIndex: navigationShell.currentIndex,
                            overrideHide: outerKeyboardOpen ? true : null,
                            onSelectIndex: (idx) {
                              navigationShell.goBranch(
                                idx,
                                initialLocation: false,
                              );
                            },
                            onReselectCurrentTab: (idx) {
                              navigationShell.goBranch(
                                idx,
                                initialLocation: true,
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/today', builder: (_, _) => const TodayScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/people',
                builder: (_, _) => const PeopleListScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/activities',
                builder: (_, _) => const ActivitiesListScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/messages',
                builder: (_, _) => const MessagesHubScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/more', builder: (_, _) => const MoreHubScreen()),
            ],
          ),
        ],
      ),

      // Notifications (T02)
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/notifications',
        builder: (_, _) => const NotificationsScreen(),
      ),

      // People Details & Duplicates (P02-P04)
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/people/add-first-timer',
        builder: (_, _) => _PermissionGuard(
          allow: (ctx) => ctx?.can('canRegisterFirstTimer') ?? false,
          message: 'Registering first-timers requires Pastor, Admin, Leader, or Attendance Volunteer permission.',
          child: const AddFirstTimerScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/people/duplicates',
        builder: (_, _) => _PermissionGuard(
          allow: (ctx) => ctx?.can('canImportDuplicates') ?? false,
          message: 'Duplicate review and CSV imports require Pastor or Administrator permission.',
          child: const DuplicateReviewScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/people/:personId',
        builder: (_, st) =>
            PersonDetailScreen(personId: st.pathParameters['personId']!),
      ),

      // First-Timer 48h Care (C01-C04)
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/care',
        builder: (_, _) => _PermissionGuard(
          allow: (ctx) => ctx?.can('canViewCareQueue') ?? false,
          message: '48-hour pastoral care is restricted to authorised pastors, leaders, and care workers.',
          child: const CareQueueScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/care/notes/:personId',
        builder: (_, st) => _PermissionGuard(
          allow: (ctx) => ctx?.can('canViewConfidentialCareNotes') ?? false,
          message: 'Confidential pastoral notes are strictly restricted to authorised pastors.',
          child: PastoralNotesAndRulesScreen(
            personId: st.pathParameters['personId']!,
          ),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/care/:caseId',
        builder: (_, st) => _PermissionGuard(
          allow: (ctx) => ctx?.can('canViewCareQueue') ?? false,
          message: 'Pastoral care case details are restricted to authorised care roles.',
          child: CareCaseDetailScreen(caseId: st.pathParameters['caseId']!),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/care/:caseId/log',
        builder: (_, st) => _PermissionGuard(
          allow: (ctx) => ctx?.can('canViewCareQueue') ?? false,
          message: 'Logging care calls and visits requires care assignment permission.',
          child: CareActionScreen(caseId: st.pathParameters['caseId']!),
        ),
      ),

      // Activities, Attendance, Sunday Reports (E02-E05)
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/activities/create',
        builder: (_, _) => _PermissionGuard(
          allow: (ctx) => ctx?.can('canManageActivities') ?? false,
          message: 'Creating activities requires Pastor, Administrator, or Group Leader permission.',
          child: const CreateActivityScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/activities/sunday-report',
        builder: (_, st) => _PermissionGuard(
          allow: (ctx) =>
              (ctx?.can('canCoordinateServiceReport') ?? false) ||
              (ctx?.can('canTakeAttendance') ?? false) ||
              (ctx?.can('canAccessFinance') ?? false),
          message: 'Service report sections require Service Recorder, Pastor, Finance, or Attendance permission.',
          child: SundayReportAndVolunteersScreen(
            initialSection: st.uri.queryParameters['section'],
          ),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/activities/:activityId',
        builder: (_, st) =>
            ActivityDetailScreen(activityId: st.pathParameters['activityId']!),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/activities/:activityId/edit',
        builder: (_, st) => _PermissionGuard(
          allow: (ctx) => ctx?.can('canManageActivities') ?? false,
          message: 'Editing activity schedules requires Pastor, Administrator, or Group Leader permission.',
          child: CreateActivityScreen(
            editActivityId: st.pathParameters['activityId'],
          ),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/activities/:activityId/attendance',
        builder: (_, st) => _PermissionGuard(
          allow: (ctx) => ctx?.can('canTakeAttendance') ?? false,
          message: 'Taking named attendance requires Attendance Volunteer, Leader, Recorder, or Pastor permission.',
          child: AttendanceRegisterScreen(
            activityId: st.pathParameters['activityId']!,
          ),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/activities/:activityId/sunday-report',
        builder: (_, st) => _PermissionGuard(
          allow: (ctx) =>
              (ctx?.can('canCoordinateServiceReport') ?? false) ||
              (ctx?.can('canTakeAttendance') ?? false) ||
              (ctx?.can('canAccessFinance') ?? false),
          message: 'Service report access is restricted to authorised report section owners.',
          child: SundayReportAndVolunteersScreen(
            activityId: st.pathParameters['activityId'],
            initialSection: st.uri.queryParameters['section'],
          ),
        ),
      ),

      // Groups (G01-G03)
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/groups',
        builder: (_, _) => const GroupsListScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/groups/create',
        builder: (_, _) => _PermissionGuard(
          allow: (ctx) => ctx?.can('canManageGroups') ?? false,
          message: 'Creating groups requires Senior Pastor, Branch Pastor, or Administrator permission.',
          child: const CreateOrReassignGroupScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/groups/requests',
        builder: (_, st) => _PermissionGuard(
          allow: (ctx) =>
              (ctx?.can('canManageGroups') ?? false) ||
              (ctx?.can('canManageActivities') ?? false),
          message: 'Reviewing group membership requests requires Group Leader or Pastor permission.',
          child: GroupMembershipRequestsScreen(
            groupId: st.uri.queryParameters['groupId'],
          ),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/groups/:groupId/edit',
        builder: (_, st) => _PermissionGuard(
          allow: (ctx) => ctx?.can('canManageGroups') ?? false,
          message: 'Editing group settings requires Pastor or Administrator permission.',
          child: CreateOrReassignGroupScreen(
            editGroupId: st.pathParameters['groupId'],
          ),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/groups/:groupId',
        builder: (_, st) =>
            GroupDetailScreen(groupId: st.pathParameters['groupId']!),
      ),

      // Messages & Broadcasts (M02-M04)
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/messages/compose',
        builder: (_, _) => _PermissionGuard(
          allow: (ctx) =>
              (ctx?.can('canBroadcastAllChurch') ?? false) ||
              (ctx?.can('canBroadcastBranch') ?? false) ||
              (ctx?.can('canBroadcastGroup') ?? false),
          message: 'Sending announcements requires Pastor or Group Leader permission.',
          child: const BroadcastComposerScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/messages/thread/:conversationId',
        builder: (_, st) =>
            ThreadScreen(conversationId: st.pathParameters['conversationId']!),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/messages/announcements/:announcementId',
        builder: (_, st) => AnnouncementDetailScreen(
          announcementId: st.pathParameters['announcementId']!,
        ),
      ),

      // LiveKit Voice/Video Meetings (V01-V03)
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/meetings/:activityId/lobby',
        builder: (_, st) =>
            PreJoinLobbyScreen(activityId: st.pathParameters['activityId']!),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/meetings/:activityId/live',
        builder: (_, st) => LiveMeetingRoomScreen(
          activityId: st.pathParameters['activityId']!,
          connectionExtra: st.extra as Map<String, dynamic>?,
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/meetings/:activityId/summary',
        builder: (_, st) =>
            MeetingSummaryScreen(activityId: st.pathParameters['activityId']!),
      ),

      // Finance (F01-F06)
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/finance',
        pageBuilder: (_, st) => _buildSmoothPage(
          st,
          _PermissionGuard(
            allow: (ctx) => ctx?.can('canAccessFinance') ?? false,
            message: 'Church financial records require Senior Pastor or an explicit Finance Officer appointment.',
            child: const FinanceOverviewScreen(),
          ),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/finance/record',
        pageBuilder: (_, st) => _buildSmoothPage(
          st,
          _PermissionGuard(
            allow: (ctx) => ctx?.can('canAccessFinance') ?? false,
            message: 'Recording financial entries requires Senior Pastor or Finance Officer permission.',
            child: RecordFinanceScreen(
              initialKind: st.uri.queryParameters['kind'] ?? 'expense',
            ),
          ),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/finance/register',
        builder: (_, _) => _PermissionGuard(
          allow: (ctx) => ctx?.can('canAccessFinance') ?? false,
          message: 'Viewing the financial register requires Senior Pastor or Finance Officer permission.',
          child: const TransactionRegisterScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/finance/reconcile',
        builder: (_, _) => _PermissionGuard(
          allow: (ctx) => ctx?.can('canAccessFinance') ?? false,
          message: 'Bank reconciliation requires Senior Pastor or Finance Officer permission.',
          child: const BankReconcileScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/finance/budgets',
        builder: (_, _) => _PermissionGuard(
          allow: (ctx) => ctx?.can('canAccessFinance') ?? false,
          message: 'Financial budgets require Senior Pastor or Finance Officer permission.',
          child: const BudgetsAndGatewaysScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/finance/entries/:entryId',
        builder: (_, st) => _PermissionGuard(
          allow: (ctx) => ctx?.can('canAccessFinance') ?? false,
          message: 'Viewing financial entries requires Senior Pastor or Finance Officer permission.',
          child: EntryDetailScreen(entryId: st.pathParameters['entryId']!),
        ),
      ),

      // Reports (R01-R04)
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/reports',
        builder: (_, _) => _PermissionGuard(
          allow: (ctx) =>
              (ctx?.can('canViewOperationalReports') ?? false) ||
              (ctx?.can('canAccessFinance') ?? false),
          message: 'Church reports are restricted to authorised leadership, operational, and finance roles.',
          child: const ReportsHubScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/oversight',
        builder: (_, st) => _PermissionGuard(
          allow: (ctx) => ctx?.can('canViewOversight') ?? false,
          message: 'Participation oversight is restricted to authorised pastors, administrators, and group leaders.',
          child: ParticipationOversightScreen(
            initialGroupId: st.uri.queryParameters['groupId'],
            initialBranchId: st.uri.queryParameters['branchId'],
            initialTabIndex:
                int.tryParse(st.uri.queryParameters['tab'] ?? '0') ?? 0,
          ),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/reports/revisions',
        builder: (_, _) => _PermissionGuard(
          allow: (ctx) =>
              (ctx?.can('canViewOperationalReports') ?? false) ||
              (ctx?.can('canAccessFinance') ?? false),
          message: 'Saved report snapshots are restricted to authorised reporting roles.',
          child: const SavedViewsAndRevisionsScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/reports/branches',
        builder: (_, _) => _PermissionGuard(
          allow: (ctx) =>
              (ctx?.can('canViewOperationalReports') ?? false) ||
              (ctx?.can('canAccessFinance') ?? false),
          message: 'Branch comparison reports are restricted to authorised reporting roles.',
          child: const BranchComparisonScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/reports/:reportKey',
        builder: (_, st) => _PermissionGuard(
          allow: (ctx) =>
              (ctx?.can('canViewOperationalReports') ?? false) ||
              (ctx?.can('canAccessFinance') ?? false),
          message:
              'Church reports are restricted to authorised reporting roles.',
          child: ReportDetailScreen(reportKey: st.pathParameters['reportKey']!),
        ),
      ),

      // Branches, Leadership, Settings, Support & Platform Ops (B01-S03)
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/branches',
        builder: (_, _) => _PermissionGuard(
          allow: (ctx) =>
              (ctx?.can('canViewBranches') ?? false) ||
              (ctx?.can('canManageBranches') ?? false) ||
              (ctx?.isSeniorPastor ?? false),
          message: 'Branch management requires Senior Pastor, Branch Pastor, or Church Administrator permission.',
          child: const BranchesOverviewScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/branches/settings',
        builder: (_, _) => _PermissionGuard(
          allow: (ctx) =>
              (ctx?.can('canViewBranches') ?? false) ||
              (ctx?.can('canManageBranches') ?? false) ||
              (ctx?.isSeniorPastor ?? false),
          message: 'Branch settings require Senior Pastor, Branch Pastor, or Church Administrator permission.',
          child: const BranchSettingsScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/leadership',
        builder: (_, _) => _PermissionGuard(
          allow: (ctx) =>
              (ctx?.can('canAppointLeaders') ?? false) ||
              (ctx?.can('canViewOversight') ?? false),
          message: 'Leadership workload and appointments are restricted to authorised pastors and administrators.',
          child: const LeadershipDirectoryScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/leadership/transfer',
        builder: (_, _) => _PermissionGuard(
          allow: (ctx) => ctx?.can('canAppointLeaders') ?? false,
          message: 'Only the Senior Pastor / Church Owner may appoint, remove, or reassign church roles.',
          child: const RoleTransferScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/settings',
        builder: (_, _) => const SettingsScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/workspace-account',
        builder: (_, _) => const WorkspaceAccountScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/support',
        builder: (_, _) => const SupportAndGrantsScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/platform-ops',
        builder: (_, _) => _PermissionGuard(
          allow: (ctx) =>
              (ctx?.isPlatformAdmin ?? false) ||
              (ctx?.can('canViewPlatformOps') ?? false),
          message:
              'Platform operations require Platform Administrator permission.',
          child: const PlatformAdminScreen(),
        ),
      ),

      // P2 Optional Modules (Gated behind enabledModules)
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/modules',
        builder: (_, _) => const OptionalModulesHubScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/modules/:moduleKey',
        builder: (_, st) => OptionalModuleWorkspaceScreen(
          moduleKey: st.pathParameters['moduleKey']!,
        ),
      ),
      GoRoute(path: '/platform-admin', redirect: (_, _) => '/platform-ops'),
      GoRoute(
        path: '/oversight/participation',
        redirect: (_, _) => '/oversight',
      ),
      GoRoute(path: '/people/import', redirect: (_, _) => '/people/duplicates'),
      GoRoute(
        path: '/activities/:activityId/report',
        redirect: (_, st) =>
            '/activities/${st.pathParameters['activityId']}/sunday-report',
      ),
    ],
  );
  ref.listen<AuthSessionState>(authSessionProvider, (_, _) => router.refresh());
  ref.onDispose(router.dispose);
  return router;
});

class _PermissionGuard extends ConsumerWidget {
  final bool Function(TenantContextModel? ctx) allow;
  final String message;
  final Widget child;

  const _PermissionGuard({
    required this.allow,
    required this.message,
    required this.child,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authSessionProvider);
    final ctx = session.tenantContext;
    if (session.isAuthenticated && allow(ctx)) return child;

    return Scaffold(
      appBar: AppBar(title: const Text('Access Restricted')),
      body: SpatialBackdropShell(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: SpatialGlassPanel(
                title: 'Access Denied',
                icon: LucideIcons.shieldAlert,
                iconColor: const Color(0xFFFF3B5C),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(message),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () =>
                          context.go(session.isAuthenticated ? '/today' : '/'),
                      icon: const Icon(LucideIcons.arrowLeft, size: 16),
                      label: Text(
                        session.isAuthenticated
                            ? 'Return to Today'
                            : 'Return to Sign In',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
