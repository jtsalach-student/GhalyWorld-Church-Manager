# Church Metrics — Authoritative Metric Dictionary (v1.0)

All metrics are computed server-side from canonical PostgreSQL records within the caller's authorised tenant/branch/group/assignment scope. Clients NEVER fabricate missing values as `0`, compare partial periods to full periods without disclosure, or compute unweighted averages of branch percentages.

Every metric payload includes:
- `metricId`, `version`, `displayName`, `periodStart`, `periodEnd`, `branchTimezone`
- `scopeType` (`tenant` | `branch` | `group` | `assignee` | `self`), `scopeIds`
- `numerator`, `denominator` (null if inapplicable or zero-task case), `percentage` (null when `denominator == 0`), `displaySummary` (e.g. `"8 of 10 calls completed — 2 still due"` or `"No tasks due"`)
- `comparisonPeriod` (`prevStart`, `prevEnd`, `isPartialPeriod`, `partialDisclosure`)
- `dataAsOfUtc`, `completenessStatus` (`complete` | `incomplete`), `incompleteReasons`
- `drilldownRoute` (authorised route preserving current period and scope)

---

## 1. Work Completed on Time (`work_completed_on_time`)
- **Formula:** `eligible_completed_by_due_at / eligible_tasks_due_in_period`
- **Eligible tasks:** Care tasks, service duties, and scheduled follow-ups whose `due_at` falls in `[periodStart, periodEnd]` and status is not `cancelled` or `voided`.
- **On-time rule:** `completed_at <= original_due_at` (reassignment never shifts `original_due_at`).
- **Separate disclosures:** `completed_late_count`, `still_due_count`, `overdue_count`, `cancelled_count`, `blocked_count`, `unassigned_count`.
- **Zero denominator:** Display `"No tasks due"` (`percentage: null`), never `0%` or `100%`.

## 2. Contact Success (`contact_success`)
- **Formula:** `successful_contact_count` and `cases_reached_count / cases_attempted_or_due`
- **Rules:**
  - `contact_attempts` (dialler taps or `no_answer`/`unreachable` logs) are tracked separately from `successful_contacts` (`reached`, `callback_scheduled_with_contact`, `needs_support_spoken`).
  - A dialler tap without a saved call outcome does NOT increment attempts or success.

## 3. People Brought (`people_brought`)
- **Formula:** `COUNT(DISTINCT invitee_person_id)` where `attribution_role = 'primary_inviter'`, `inviter_person_id = leader_person_id`, and `invitee_person` has `>= 1` verified `attendance_entry` (`status = 'present'`) in `[periodStart, periodEnd]`.
- **Rules:**
  - Shared collaborators are tracked in `collaborators` without inflating church-wide unique brought totals (`primary_inviter` is single per visitor/outreach intake).
  - `invitations_sent_without_attendance` is reported separately.

## 4. 48-Hour First-Timer Follow-Up (`first_timer_48h_compliance`)
- **Formula:** `first_timer_cases_contacted_within_48h / first_timer_cases_with_deadline_in_period`
- **Clock start:** `first_attended_at` (or linked Sunday/activity `starts_at` when arrival time wasn't separately captured; stored in `deadline_basis`).
- **Deadline:** `first_attended_at + INTERVAL '48 hours'` (immutable UTC instant; displayed in branch timezone).
- **Separate disclosures:**
  - `calls_within_48h` vs `visits_completed_within_48h`
  - `approved_visit_exceptions` (declined / unavailable / postponed with reason)
  - `unassigned_cases`, `approaching_deadline_cases`, `overdue_cases`, `late_offline_sync_overdue_cases`.

## 5. Returning Visitors (`visitor_return_rate`)
- **Formula:** `cohort_persons_with_subsequent_present_attendance_within_window / cohort_first_timers`
- **Window:** Default `28 days` (4 Sundays) from `first_attended_at` (configurable `14`/`28`/`56`).
- **Rules:**
  - If `now < cohort_end_date + window_days`, flag `isObservationWindowIncomplete: true` and disclose `"Window still open for X visitors"`.

## 6. Unique Attendance (`unique_attendance`)
- **Formula:** `COUNT(DISTINCT person_id)` with `attendance_status = 'present'` across selected activities in `[periodStart, periodEnd]`.
- **Rules:**
  - Anonymous headcounts (`anonymous_headcount` from Sunday/activity reports) are returned as a **separate** field (`anonymous_headcount_total`), NEVER merged into identified unique member counts without explicit disclosure.

## 7. Meeting Attendances (`meeting_attendances_total`)
- **Formula:** `COUNT(attendance_entry_id)` where `attendance_status = 'present'`.
- **Label rule:** Always labelled `"Meeting attendances (total events)"`, never `"Unique members"`.

## 8. Absence (`confirmed_absence`)
- **Formula:** `COUNT(attendance_entry_id)` where `attendance_status IN ('absent', 'excused')` AND `activity_instance.attendance_finalized_at IS NOT NULL`.
- **Protection:** Unrecorded (`unknown`) entries and unsubmitted activity rosters NEVER increment absence counts. They increment `unknown_or_unsubmitted_count`.

## 9. Membership Growth (`membership_growth`)
- **Formula:** `confirmed_additions - confirmed_departures` over `opening_membership_base` at `periodStart`.
- **Additions:** New confirmed members (`status_transition -> 'member'`/`'active'`).
- **Departures:** Confirmed departures (`'departed'`/`'inactive_confirmed'`).
- **Excluded from growth numerator/denominator (shown separately):** `branch_transfers_in`, `branch_transfers_out`, `relocated`, `temporarily_away`. A branch transfer changes branch headcount without changing whole-church headcount.

## 10. Whole-Church Completion (`whole_church_completion`)
- **Formula:** `SUM(branch_eligible_completed_on_time) / SUM(branch_eligible_tasks_due)` across all branches in the tenant.
- **Protection:** Explicitly forbidden from averaging branch percentages (`AVG(branch_pct)`).

## 11. Financial Movement & Balances (`finance_summary`)
- **Formula:** `closing_balance_minor = opening_balance_minor + external_income_minor - external_expense_minor + net_transfers_for_single_account`
- **Currency rule:** Grouped strictly by `currency` (`GHS` default). Never sum `GHS` and `USD` raw minor units; optional converted summary requires explicit `reporting_currency`, `fx_rate`, `rate_date`, and `conversion_policy`.
- **Disclosure:** `draft_pending_approval_minor` shown separately from `posted_minor` and `reconciled_minor`.

## 12. Consolidated Finances (`consolidated_finances`)
- **Formula:** Sum external income, external expense, and account balances across all branches, **eliminating** matched `internal_branch_transfer` journal entries (`is_inter_branch_transfer = true`).
- **Disclosure:** Any unmatched pending inter-branch transfer is flagged in `reconciliation_warnings`.

## 13. Data Completeness (`data_completeness`)
- **Inputs tracked per period & branch:**
  - `activities_missing_finalized_attendance`
  - `sunday_services_missing_report_sections` (attendance, offering, first-timers, decisions)
  - `branches_missing_weekly_submission`
  - `pending_offline_sync_conflicts`
  - `unreconciled_finance_periods`
  - `unassigned_care_cases`
- **Rule:** Exposed prominently alongside every Church Metrics card and every report header/export footer.
