# Durable Progress Log

> **Historical record:** Entries below document the original Firebase/Data Connect implementation. They are retained as a project history, not as evidence of the current code or deployment state. Refer to the [release runbook](release-runbook.md) for active commands and the [integration checklist](environment-integration-checklist.md) for known feature limitations.

## 2026-11-15 — Session Start & Phase 0 Initialization
- Inspected workspace `/Users/joshuakwesitsalachklevor/Desktop/develop/GhalyWorld Church Manager` (empty directory).
- Verified environment tooling:
  - Flutter `3.47.9` (stable), Dart `3.13.7`
  - Firebase CLI `15.36.0` (note: `firebase login:list` has no active authenticated user; project ID `church-manager-e5ec1` / `533296769479` provided for configuration)
  - Node `v26.12.1`, npm `12.2.1`
  - Android SDK `37.0.0`, Xcode `27.2`, CocoaPods `1.17.0`, Chrome `157.0.8103.51`
  - Android Studio bundled JDK 25 at `/Applications/Android Studio.app/Contents/jbr/Contents/Home`
- Verified official Firebase SQL Connect (Data Connect) & pub.dev package versions (`firebase_core 5.1.0`, `firebase_auth 7.0.1`, `firebase_data_connect 0.4.1`, `firebase_storage 14.0.1`, `cloud_functions 7.0.1`, `firebase_messaging 17.0.1`, `flutter_riverpod 3.5.0`, `go_router 18.1.4`, `livekit_client 2.13.2`, `drift 2.35.4`, `drift_flutter 0.3.1`, `lucide_icons_flutter 4.0.3`).
- Created Phase 0 architecture, design tokens, permission matrix, metric dictionary, data model, environment checklist, and backlog artifacts.
- Next: Write `requirements-traceability-matrix.md`, initialize monorepo (`firebase.json`, `dataconnect/`, `functions/`, `app/`, `landing/`), and verify `firebase dataconnect:compile` + local emulator execution.


## 2026-11-15 — End-to-End Implementation, Fixes & Final Verification Pass
- **Backend & Data Connect (`dataconnect/`, `functions/`):**
  - Compiled Firebase SQL Connect schema (`01_identity.gql`..`06_reliability_reports_p2.gql`), `dataconnect/migrations/001_supplementary_constraints_views.sql`, and connector operations (`client_operations.gql`, `server_operations.gql`), generating Dart and Admin Node SDKs.
  - Implemented Express + Cloud Functions v2 API & webhooks/workers (`functions/src/index.ts`, `db/dataconnect.ts`, `middleware/authz.ts`, `domain/*`, `modules/*`, `workers/outbox_worker.ts`).
  - Fixed `outbox_worker.ts` query key from `notificationPreference(key: { uid: $uid })` to `notificationPreference(key: { userUid: $uid })` and added `'care_assignment_notification'` delivery handling.
  - Strengthened `functions/test/emulator_integration.js` to assert `workerRun.json.outbox.failed === 0` and `workerRun.json.outbox.succeeded >= 2`.
  - **Verified after final backend edit:**
    - `npm --prefix functions run build && npm --prefix functions test` -> exit code `0` (`tests 9`, `pass 9`, `fail 0`).
    - `firebase emulators:exec --only auth,dataconnect,functions,storage --project church-manager-e5ec1 "node functions/test/emulator_integration.js"` -> exit code `0`, `ALL E2E EMULATOR INTEGRATION ASSERTIONS PASSED CLEANLY!` (`outboxSucceeded: 3`).
