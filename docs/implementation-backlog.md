# Implementation Backlog (Phases 0–5)

> **Historical plan:** This backlog records work for an earlier Firebase/Data Connect implementation. Its completed checkboxes do not describe the active Neon runtime or guarantee that a feature is currently available. Use the [release runbook](release-runbook.md) and [integration checklist](environment-integration-checklist.md) for current deployment and feature status.

## Phase 0 — Establish Foundation
- [x] B001: Inspect workspace, Flutter/Dart/Firebase CLI/Java environment, verify official docs & package versions.
- [x] B002: Create design tokens (`design-tokens.json`, `design-tokens.md`), ADRs, permission matrix, metric dictionary, data model, backlog, progress log, environment checklist, and requirement traceability matrix.
- [x] B003: Initialize monorepo layout (`app/`, `dataconnect/`, `functions/`, `landing/`, `scripts/`), configure `firebase.json` + `.firebaserc` (`church-manager-e5ec1`), verify `firebase dataconnect:compile` and local emulator startup.

## Phase 1 — Core Vertical Workflows (P0)
- [x] B101: Author complete Firebase SQL Connect `schema.gql` files (`01_identity.gql`..`06_reliability_reports_p2.gql`) + supplementary PostgreSQL views/constraints/indexes (`dataconnect/migrations/001_supplementary_constraints_views.sql`).
- [x] B102: Author SQL Connect `client_operations.gql` and `server_operations.gql` (`dataconnect/connector/`); generate Dart SDK (`app/lib/generated/dataconnect/`) and Admin Node SDK (`functions/src/generated/dataconnect/`).
- [x] B103: Implement Cloud Functions v2 backend core (`tenancy.ts`, `authz.ts`, `leadership.ts`, `people.ts`, `care.ts`, `activities.ts`).
- [x] B104: Implement Cloud Functions v2 Finance Ledger (`domain/ledger_engine.ts`, `modules/finance.ts`) with exact integer minor units, balanced postings, separation of duties, idempotency, and inter-branch transfer elimination.
- [x] B105: Implement Cloud Functions v2 Church Metrics & Reports engine (`domain/metrics_calc.ts`, `modules/metrics.ts`, `modules/reports.ts`) matching `metric-dictionary.md` across `REP-01`–`REP-13`.
- [x] B106: Scaffold Flutter app (`app/`) with Cobalt Clarity theme, typography, spacing, `go_router` routes for landing, onboarding, core P0/P1 workflows, and P2 modules, Riverpod 3 providers, and Floating Glass Bottom Navigation (`Today`, `People`, `Activities`, `Messages`, `More` — 260 ms single icon bounce + reduced-motion/transparency fallbacks + keyboard hide). *(Gap: standalone `/recover` password-reset route not added.)*
- [x] B107: Implement shared UI component library & states (`skeletons.dart` with 150 ms delay & 5 s slow-load recovery, `common_widgets.dart`, `AccessibleBarChart` table toggle).
- [x] B108: Build Flutter feature screens (`landing`, `auth`, `today`, `people`, `care`, `activities`, `groups`, `messages`, `meetings`, `finance`, `reports`, `more_admin`, `modules`).
- [x] B109: Build public landing website (`landing/` + `landing_screens.dart`) with `Sample data` labelling and truthful `plans.html` pilot capacity info (`landing/app.js` syntax OK, HTTP 200 staged serving verified; live Chrome DevTools DOM check blocked).

