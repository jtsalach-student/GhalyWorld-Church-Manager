# Permission Matrix & Tenancy Security Model

> **Scope note:** This is the intended capability model, not proof that every listed workflow is implemented. The active backend uses Neon Auth and the authorization code in `src/security.ts` and `src/api.ts`; several implementation paths named below refer to the retired Firebase design. Verify the current endpoint before treating a capability as enforced.

The intended policy for every protected capability is: (1) a valid Neon Auth identity, (2) an active `tenant_memberships` row for the target tenant, (3) role and authorized-branch checks for the requested resource, and (4) server-side enforcement on protected reads and mutations. The current backend implements these checks through `requireUser`, `requireTenantAccess`, and authorization helpers; inspect each route before relying on any capability listed below.

## 1. Canonical Roles (11 Roles)

1. `senior_pastor` — Organisation owner/overseer across all branches in their church.
2. `branch_pastor` — Pastor overseeing explicitly assigned branches and assigned care members (no automatic finance access).
3. `group_leader` — Appointed leader of one or more specific groups/ministries.
4. `co_leader` — Approved co-leader or time-bounded acting leader for an assigned group/duty (effectiveFrom / effectiveUntil enforced).
5. `church_admin` — Operational administrator for directory, templates, schedules, imports, and settings (no automatic confidential care notes, finance, role appointments, church-wide broadcasting, or support-grant approval).
6. `service_recorder` (plus time-bounded `acting_service_recorder_uid` replacement) — Coordinates assigned service reports, attendance, first-timers, permitted decisions, and service notes; sees financial-section status without restricted offering amounts unless separately appointed to finance.
7. `finance_officer` — Treasurer/finance operator for authorised accounts, income/expense/transfer, approvals (subject to two-person separation of duties), reconciliation, and financial reports; directory access is limited to minimal payee lookup (`id`, `fullName`, `primaryBranchId`).
8. `attendance_volunteer` — Authorised service/activity attendance & first-timer intake helper for assigned branch/activity rosters (no general directory, historical confidential decisions, pastoral notes, or finance access).
9. `sermon_publisher` — Sermon Publisher / Media Officer for uploading, publishing, updating, and unpublishing sermons and managing speaker/series/download permissions within their publishing scope (no ministry administration, care, or finance access).
10. `member` — Ordinary member with self-service profile, joined groups, RSVPs, permitted chats, invited meetings, published sermons, personal duties, and personal support tickets.
11. `platform_admin` — SaaS platform operator/support role (platform health, church provisioning, usage, and authorised support operations; NO blanket access to tenant member records, pastoral notes, finances, or private conversations without an explicit, Senior-Pastor-approved, scoped, time-limited, audited `platform_support_grants` record).

## 2. Scoped Appointments (Without Role Inflation)

- **Follow-up owner / shepherd:** Assigned care case access and permitted care fields only.
- **Duty owner / worker:** Access to view and update assigned duties (outcome/blockage); cannot assign duties to others.
- **Acting Service Recorder:** Temporary coverage for a named service/branch and appointment period.
- **Attendance section owner:** Assigned activity attendance section completion.
- **Finance section owner:** Requires explicit `senior_pastor` or `finance_officer` role; assignment alone does not expose finance.
- **Reviewing Pastor / Leader:** Review access for assigned reports and permitted sections.
- **Meeting host / moderator:** Controls and attendance for the authorised meeting only.
- **Optional-module operator:** Requires BOTH an enabled module in `enabled_modules` AND matching role/branch scope.

First-timer, returning visitor, chorister, donor, and parent/guardian are membership stages, group memberships, or relationships—not automatic administrative roles.

## 3. Capability Matrix (11 Roles)

Legend: `All` = whole church, `Branch` = assigned branch(es), `Group` = appointed group(s), `Roster` = assigned activity roster, `Payee` = minimal payee lookup (`id`, `fullName`), `Self` = own records only, `Grant` = Senior-Pastor-approved scoped & audited grant, `Denied` = server rejects (`403`).

| Capability | Senior Pastor | Branch Pastor | Group Leader | Co-Leader / Acting | Church Admin | Service Recorder | Finance Officer | Attendance Volunteer | Sermon Publisher | Member | Platform Admin |
|---|---|---|---|---|---|---|---|---|---|---|---|
| View consolidated church / branch metrics | All | Branch | Group | Acting group | Non-finance ops | Assigned status | Finance scope | Denied | Denied | Denied | Platform ops only |
| Manage branches | All | Branch config | Denied | Denied | All (operational) | Denied | Denied | Denied | Denied | Denied | Provisioning only |
| Appoint / remove / reassign roles | **All (Exclusive)** | Denied | Denied | Denied | Denied | Denied | Denied | Denied | Denied | Denied | Denied |
| People directory (view/search) | All | Branch + shepherded | Group members | Group members | All | Self | **Payee lookup only** | **Activity roster only** | Self | Self | Denied (unless Grant) |
| Duplicate review / CSV people import | All | Branch | Denied | Denied | All | Denied | Denied | Duplicate check only | Denied | Denied | Denied |
| Care queue & 48h calls/visits | All | Branch / Assigned | Assigned / Group | Assigned | Queue metadata only | Denied | Denied | Denied | Denied | Denied | Denied |
| Confidential pastoral notes & Decisions history | All (audited) | Branch / Assigned | Denied | Denied | **Denied** | Service capture only | **Denied** | **Denied** | **Denied** | Self only | **Denied** |
| Finance ledger, receipts, imports & `REP-09..13` | **All** | **Denied** (needs `finance_officer`) | **Denied** | **Denied** | **Denied** | Status only (no amounts) | **All / Branch** (two-person approval) | **Denied** | **Denied** | Own giving only | **Denied** |
| Service report coordination | All | Branch | Denied | Denied | Operational | Assigned | Finance section | Attendance section | Denied | Denied | Denied |
| Church-wide broadcast (`all_church`/`all_pastors`/`all_leaders`) | **YES (Exclusive)** | **Denied** | **Denied** | **Denied** | **Denied** | **Denied** | **Denied** | **Denied** | **Denied** | **Denied** | **Denied** |
| Branch / Group announcements | All | Assigned branch | Led group(s) | Acting group | Denied | Denied | Denied | Denied | Denied | Denied | Denied |
| Publish / manage sermons (`sermon_media`) | **All** | **Denied** | **Denied** | **Denied** | **Denied** | **Denied** | **Denied** | **Denied** | **All / Branch** | View/download only | **Denied** |
| Support tickets (list/detail) | All church | Self | Self | Self | Self | Self | Self | Self | Self | **Self only** | **Grant (`support_tickets_read`)** |
| Support access grants (approve/issue/revoke) | **YES (Exclusive)** | **Denied** | **Denied** | **Denied** | **Denied** | **Denied** | **Denied** | **Denied** | **Denied** | **Denied** | **Denied** |