- **Flutter Multi-Platform App & Landing (`app/`, `landing/`):**
  - Built screens across `app/lib/features/*`, routing in `app/lib/core/router/app_router.dart`, Riverpod state (`app_providers.dart`), Drift persistence (`local_database.dart`), and shared UI/Floating Glass nav (`app/lib/shared/widgets/`).
  - Aligned `kStandardReports` (`REP-01`..`REP-13`) and `BranchComparisonScreen` (`REP-12`) in `app/lib/features/reports/reports_screens.dart` with `REPORT_CATALOG` in `functions/src/modules/reports.ts`, rendering structured `DataTable`, `completenessStatus`, and `AccessibleBarChart` outputs.
  - **Verified after final Flutter edit:**
    - `cd app && flutter analyze && flutter test` -> exit code `0` (`No issues found!`, `+7: All tests passed!` across 4 test files).
    - `cd app && flutter build web --base-href=/app/ && flutter build apk --debug && flutter build ios --no-codesign` -> exit code `0` (`✓ Built build/web`, `✓ Built build/app/outputs/flutter-apk/app-debug.apk`, `✓ Built build/ios/iphoneos/Runner.app (48.8MB)`).
  - Verified `node --check landing/app.js` -> exit code `0`, and verified local HTTP `200` staging of `landing/` + `app/build/web/` at `/` and `/app/` prior to cleanup.
- **Open Blockers & External Dependencies Recorded:**
  - `firebase login` has no active session on this machine; `flutterfire configure` & `firebase deploy` remain pending user authentication.
  - `LIVEKIT_URL`, `LIVEKIT_API_KEY`, `LIVEKIT_API_SECRET` and `PAYMENT_WEBHOOK_SECRET` are unset locally (webhook signature paths and live room media unverified).
  - `app/build/web/` does not bundle `sqlite3.wasm` / `drift_worker.js` yet (documented in `docs/release-runbook.md` & `docs/environment-integration-checklist.md`).
  - `pg_dump` / `pg_restore` binaries absent in local macOS PATH (`./scripts/backup_restore_drill.sh` exited `0` verifying the 130-line SQL migration only).
  - Automated Chrome DevTools DOM inspection was blocked because `DevToolsActivePort` was unavailable on this machine.
  - Standalone `A02 Recover access` (`/recover`) route was not added to `app/lib/core/router/app_router.dart` (`SignInScreen` / `ChurchSetupScreen` / `AcceptInviteScreen` / `WorkspacesScreen` handle `/auth`, `/setup`, `/accept-invite`, `/workspaces`).

## 2026-11-15 — Configurable Service Schedules, Service Recorder & Closing-Time Report Reminders (Completed & Verified)

- **Backend & PostgreSQL Schema (`dataconnect/` & `functions/`):**
  - Updated `dataconnect/schema/01_identity.gql` (`tenants`, `branches`) and `dataconnect/schema/03_groups_and_activities.gql` (`ActivityTemplate`, `ActivityInstance`, `SundayServiceReport`, `ServiceReportSubmissionHistory`, `ServiceReminderSchedule`).
  - Implemented `functions/src/modules/service_schedule_utils.ts` (DST-aware timezone preview, explicit overnight validation, no invented starting times or global 12:00 closing default, `draft` vs `published` gating, separate `actual_starts_at` / `actual_closing_at` policy toggle).
  - Updated `functions/src/modules/tenant.ts`, `functions/src/modules/activities.ts`, `functions/src/modules/service_reports.ts`, `functions/src/modules/outbox.ts`, and `functions/src/index.ts` for role-scoped defaults, Service Recorder & acting replacement assignment, section-owned workflows (`attendance`, `ministry`, `finance`, `review`), financial confidentiality redaction (`restricted: true`), section-specific deep-linked reminder generation, stopping/correction/deadline escalation rules (without auto-submitting or altering 48h first-timer deadlines), and idempotent outbox dispatch.
  - Added 6 backend schedule unit tests (`functions/test/service_schedule.test.ts`, 15 total passing backend tests) and expanded 10-section E2E Firebase Emulator integration tests (`functions/test/emulator_integration.js`, `outboxSucceeded: 7`).
  - Final verification: `npm --prefix functions run build && npm --prefix functions test` (`15/15` pass), Firebase Emulators (`auth,dataconnect,functions,storage`) E2E (`outboxSucceeded: 7`, exit `0`), `flutter analyze` (`No issues found!`), and `flutter test` (`+13: All tests passed!`).

