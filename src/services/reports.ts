import type { Pool } from "pg";

const REPORT_TITLES: Record<string, string> = {
  "REP-01": "Attendance Summary & Trend",
  "REP-02": "First-Timer Follow-Up Compliance",
  "REP-03": "Shepherding & Visit Completion",
  "REP-04": "Confirmed Absence & At-Risk Members",
  "REP-05": "Membership Directory & Movement",
  "REP-07": "Group Health & Roster Integrity",
  "REP-08": "Leader & Worker Completion Leaderboard",
  "REP-09": "Income Statement / Receipts & Payments",
  "REP-12": "Branch Financial Comparison",
  "REP-13": "Weekly / Monthly Executive Leadership Pack",
};

export class UnsupportedReportError extends Error {
  constructor(message: string) {
    super(message);
    this.name = "UnsupportedReportError";
  }
}

export interface ReportPeriod {
  fromDate: string;
  toDate: string;
}

export interface ChurchReport {
  reportKey: string;
  title: string;
  columns: string[];
  rows: string[][];
  metrics: [];
  summaryHeadline: string;
  completenessStatus: "complete";
  incompleteReasons: string[];
  periodStart: string;
  periodEnd: string;
}

export async function buildChurchReport(
  pool: Pool,
  tenantId: string,
  branchIds: string[],
  reportKey: string,
  period: ReportPeriod
): Promise<ChurchReport> {
  const title = REPORT_TITLES[reportKey];
  if (!title) {
    if (["REP-06", "REP-10", "REP-11"].includes(reportKey)) {
      throw new UnsupportedReportError("This report depends on data the current system does not yet collect.");
    }
    throw new UnsupportedReportError("This report key is not supported.");
  }

  const params = [tenantId, branchIds, period.fromDate, period.toDate];
  let columns: string[];
  let records: Record<string, unknown>[];
  switch (reportKey) {
    case "REP-01":
      columns = ["Service Date", "Activity", "Present", "Absent", "Excused", "Recorded"];
      ({ rows: records } = await pool.query(
        `SELECT a.service_date_local AS service_date, a.title,
                COUNT(ar.id) FILTER (WHERE ar.status = 'present')::int AS present,
                COUNT(ar.id) FILTER (WHERE ar.status = 'absent')::int AS absent,
                COUNT(ar.id) FILTER (WHERE ar.status = 'excused')::int AS excused,
                COUNT(ar.id)::int AS recorded
         FROM activities a
         LEFT JOIN attendance_records ar ON ar.activity_id = a.id AND ar.tenant_id = a.tenant_id
         WHERE a.tenant_id = $1 AND a.branch_id = ANY($2::uuid[])
           AND a.service_date_local BETWEEN $3 AND $4
         GROUP BY a.id ORDER BY a.service_date_local DESC, a.title`,
        params
      ));
      break;
    case "REP-02":
      columns = ["Follow-Up Bucket", "Status", "Cases", "Overdue"];
      ({ rows: records } = await pool.query(
        `SELECT bucket, status, COUNT(*)::int AS cases,
                COUNT(*) FILTER (WHERE deadline_at < NOW() AND status = 'open')::int AS overdue
         FROM care_cases
         WHERE tenant_id = $1 AND branch_id = ANY($2::uuid[])
           AND bucket = 'first_timer_48h'
           AND created_at::date BETWEEN $3::date AND $4::date
         GROUP BY bucket, status ORDER BY bucket, status`,
        params
      ));
      break;
    case "REP-03":
      columns = ["Branch", "Interaction Type", "Interactions"];
      ({ rows: records } = await pool.query(
        `SELECT COALESCE(b.name, 'Unassigned') AS branch,
                n.interaction_type, COUNT(*)::int AS interactions
         FROM care_notes n
         LEFT JOIN care_cases cc ON cc.id = n.care_case_id AND cc.tenant_id = n.tenant_id
         LEFT JOIN branches b ON b.id = COALESCE(cc.branch_id, (
           SELECT p.primary_branch_id FROM people p WHERE p.id = n.person_id AND p.tenant_id = n.tenant_id
         ))
         WHERE n.tenant_id = $1 AND b.id = ANY($2::uuid[])
           AND n.created_at::date BETWEEN $3::date AND $4::date
         GROUP BY b.name, n.interaction_type ORDER BY b.name, n.interaction_type`,
        params
      ));
      break;
    case "REP-04":
      columns = ["Branch", "At-Risk Category", "Status", "People"];
      ({ rows: records } = await pool.query(
        `SELECT COALESCE(b.name, 'Unassigned') AS branch, cc.bucket, cc.status,
                COUNT(DISTINCT cc.person_id)::int AS people
         FROM care_cases cc
         LEFT JOIN branches b ON b.id = cc.branch_id
         WHERE cc.tenant_id = $1 AND cc.branch_id = ANY($2::uuid[])
           AND cc.bucket IN ('three_service_absences', 'confirmed_absence')
           AND cc.created_at::date BETWEEN $3::date AND $4::date
         GROUP BY b.name, cc.bucket, cc.status ORDER BY b.name, cc.bucket, cc.status`,
        params
      ));
      break;
    case "REP-05":
      columns = ["Membership Stage", "Participation Status", "People"];
      ({ rows: records } = await pool.query(
        `SELECT membership_stage, participation_status, COUNT(*)::int AS people
         FROM people
         WHERE tenant_id = $1 AND primary_branch_id = ANY($2::uuid[])
           AND created_at::date BETWEEN $3::date AND $4::date
         GROUP BY membership_stage, participation_status
         ORDER BY membership_stage, participation_status`,
        params
      ));
      break;
    case "REP-07":
      columns = ["Group", "Branch", "Status", "Active Members"];
      ({ rows: records } = await pool.query(
        `SELECT g.name AS group_name, COALESCE(b.name, 'Unassigned') AS branch, g.status,
                COUNT(gm.person_id)::int AS active_members
         FROM groups g
         LEFT JOIN branches b ON b.id = g.branch_id
         LEFT JOIN group_memberships gm ON gm.group_id = g.id AND gm.tenant_id = g.tenant_id AND gm.left_at IS NULL
         WHERE g.tenant_id = $1 AND g.branch_id = ANY($2::uuid[])
           AND g.created_at::date BETWEEN $3::date AND $4::date
         GROUP BY g.id, b.name ORDER BY g.name`,
        params
      ));
      break;
    case "REP-08":
      columns = ["Role", "Completed Items", "Total Items", "Completion %"];
      ({ rows: records } = await pool.query(
        `SELECT rtc.role_code,
                COUNT(*) FILTER (WHERE rtc.completed)::int AS completed,
                COUNT(*)::int AS total,
                COALESCE(ROUND(100.0 * COUNT(*) FILTER (WHERE rtc.completed) / NULLIF(COUNT(*), 0), 1), 0) AS completion_percent
         FROM role_todo_completions rtc
         WHERE rtc.tenant_id = $1 AND rtc.period_key BETWEEN $3 AND $4
           AND EXISTS (
             SELECT 1 FROM tenant_memberships tm
             WHERE tm.tenant_id = rtc.tenant_id AND tm.user_uid = rtc.user_uid
               AND tm.authorized_branch_ids ?| ARRAY(SELECT jsonb_array_elements_text($2::jsonb))
           )
         GROUP BY rtc.role_code ORDER BY completion_percent DESC, rtc.role_code`,
        [tenantId, JSON.stringify(branchIds), period.fromDate, period.toDate]
      ));
      break;
    case "REP-09":
      columns = ["Currency", "Entry Type", "Transactions", "Amount (minor units)"];
      ({ rows: records } = await pool.query(
        `SELECT currency, entry_kind, COUNT(*)::int AS transactions,
                SUM(amount_minor)::text AS amount_minor
         FROM finance_entries
         WHERE tenant_id = $1 AND branch_id = ANY($2::uuid[])
           AND transaction_date BETWEEN $3 AND $4 AND status = 'posted'
         GROUP BY currency, entry_kind ORDER BY currency, entry_kind`,
        params
      ));
      break;
    case "REP-12":
      columns = ["Branch", "Currency", "Entry Type", "Transactions", "Amount (minor units)"];
      ({ rows: records } = await pool.query(
        `SELECT b.name AS branch, fe.currency, fe.entry_kind, COUNT(*)::int AS transactions,
                SUM(fe.amount_minor)::text AS amount_minor
         FROM finance_entries fe
         JOIN branches b ON b.id = fe.branch_id AND b.tenant_id = fe.tenant_id
         WHERE fe.tenant_id = $1 AND fe.branch_id = ANY($2::uuid[])
           AND fe.transaction_date BETWEEN $3 AND $4 AND fe.status = 'posted'
         GROUP BY b.name, fe.currency, fe.entry_kind ORDER BY b.name, fe.currency, fe.entry_kind`,
        params
      ));
      break;
    case "REP-13":
      columns = ["Metric", "Value"];
      ({ rows: records } = await pool.query(
        `SELECT 'People' AS metric, COUNT(*)::text AS value
         FROM people WHERE tenant_id = $1 AND primary_branch_id = ANY($2::uuid[])
         UNION ALL
         SELECT 'Activities' AS metric, COUNT(*)::text AS value
         FROM activities WHERE tenant_id = $1 AND branch_id = ANY($2::uuid[]) AND service_date_local BETWEEN $3 AND $4
         UNION ALL
         SELECT 'Care cases opened' AS metric, COUNT(*)::text AS value
         FROM care_cases WHERE tenant_id = $1 AND branch_id = ANY($2::uuid[]) AND created_at::date BETWEEN $3::date AND $4::date
         UNION ALL
         SELECT 'Finance entries' AS metric, COUNT(*)::text AS value
         FROM finance_entries WHERE tenant_id = $1 AND branch_id = ANY($2::uuid[]) AND transaction_date BETWEEN $3 AND $4 AND status = 'posted'`,
        params
      ));
      break;
    default:
      throw new UnsupportedReportError("This report key is not supported.");
  }

  const rows = records.map((record) => Object.values(record).map((value) => value == null ? "" : String(value)));
  return {
    reportKey,
    title,
    columns,
    rows,
    metrics: [],
    summaryHeadline: rows.length ? `${rows.length} reporting row(s) for ${period.fromDate} to ${period.toDate}.` : `No matching records for ${period.fromDate} to ${period.toDate}.`,
    completenessStatus: "complete",
    incompleteReasons: [],
    periodStart: period.fromDate,
    periodEnd: period.toDate,
  };
}

export function reportToCsv(report: ChurchReport): string {
  const escape = (value: string) => {
    const safeValue = /^[\u0000-\u0020]*[=+\-@]/.test(value) ? `'${value}` : value;
    return `"${safeValue.replaceAll('"', '""')}"`;
  };
  return [report.columns, ...report.rows].map((row) => row.map(escape).join(",")).join("\r\n");
}