## 4. Three Resolved Alignment Gaps

1. **People Directory (`functions/src/modules/people.ts` & `rbac_policy.ts`):** Replaced branch-only directory filtering with `resolvePeopleDirectoryMode(auth)` across `listPeople`, `getPersonDetail`, and `findDuplicateCandidates`: `group_leader`/`co_leader` receive only appointed group members; `attendance_volunteer` receives only assigned activity roster check-in fields; `finance_officer` receives only minimal payee lookup fields (`id`, `primaryBranchId`, `fullName`); `member`/`service_recorder`/`sermon_publisher` receive `self_only` (even when holding multiple non-directory roles).
2. **Support Tickets (`functions/src/modules/support_and_p2.ts`):** `listSupportTickets` and `GET /support/tickets/:ticketId` (`getSupportTicketDetail`) isolate ordinary users to their own tickets (`requesterUid === auth.uid`) and strip `platformSupportGrants` for non-Senior-Pastors; `platform_admin` requires an active `platformSupportGrant` with `support_tickets_read` and logs an `AuditEvent`.
3. **Support Grants (`functions/src/modules/support_and_p2.ts`):** Restricted `grantOrRevokeSupportAccess` strictly to `senior_pastor` (removing `church_admin`), enforced explicit `scopeType` (`tenant` or `branch`), `branchId`, `permittedActions`, `expiresAt` (1–72h), tenant-checked revocation, and audit logging on both grant and revoke.

## 5. Critical Enforcement Invariants

1. **Mixed-role branch isolation:** `assertRoleWithBranchAccess(auth, allowedRoles, branchId)` evaluates only roles matching `allowedRoles`—e.g. `branch_pastor` in Branch A + `finance_officer` in Branch B never grants finance access in Branch A.
2. **Effective-date & revocation enforcement:** `filterActiveRoles` rejects revoked (`revokedAt != null`), future-dated (`effectiveFrom > now`), and expired (`effectiveUntil <= now`) assignments.
3. **Zero privilege escalation via groups or broadcasts:** Selecting every group without `senior_pastor` is rejected server-side; `church_admin`, `branch_pastor`, `sermon_publisher`, and `finance_officer` cannot broadcast church-wide.
4. **Succession & separation of duties:** Last active `senior_pastor` cannot be removed without replacement; `requireTwoPersonFinanceApproval` prevents self-approval of financial entries.
5. **Single capability source:** Backend `computeCapabilities(auth)` returned from `getTenantContext` aligns 1:1 with Flutter `TenantContextModel.can(...)` and `test_accounts.dart`.


## 6. 48-Hour First-Timer Follow-Up Workflow & Privacy

- **Intake & Assignment:** `attendance_volunteer` and `service_recorder` (plus pastors, leaders, and admins) register first-timers; `senior_pastor` and `branch_pastor` assign one accountable follow-up owner (`assignCareCaseOwner`).
- **48-Hour Deadline Preservation:** Server computes `deadlineAt = firstAttendedAt + 48h` in the branch timezone and preserves `firstAttendedAt`, `originalCreatorUid`, `deadlineAt`, and `originalDueAt` across edits, reassignments, repeat visits, and offline replay.
- **Explicit Outcomes & Deduplication:** Call logging (`recordCallAttempt`) requires an explicit outcome (`attempted`, `no_answer`, `unreachable`, `reached`, `callback_requested`, `needs_support`, `wrong_number`) with `clientActionId` idempotency; `attempted`, `no_answer`, and `unreachable` log an attempt **without** closing the call task. Visit outcomes (`planned`, `completed`, `declined`, `unavailable`, `postponed`) are tracked separately in `visit_arrangements`.
- **Owner & Pastoral Note Isolation:** `group_leader` / `co_leader` follow-up owners access only their assigned cases (`ownerUid === auth.uid`) via `getCareQueue`, `getCareCaseDetail`, `recordCallAttempt`, and `planOrRecordVisit`. `church_admin` sees queue metadata only (`phoneE164` and `notes` stripped). Confidential pastoral notes (`care_notes_restricted`) remain strictly restricted to `senior_pastor` and `branch_pastor` within their authorised branch.