- **Flutter Android, iOS & Web Clients (`app/`):**
  - Added `app/lib/core/models/service_schedule_models.dart`, `app/lib/core/domain/service_schedule_helper.dart` (full `package:timezone/data/latest_all.dart` zone database), updated `app_models.dart`, `app_providers.dart` (treats both `isNetworkError` and `statusCode == 0` as offline for Drift outbox queueing), `app_router.dart` (`/activities/:activityId/edit`, `/activities/:activityId/sunday-report?section=...`), `sample_demo_data.dart`, and `common_widgets.dart` (`ReportStatusChip`, `ScheduleReminderPreviewCard`).
  - Integrated into existing screens (`BranchSettingsScreen`, `CreateActivityScreen`, `ActivityDetailScreen`, `SundayReportAndVolunteersScreen`, `TodayScreen`, `NotificationsScreen`) with zero extra main navigation tab, 320px/2.0x text-scale & reduced-motion compatibility, and visual inspection of 7 screenshots saved in `docs/screenshots/` (`today_service_tasks.png`, `branch_settings.png`, `create_service_schedule.png`, `activity_detail_reminders.png`, `sunday_report_confidential.png`, `sunday_report_finance.png`, `notifications_inbox.png`).

- **Builds & Remaining External Blockers:**
  - `flutter build web --base-href=/app/` -> succeeded (`build/web`).
  - `flutter build apk --debug` -> succeeded (`build/app/outputs/flutter-apk/app-debug.apk`).
  - `flutter build ios --no-codesign` -> succeeded (`build/ios/iphoneos/Runner.app`, manual codesigning required before device deploy).
  - **Environment/Credential Blockers (Honest Status):** Live Firebase project deployment (`firebase deploy`), physical Android/iOS APNs/FCM push token delivery, `LIVEKIT_*` real-time video credentials, and `PAYMENT_WEBHOOK_SECRET` payment webhook tests are not run here due to absent live cloud credentials and physical test devices.


## 2026-11-15 — Unified All-Activity Workflow, Searchable Attendance & Scoped Participation Oversight (Completed & Verified)

- **Backend & SQL Connect (`dataconnect/` & `functions/`):**
  - Extended unified activity scheduling, multi-group participation (`ActivityGroupLink`), expected roster deduplication, `cancelled` / `not_held` status exclusion from denominators, late-evening quiet hours (`lateEveningPolicy`), online participation reconciliation (`POST /activities/:id/reconcile-online`), and outreach worker evangelism logs (`outreachLogs`) in `functions/src/modules/activities.ts`.
  - Enforced tailored report policies (`getActivityReportPolicy`) in `functions/src/modules/service_reports.ts` so rehearsal/leadership/training activities omit Offerings and Decisions for Christ while preserving finance confidentiality and approval permissions on Sunday/midweek services.
  - Built scoped participation oversight (`church_wide`, `branch_scoped`, `group_leader`), Member-by-Meeting Matrix, mobile person timeline (`getPersonParticipationTimeline` fixing `CareCase` `createdAt`/`completedAt` fields), repeated absence / unrecorded alerts, `peopleBroughtAttendedCount` staff drilldowns, and CSV/XLSX/PDF exports in `functions/src/modules/oversight.ts` and `functions/src/modules/report_exports.ts` (plus group authority & membership request approvals in `functions/src/modules/groups.ts`).
  - **Verified after final backend edits:**
    - `npm --prefix functions run build && npm --prefix functions test` -> exit code `0` (`tests 19`, `pass 19`, `fail 0`).
    - `JAVA_HOME="/Applications/Android Studio.app/Contents/jbr/Contents/Home" firebase emulators:exec --only dataconnect,auth,functions,storage "node functions/test/emulator_integration.js"` -> exit code `0`, `ALL E2E EMULATOR INTEGRATION ASSERTIONS PASSED CLEANLY!` (`outboxSucceeded: 13`, incl. Stage 11 unified activity/group/oversight assertions).