## Phase 2 — Reliability Before Reliance (P0)
- [x] B201: Author Transactional Outbox worker (`functions/src/workers/outbox_worker.ts`), Tuesday schedule math (`domain/care_clock.ts`), and `onSchedule` exports (`scheduledOutboxWorker`, `scheduledTuesdayCareSweep`). *(Emulator worker sweep verified; Cloud Scheduler triggers & live FCM unverified.)*
- [x] B202: Implement Drift cross-platform offline database & sync outbox (`app/lib/core/offline/local_database.dart`) with tenant/user purge and cache clear preserving pending actions. *(In-memory test passes; Web `sqlite3.wasm` / `drift_worker.js` assets not bundled in `app/build/web`.)*
- [x] B203: Author Cloud Storage `storage.rules`, `functions/src/modules/storage_gateway.ts`, and PDF/XLSX/CSV report export generation (`functions/src/modules/reports.ts` with spreadsheet formula-injection sanitization). *(CSV export verified in emulator; Storage signed upload/download & PDF/XLSX binary inspection unverified at runtime.)*
- [x] B204: Implement CSV/XLSX member & finance import endpoint (`functions/src/modules/imports.ts`). *(CSV parser unit-tested; runtime import job execution unverified.)*
- [ ] B205: Execute full non-production `pg_dump`/`pg_restore` disaster recovery drill (`scripts/backup_restore_drill.sh` verified `001_supplementary_constraints_views.sql` line count, blocked locally by missing `pg_dump`/`pg_restore` CLI binaries & live Cloud SQL instance).

## Phase 3 — Communication & Operating Depth (P1)
- [x] B301: Implement persistent two-way direct/group chat, private announcement replies, and attachment hooks (`functions/src/modules/communications.ts`, `app/lib/features/messages/messages_screens.dart`).
- [x] B302: Implement Scoped Announcement Composer & Detail enforcing senior-pastor-only whole-church broadcasts, unique recipient deduplication across overlapping groups, and broadcast authorization checks (`domain/broadcast_policy.ts`, `communications.ts`, verified in unit & emulator tests).
- [ ] B303: Verify LiveKit meetings end-to-end (`functions/src/modules/meetings.ts`, `app/lib/features/meetings/meetings_screens.dart` implemented and cleanly gated; live token join & `livekitWebhook` signature verification blocked by unset `LIVEKIT_URL` / `LIVEKIT_API_KEY` / `LIVEKIT_API_SECRET`).
- [x] B304: Author P1 endpoints & screens (`care.ts`, `activities.ts`, `finance.ts`, `reports.ts`, `support_and_p2.ts`, `SettingsScreen`, `SupportAndGrantsScreen`). *(Live `paymentWebhook` settlement blocked by unset `PAYMENT_WEBHOOK_SECRET`; P1 UI flows unverified at runtime.)*

## Phase 4 — Optional Complete Modules (P2)
- [x] B401–B407: Author P2 optional module schema, backend handlers (`functions/src/modules/support_and_p2.ts`), and Flutter workspace UI (`app/lib/features/modules/optional_modules_screens.dart`) for child check-in, discipleship, welfare, assets, forms, sermon/media, live-service controls, and governed NL analytics. *(Module enablement verified in emulator; individual module runtime flows unverified, LiveKit recording blocked by credentials.)*

## Phase 5 — Verification & Handoff
- [x] B501: Author & run `functions/test/domain_engines.test.ts` (9/9 passed) and `functions/test/emulator_integration.js` (`auth,dataconnect,functions,storage` exited 0, `outbox.failed === 0`, `outboxSucceeded: 3`) after final backend edit.
- [x] B502: Author & run Flutter analyzer & tests (`flutter analyze` 0 issues, `flutter test` `+7: All tests passed!`) covering `widget_test.dart`, `floating_glass_nav_test.dart`, `offline_sync_test.dart`, and `states_and_responsive_test.dart`.
- [x] B503: Rebuild Flutter Web (`--base-href=/app/`), Android debug APK (`app-debug.apk`), and unsigned iOS (`Runner.app`, `--no-codesign`) after final Flutter edit (exit code 0). *(Chrome DOM audit blocked by unavailable `DevToolsActivePort`; Android/iOS live emulator/simulator run & signed release pending.)*
- [x] B504: Update operational docs (`requirements-traceability-matrix.md`, `implementation-backlog.md`, `progress-log.md`) and deliver truthful handoff report documenting verified results and external blockers.
