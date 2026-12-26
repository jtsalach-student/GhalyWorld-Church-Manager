# Architecture Decision Records (ADRs)

> **Current implementation note:** These records capture the original design proposal. The active runtime now uses Neon Auth, Neon PostgreSQL, and a Neon Function API; Firebase Hosting serves static assets only. Firebase Auth, Cloud Functions, Data Connect, Cloud SQL, and Firebase Storage decisions below are historical and are not deployment instructions. See [the release runbook](release-runbook.md) for the current stack.

## ADR-001: Cross-Platform Client Framework & State/Routing Stack
- **Status:** Accepted
- **Decision:** Build the authenticated Android, iOS, and Web client in **Flutter 3.47.9 / Dart 3.13.7** using **Riverpod 3.x** (`flutter_riverpod`) for state/dependency injection, **go_router 18.x** for typed/deep-linkable navigation with stateful shell routes (preserving scroll/filters/drafts per tab), and shared repository interfaces separating domain logic from Firebase/Drift/LiveKit adapters.
- **Rationale:** Matches the master requirement for single-codebase parity across Android, iOS, and Web without making administration web-only, while Riverpod 3's unified `Notifier`/`AsyncNotifier` + `Ref.mounted` eliminates disposal race conditions across async workflows.

## ADR-002: Relational Persistence via Firebase SQL Connect & Cloud SQL for PostgreSQL
- **Status:** Accepted (supersedes historical Supabase notes)
- **Decision:** Use **Firebase Authentication** + **Firebase SQL Connect** (`firebase_data_connect` 0.4.1) backed by **Cloud SQL for PostgreSQL** (and local **PGlite** via the Firebase Data Connect Emulator for dev/test). Do NOT use Supabase or Firestore.
- **Rationale:** Enforces strict relational integrity, multi-tenant foreign keys, exact decimal/minor-unit finance ledgers, `@transaction` atomicity, and PostgreSQL `@view` analytics.
- **Security Pattern:** Client-executable SQL Connect queries/mutations use `@auth(level: USER)` paired with `@redact` + `@check` against membership/role tables. Complex or sensitive workflows (onboarding tenant creation, 48-hour care assignment, leadership reassignment, broadcast authority checks, financial approval/posting/reconciliation, exports, LiveKit tokens, role revocation) execute through verified **Cloud Functions v2** endpoints that independently authenticate the caller, re-verify current PostgreSQL membership/role/scope, and execute `@auth(level: NO_ACCESS)` server-only operations via `firebase-admin/data-connect` inside atomic transactions.

## ADR-003: Transactional Outbox & Idempotent Background Workers
- **Status:** Accepted
- **Decision:** Every domain mutation that triggers notifications, reminders, scheduled broadcasts, report exports, or webhook reconciliation writes an `outbox_events` row inside the **same PostgreSQL transaction** as the domain mutation, keyed by a tenant-scoped `dedup_key`. Cloud Functions v2 scheduled workers (`onSchedule`) and HTTP task dispatchers lease pending outbox rows with `lease_until`, exponential backoff (`attempts`, `next_attempt_at`), and explicit state transitions (`pending`, `leased`, `completed`, `cancelled`, `failed_dead_letter`).
- **Rationale:** Firestore triggers do not fire on Cloud SQL PostgreSQL changes. A SQL-backed transactional outbox guarantees zero lost reminders/notifications and prevents duplicate sends across concurrent scheduler invocations.

## ADR-004: Local Offline Persistence & Sync Outbox (Mobile + Web)
- **Status:** Accepted
- **Decision:** Implement an application-managed local store and mutation outbox using **Drift (`drift` 2.35.4 + `drift_flutter` 0.3.1)** backed by SQLite on Android/iOS and WebAssembly SQLite (`sqlite3.wasm` + IndexedDB/OPFS via `drift/wasm.dart` on Web, with graceful fallback). Store user-scoped and tenant-scoped minimal assigned rosters, tasks, and pending actions, keyed by `user_uid` + `tenant_id` so logout/tenant switching isolates and clears unauthorized local data.
- **Rationale:** SQL Connect query caching does not provide durable offline mutations or web cache resilience across restarts. Drift gives consistent relational local persistence across Android, iOS, and Web, and preserves pending outbox operations when media cache is cleared.
- **Boundary:** Financial postings and role/leadership mutations remain online-required (or validated server-side with zero silent last-write-wins). Permitted offline actions (attendance marking, call/visit care outcomes, first-timer intake) carry `client_action_id`, `captured_at_utc`, `deadline_basis`, `expected_version`, and conflict status (`pending`, `syncing`, `synced`, `needs_review`, `failed`).