- **Flutter Android, iOS & Web Clients (`app/`):**
  - Updated `app/lib/features/activities/activities_screens.dart` (`CreateActivityScreen`, `AttendanceRegisterScreen` with searchable multi-select `Select Members (Multi-Select)` dialog, `_openAddAttendeeSheet` duplicate detection & `Add to group and mark present` approval request workflow, and `SundayReportAndVolunteersScreen` activity-tailored section policy).
  - Updated `app/lib/features/groups/groups_screens.dart` (`GroupMembershipRequestsScreen` responsive `Wrap` action buttons), `app/lib/features/people/people_screens.dart` (`PersonDetailScreen` `Participation & Attendance Summary`, `Group Membership History`, and `Mobile Participation Timeline`), `app/lib/shared/widgets/common_widgets.dart` (`ReportStatusChip` badges for `present`, `absent`, `excused`, `unknown`, `joined`, `left`, `not_held`, `held`, `scheduled`, `approved`, `rejected`), `app/lib/core/services/sample_demo_data.dart` (recurring `seriesId` / `templateId` / `recurrencePattern` detail parity and distinct `invitedPeople`), and `app/lib/features/reports/oversight_screens.dart` (`ParticipationOversightScreen` placing KPI summary cards and PDF/XLSX/CSV export actions above filters for mobile visibility).
  - Added `app/test/unified_activities_oversight_test.dart` covering tailored report policies, searchable multi-select attendance, duplicate/approval add-attendee workflow, oversight tabs/exports at `375px` and `320px` (`2.0x` text scale), `PersonDetailScreen`, and `GroupMembershipRequestsScreen`.
  - **Visual Verification & Multi-Target Builds:**
    - Captured and visually inspected 7 new PNG screenshots in `docs/screenshots/`: `attendance_multiselect.png`, `add_attendee_modal.png`, `rehearsal_tailored_report.png`, `oversight_overview.png`, `oversight_matrix.png`, `person_timeline.png`, and `groups_requests.png` (fixing mobile `Draft` badge fallback and oversight first-screen KPI card placement identified during inspection).
    - Verified `grep -rn $'\u2192' app/lib` returns `0` matches.
    - Verified `cd app && flutter analyze && flutter test` -> exit code `0` (`No issues found!`, `All tests passed!` with `+18` passing assertions across all suites).
    - Verified `cd app && flutter build web --base-href=/app/` -> exit code `0` (`Built build/web`).
    - Verified `cd app && flutter build apk --debug` -> exit code `0` (`Built build/app/outputs/flutter-apk/app-debug.apk`).
    - Verified `cd app && flutter build ios --no-codesign` -> exit code `0` (`Built build/ios/iphoneos/Runner.app (50.3MB)`, manual codesigning required before device deploy).
- **Remaining External Blockers (Honest Status):**
  - Automated Chrome DevTools MCP browser attachment remained unavailable (`DevToolsActivePort` ENOENT on host); visual verification used real bundled font rendering (`Roboto`, `MaterialIcons`, `Lucide`) via Flutter widget rendering into `docs/screenshots/*.png`.
  - Live `firebase deploy`, real APNs/FCM device push delivery, `LIVEKIT_*` credentials, and `PAYMENT_WEBHOOK_SECRET` verification remain blocked by absent live project credentials and physical device tokens.


## 2026-11-15 - Spatial UI + Glassmorphism Redesign (All Clients)

