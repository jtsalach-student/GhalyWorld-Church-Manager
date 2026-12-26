# GhalyWorld Church Manager — Security, Retention & Backup Runbook

> **Deprecated operational plan:** The procedures below target the retired Firebase/Cloud SQL architecture and must not be used for production operations. The active stack uses Neon Auth, Neon PostgreSQL, and a Neon Function API. See [the release runbook](release-runbook.md) and [the current integration checklist](environment-integration-checklist.md); production backup/restore still requires a verified Neon-specific drill.

> Updated: 2026-11-15  
> Scope: Firebase Authentication, Cloud Functions v2 API, Firebase SQL Connect (`cloudsql`), Cloud Storage, LiveKit Webhooks, Payment Webhooks, and Drift Local Offline Storage.

---

## 1. Security Architecture & Access Controls

### 1.1 Identity & Tenant Isolation (`TST-01`)
- Every protected endpoint verifies the Firebase ID Token via `getFirebaseAuth().verifyIdToken(token, true)` (`functions/src/middleware/authz.ts`), checking token revocation.
- `tenantId` is resolved per request and cross-checked against active `OrganisationMembership` + non-revoked/non-expired `ScopedRoleAssignment` records in Cloud SQL PostgreSQL (`church_manager`), or an active time-limited `PlatformSupportGrant`.
- Branch-scoped leaders (`branch_pastor`, `group_leader`, `co_leader`, `attendance_volunteer`) pass `assertBranchAccess(auth, branchId)` using canonical UUID comparison (`sameUuid`).
- Single-role `member` users are restricted in `listPeople` to reading their own `personId` record unless explicitly promoted.

### 1.2 Sensitive Domain Controls
- **Confidential Pastoral Notes (`CareNoteRestricted`):** Read and write access is restricted strictly to `senior_pastor` and `branch_pastor` within the target person's authorized branch (`functions/src/modules/care.ts`). Church admins, finance officers, group leaders, and attendance volunteers receive `403`.
- **Two-Person Finance Control (`TST-09`):** `validateStatusTransition` (`functions/src/domain/ledger_engine.ts`) blocks self-approval/self-posting (`actorUid === createdByUid`) whenever tenant `requireTwoPersonFinanceApproval` is enabled, and forbids deleting or mutating posted `JournalEntry` rows (`reverseJournalEntry` creates an offsetting reversal entry instead).
- **Scoped Broadcasts (`TST-06`, `TST-07`):** Only `senior_pastor` (or `isTenantOwner`) may send `all_church`, `all_pastors`, or `all_leaders` broadcasts. Scheduled broadcasts re-check live sender authority inside `workers/outbox_worker.ts` before dispatch.
- **Role Revocation & Offline Wipe (`TST-12`):** When a workspace returns `403` during session refresh or a user signs out, `AppLocalDatabase.purgeTenantWorkspaceOnRevocation` wipes tenant-scoped `cached_snapshots`, `local_outbox`, and `local_drafts`.

### 1.3 Storage Rules (`storage.rules`)
- Direct unauthenticated Cloud Storage access is denied.
- Authorized uploads/downloads use short-lived signed URLs issued via `POST /storage/url` (`functions/src/modules/storage_gateway.ts`) scoped to `tenants/{tenantId}/...`.

### 1.4 Webhook Verification
- **LiveKit (`livekitWebhook`):** Validates HMAC/JWT signature via `WebhookReceiver` using `LIVEKIT_API_KEY` + `LIVEKIT_API_SECRET`. Rejects requests cleanly with `503 LIVEKIT_NOT_CONFIGURED` when credentials are absent.
- **Paystack / Ghana MoMo (`paymentWebhook`):** Verifies `x-paystack-signature` (or `x-payment-signature`) HMAC-SHA512 / SHA256 against `PAYMENT_WEBHOOK_SECRET`, posting idempotent journal entries only for verified settlement events.

---

## 2. Data Retention & Export Policy

| Data Domain | Retention Posture | Governance Mechanism |
|---|---|---|
| `AuditEvent` & `JournalEntry` / `JournalLine` | Immutable / Retained for statutory church audit | Append-only PostgreSQL rows; corrections via `reversal` entries only |
| `CareNoteRestricted` | Retained while member/visitor record active; restricted visibility | Encrypted in Cloud SQL; visible only to authorized pastors |
| `ExportJob` outputs & attachments (`tenants/{tenantId}/exports/`) | Time-bounded signed URLs | Generated on demand via CSV/XLSX/PDF exporter |
| `NotificationOutbox` & sent logs | Operational retention | Failed invalid FCM tokens pruned immediately during dispatch sweep |
| Local Drift SQLite (`cached_snapshots`) | User-clearable without data loss | Settings -> Clear Cached Data runs `clearCachedDataPreservingOutbox` preserving unsynced offline mutations |

---

## 3. Cloud SQL & Backup / Restore Procedure

### 3.1 Local Verification Drill (`scripts/backup_restore_drill.sh`)
Run before schema migrations or releases:
```bash
chmod +x scripts/backup_restore_drill.sh
./scripts/backup_restore_drill.sh
```
On machines with PostgreSQL client tools (`pg_dump`/`pg_restore`), the drill validates `dataconnect/migrations/001_supplementary_constraints_views.sql` against a throwaway local database; when local Postgres client binaries are absent, it verifies migration syntax presence and prints Cloud SQL commands.

### 3.2 Production Cloud SQL Backup & Restore Drill
Before deploying breaking changes or quarterly DR drills:
1. Export production Cloud SQL snapshot:
   ```bash
   gcloud sql export sql <CLOUDSQL_INSTANCE> \
     gs://<BACKUP_BUCKET>/church-manager-$(date +%F).sql.gz \
     --database=church_manager \
     --project=church-manager-e5ec1
   ```
2. Restore into an isolated verification Cloud SQL instance:
   ```bash
   gcloud sql import sql <DRILL_INSTANCE> \
     gs://<BACKUP_BUCKET>/church-manager-$(date +%F).sql.gz \
     --database=church_manager_drill \
     --project=church-manager-e5ec1
   ```
3. Verify row counts on `tenant`, `journal_entry`, `journal_line` (double-entry balance zero check), `care_case`, and `person` before tearing down the drill instance.