## ADR-005: Private File Storage & Authenticated Download Flows
- **Status:** Accepted
- **Decision:** Store receipts, voice messages, chat attachments, import CSV/XLSX files, generated PDF/XLSX/CSV report exports, and permitted meeting recordings in **Cloud Storage for Firebase** under strict tenant-scoped paths (`tenants/{tenantId}/...`), protected by Storage Security Rules plus server-signed/authorized upload/download mediation in Cloud Functions (`verifyFileAccess` / short-lived signed download or proxy stream after checking current PostgreSQL role/scope).
- **Rationale:** Prevents long-lived public URLs from acting as bearer tokens after a user loses a branch/finance/care role.

## ADR-006: In-App Voice/Video Meetings & Staged Live Services via LiveKit
- **Status:** Accepted
- **Decision:** Integrate `livekit_client` 2.13.2 in Flutter with a server-side Cloud Function (`issueMeetingToken`) that checks meeting invitation/branch/group membership before minting a short-lived room JWT (`livekit-server-sdk`), and a verified webhook endpoint (`handleLivekitWebhook`) that deduplicates room/participant join/leave events into `meeting_participant_intervals` for reconciled attendance duration. When LiveKit server credentials (`LIVEKIT_URL`, `LIVEKIT_API_KEY`, `LIVEKIT_API_SECRET`) are absent in local dev, expose a deterministic configuration-status gate (`configured: false` -> explicit non-mocked blocked state for live cloud rooms while keeping lobby UI, permissions, and server token/webhook unit/integration tests runnable).
- **Rationale:** Ensures zero fake "live call succeeded" stubs and accurate attendance reconciliation.

## ADR-007: Monetary Exactness & Ghana-First Multi-Currency Ledger
- **Status:** Accepted
- **Decision:** Store all money amounts as **exact 64-bit integer minor units (`amount_minor: Int64` / `BIGINT`)** paired with ISO 4217 currency code (`GHS` default for initial church template, `USD`, `GBP`, `EUR`, etc.) and explicit `fx_rate_numerator`/`fx_rate_denominator`/`rate_date` only when converting for multi-currency reporting. Never use floating-point numbers (`double`/`FLOAT`) for monetary math. Internally record balanced double-entry postings (`journal_entries` + `journal_postings`) behind simple `Income`, `Expense`, `Transfer` screens.
- **Rationale:** Guarantees exact opening/closing balances, zero rounding drift, idempotent retries (`idempotency_key`), reversal-based posted corrections, and proper elimination of internal branch transfers in whole-church consolidation.

## ADR-008: Public Landing Site & Indexable Web Strategy
- **Status:** Accepted
- **Decision:** Provide a lightweight, semantic, SEO-indexable public landing site in `landing/` (HTML5 + CSS sharing exact `docs/design-tokens.json` values + accessible vanilla JS interactive workflow demo) served at Firebase Hosting root (`/` and `/plans`), alongside matching in-app routes (`L01`, `L02`, `L03`) inside the Flutter app (`/app/...` or direct Flutter navigation) so all platforms and tests can exercise L01–L03 seamlessly.
- **Rationale:** Search engines and screen readers get instant semantic HTML without waiting for a heavy Flutter canvas bundle, while authenticated workflows live in Flutter.

## ADR-009: Governed Natural-Language Analytics (P2)
- **Status:** Accepted
- **Decision:** Implement governed NL analytics only over canonical server-side metric queries (`metric_dictionary`) with explicit scope filtering, returned period/denominator/data-as-of metadata, and supporting record links. Never allow LLM-generated arbitrary SQL execution or send private church records to an unconfigured external model provider; when an external LLM key is unconfigured, use a deterministic read-only intent router over approved metric queries and clearly report unsupported/ambiguous questions without inventing numbers.

## ADR-010: Timezones, Deadlines, and Ghanaian Localization
- **Status:** Accepted
- **Decision:** Store all instants in UTC (`TIMESTAMPTZ` / ISO-8601 UTC) and convert for display/scheduling using each branch's IANA timezone (default `Africa/Accra`, currency `GHS`, flexible Ghanaian `+233`/`0xx` and E.164 international phone normalization, names without forced Western first/last assumptions). Compute the 48-hour first-timer deadline strictly from `first_attended_at` (or service start instant when only service time is known) and persist `deadline_at` + `deadline_basis` immutably across edits, reassignments, and offline sync.