- **Design system:** `design_tokens.dart` dark obsidian/slate Spatial palette; `cobalt_theme.dart` rebuilt dark theme; new `shared/widgets/spatial_widgets.dart` (`SpatialBackdropShell`, `SpatialGlassPanel`, `SpatialInnerTile`, `StatusBadgeIconTile`, `SpatialCircularGauge`, `SpatialPillBarChart`, `SpatialSideRail`, `SpatialBottomScopeBar`, `GlassmorphismBackdrop`, `GlassmorphismCard`, `glassInputDecoration`).
- **Navigation shell:** `app_router.dart` uses `LayoutBuilder`: `>= 840px` floating glass side rail + bottom branch dock; `< 840px` frosted `FloatingGlassNavBar`. Same 5 destinations.
- **Glassmorphism entry screens:** `SignInScreen`, `ChurchSetupScreen`, `AcceptInviteScreen`, `LandingScreen`, `SamplePreviewScreen`, `PlansFeaturesScreen`.
- **Consolidated dashboard:** `TodayScreen` now groups everything per topic in one card each (Pastoral Pulse & Quick Actions with radial gauge, Church Metrics Snapshot with pill bar chart, Urgent 48h Follow-Up, Tasks & Report Oversight, Upcoming Activities). Badged status icons are red (`#FF3B5C`) while work is pending and green once done (e.g. 48h call icon with count badge).
- **Hub screens restyled:** More, Care Queue, Finance, Reports, Participation Oversight, People, Activities, Groups, Messages.
- **Tests:** added `app/test/spatial_ui_test.dart` (red/green badge, consolidated Today cards, 1280px rail vs 412px bottom nav, 320px @ 2.0x text scale).
- **Visual check:** screenshots in `docs/screenshots/` (`glassmorphism_login_desktop.png`, `glassmorphism_landing_desktop.png`, `spatial_dashboard_desktop.png`, `spatial_dashboard_mobile.png`, `spatial_more_hub_desktop.png`, `spatial_care_queue_desktop.png`, `spatial_oversight_desktop.png`) were inspected. One fix came from that: more padding inside the gauge so the oversight percentage no longer overlaps the ring.
- **Verification:** `grep` for U+2192 in `app/lib` gives no matches. `flutter analyze` reports no issues. `flutter test` passes (+22). `flutter build web --base-href=/app/` succeeds. `flutter build ios --no-codesign` succeeds. `npm --prefix functions test` gives 19 pass, 0 fail. `flutter build apk --debug` failed at first because `android/app/src/main/AndroidManifest.xml` started with the stray text `ssmorp`. After removing it, the APK build succeeds.


## 2026-11-15 - Spatial Bento Polish, Centered Glassmorphism Login, Animations & Skeletons

- **Removed desktop top bars (`width >= 840`):** `TodayScreen`, `PeopleListScreen`, `ActivitiesListScreen`, `MessagesHubScreen`, and `MoreHubScreen` omit `AppBar` on desktop/web; `Log Out` is accessible in `SpatialSideRail` (`Key('rail-logout-btn')`) while mobile keeps the `AppBar` actions.
- **Centered Glassmorphism login (`SignInScreen`):** `/` renders the centered frosted `GlassmorphismCard` (`maxWidth: 920`) with `Set Up a Church`, `Accept Leader Invite`, `Try Test Account` (`PopupMenuButton<TestAccountSpec>`, 9 roles), and clean Sign-In/Register form; removed sample workspace routes (`/sample`, `/demo`, `/plans`).
- **Spatial Bento dashboard (`TodayScreen`):** Consolidated into one outer frosted Spatial window with even-sized rows (Row 1: `Urgent 48h Follow-Up` + `Church Metrics Snapshot`; Row 2: 3 `_CompactSpatialKpiCard`s; Row 3: 4 Red/Green `StatusBadgeIconTile`s; Right column: `Pastoral Pulse` dial + 4 quick action tiles + `Upcoming` card).
- **Animations & shimmer skeletons:** Added `SpatialAnimatedEntrance`, hover lift/glow on `SpatialGlassPanel`, animated `SpatialCircularGauge` and `_SinglePillColumn`, and `SpatialShimmerBox` / `SpatialDashboardSkeleton` / `SpatialListSkeleton` across loading states (`today_screens.dart`, `messages_screens.dart`, `people_screens.dart`, `care_screens.dart`).
- **Verification (after final edits):**
  - `grep -rn $'\u2192' app/lib`: `NO_ARROW_OK`
  - `flutter analyze`: `No issues found!`
  - `flutter test`: `23/23` passed (`+23: All tests passed!`)
  - `npm --prefix functions run build && npm --prefix functions test`: `19/19` passed (`fail 0`)
  - `flutter build web --base-href=/app/`: built `build/web`
  - `flutter build apk --debug`: built `build/app/outputs/flutter-apk/app-debug.apk`
  - `flutter build ios --no-codesign`: built `build/ios/iphoneos/Runner.app` (`50.5MB`)
