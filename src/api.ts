import { Hono } from "hono";
import { cors } from "hono/cors";
import { createHash, randomUUID } from "node:crypto";
import { SignJWT, jwtVerify } from "jose";
import { getPool } from "./db/pool.js";
import {
  ALL_VALID_ROLES,
  generateSecureInviteToken,
  hasAnyRole,
  hasBranchScopeAccess,
  hashInviteToken,
  isPlatformAdminUser,
  isSeniorPastorOrOwner,
  MembershipAuthContext,
  normalizeAuthorizedBranchIds,
  normalizeMembershipRoles,
  resolveAllowedOrigin,
  resolveEffectiveBranchIds,
  ROLE_GROUPS,
  validatePasswordPolicy,
} from "./security.js";
import { AuthenticatedUser, signInWithNeonAuth, signUpWithNeonAuth, verifyBearerUser } from "./services/auth.js";
import { sealTenantActivitiesQuery } from "./services/realtime.js";
import { checkPersistentRateLimit } from "./services/rate_limit.js";
import {
  initializePaystackTransaction,
  resolveCheckoutPlan,
  verifyPaystackTransaction,
  verifyPaystackWebhookSignature,
} from "./services/payments.js";
import {
  buildChurchReport,
  reportToCsv,
  UnsupportedReportError,
} from "./services/reports.js";
import type { ChurchReport, ReportPeriod } from "./services/reports.js";
import {
  checkStorageBucket,
  createPresignedDownloadUrl,
  createPresignedUploadUrl,
  validateAndBuildStorageKey,
} from "./services/storage.js";

const app = new Hono();

app.use(
  "*",
  cors({
    origin: (origin) => resolveAllowedOrigin(origin) ?? "",
    allowMethods: ["GET", "POST", "PATCH", "PUT", "DELETE", "OPTIONS"],
    allowHeaders: ["Content-Type", "Authorization", "X-Tenant-Id", "X-Idempotency-Key"],
    maxAge: 3600,
  })
);

function errorJson(c: { json: (body: unknown, status?: number) => Response }, status: number, code: string, message: string) {
  return c.json({ error: { code, message } }, status as never);
}

function getClientIp(c: { req: { header: (name: string) => string | undefined } }): string {
  const fwd = c.req.header("x-forwarded-for");
  if (fwd) return fwd.split(",")[0]?.trim() || "unknown";
  return c.req.header("x-real-ip")?.trim() || "unknown";
}

async function requireUser(c: { req: { header: (name: string) => string | undefined } }): Promise<AuthenticatedUser | null> {
  return verifyBearerUser(c.req.header("authorization"));
}

interface TenantAccess {
  tenantId: string;
  membership: Record<string, unknown>;
  authCtx: MembershipAuthContext;
}

async function requireTenantAccess(
  c: { req: { header: (name: string) => string | undefined } },
  user: AuthenticatedUser
): Promise<TenantAccess | null> {
  const tenantId = c.req.header("x-tenant-id")?.trim();
  if (!tenantId || !UUID_REGEX.test(tenantId)) return null;
  const pool = getPool();
  const { rows } = await pool.query(
    `SELECT * FROM tenant_memberships WHERE tenant_id = $1 AND user_uid = $2 LIMIT 1`,
    [tenantId, user.uid]
  );
  if (rows.length === 0) return null;
  const membership = rows[0] as Record<string, unknown>;
  const isTenantOwner = Boolean(membership.is_tenant_owner);
  const roles = normalizeMembershipRoles(membership.roles, isTenantOwner);
  const authorizedBranchIds = normalizeAuthorizedBranchIds(membership.authorized_branch_ids);
  return {
    tenantId,
    membership,
    authCtx: {
      userUid: user.uid,
      email: user.email,
      isTenantOwner,
      roles,
      authorizedBranchIds,
    },
  };
}

function enforceRole(
  c: { json: (body: unknown, status?: number) => Response },
  access: TenantAccess,
  allowedRoles: readonly string[],
  message = "You do not have permission to perform this action."
): Response | null {
  if (!hasAnyRole(access.authCtx, allowedRoles)) {
    return errorJson(c, 403, "FORBIDDEN_ROLE", message);
  }
  return null;
}

function enforceBranchAccess(
  c: { json: (body: unknown, status?: number) => Response },
  access: TenantAccess,
  branchId: string | null | undefined
): Response | null {
  if (branchId && !hasBranchScopeAccess(access.authCtx, branchId)) {
    return errorJson(c, 403, "FORBIDDEN_BRANCH", "You do not have access to this branch.");
  }
  return null;
}

const ALL_CAPABILITIES: Record<string, boolean> = {
  isSeniorPastor: true,
  canViewChurchWide: true,
  canManageBranches: true,
  canAppointLeaders: true,
  canManageRolesAndHandover: true,
  canConfigureChurchDefaults: true,
  canManageSupportGrants: true,
  canViewSupportGrants: true,
  canViewPeopleDirectory: true,
  canManagePeopleDirectory: true,
  canImportDuplicates: true,
  canRegisterFirstTimer: true,
  canViewCareQueue: true,
  canViewConfidentialCareNotes: true,
  canAccessRestrictedCareNotes: true,
  canViewDecisionsHistory: true,
  canManageActivities: true,
  canTakeAttendance: true,
  canManageGroups: true,
  canCoordinateServiceReport: true,
  canViewServiceReportFinanceStatus: true,
  canViewOversight: true,
  canViewOperationalReports: true,
  canExportReports: true,
  canAccessFinance: true,
  canWriteFinance: true,
  canApproveFinance: true,
  financeView: true,
  financeWrite: true,
  financeApprove: true,
  canBroadcastAllChurch: true,
  canBroadcastBranch: true,
  canBroadcastGroup: true,
  broadcastSend: true,
  canPublishSermons: true,
  canViewSermons: true,
  activityManage: true,
  groupManage: true,
  careView: true,
  oversightView: true,
};

const ROLE_CAPABILITIES: Record<string, string[]> = {
  branch_pastor: [
    "canViewBranches",
    "canViewPeopleDirectory",
    "canManagePeopleDirectory",
    "canRegisterFirstTimer",
    "canViewCareQueue",
    "canViewConfidentialCareNotes",
    "canViewDecisionsHistory",
    "canManageActivities",
    "canTakeAttendance",
    "canManageGroups",
    "canCoordinateServiceReport",
    "canViewServiceReportFinanceStatus",
    "canViewOversight",
    "canViewOperationalReports",
    "canExportReports",
    "canBroadcastBranch",
    "canBroadcastGroup",
    "canViewSermons",
  ],
  sunday_school_pastor: [
    "canViewPeopleDirectory",
    "canRegisterFirstTimer",
    "canViewCareQueue",
    "canManageActivities",
    "canTakeAttendance",
    "canManageGroups",
    "canCoordinateServiceReport",
    "canViewOperationalReports",
    "canBroadcastBranch",
    "canBroadcastGroup",
    "canViewSermons",
  ],
  church_admin: [
    "canViewBranches",
    "canViewPeopleDirectory",
    "canManagePeopleDirectory",
    "canImportDuplicates",
    "canRegisterFirstTimer",
    "canManageActivities",
    "canManageGroups",
    "canViewOperationalReports",
    "canExportReports",
    "canBroadcastBranch",
    "canViewSermons",
  ],
  group_leader: [
    "canViewPeopleDirectory",
    "canRegisterFirstTimer",
    "canViewCareQueue",
    "canManageActivities",
    "canTakeAttendance",
    "canManageGroups",
    "canBroadcastGroup",
    "canViewSermons",
  ],
  co_leader: [
    "canViewPeopleDirectory",
    "canRegisterFirstTimer",
    "canViewCareQueue",
    "canManageActivities",
    "canTakeAttendance",
    "canManageGroups",
    "canBroadcastGroup",
    "canViewSermons",
  ],
  service_recorder: [
    "canCoordinateServiceReport",
    "canTakeAttendance",
    "canRegisterFirstTimer",
    "canViewPeopleDirectory",
    "canViewSermons",
  ],
  attendance_volunteer: [
    "canTakeAttendance",
    "canRegisterFirstTimer",
    "canViewPeopleDirectory",
    "canViewSermons",
  ],
  finance_officer: [
    "canAccessFinance",
    "canWriteFinance",
    "canApproveFinance",
    "canViewServiceReportFinanceStatus",
    "canViewOperationalReports",
    "canExportReports",
    "canViewSermons",
  ],
  sermon_publisher: [
    "canPublishSermons",
    "canViewSermons",
  ],
  member: [
    "canViewSermons",
  ],
  platform_admin: [
    "canManageSupportGrants",
    "canViewSupportGrants",
    "canViewPlatformOps",
    "canViewSermons",
  ],
};

function computeCapabilitiesForRoles(roles: string[], isOwner: boolean): Record<string, boolean> {
  if (isOwner || roles.includes("senior_pastor")) {
    return { ...ALL_CAPABILITIES };
  }
  const caps: Record<string, boolean> = {};
  for (const key of Object.keys(ALL_CAPABILITIES)) {
    caps[key] = false;
  }
  for (const role of roles) {
    const granted = ROLE_CAPABILITIES[role] ?? ROLE_CAPABILITIES.member;
    for (const k of granted) {
      caps[k] = true;
    }
  }
  caps.activityManage = Boolean(caps.canManageActivities);
  caps.groupManage = Boolean(caps.canManageGroups);
  caps.careView = Boolean(caps.canViewCareQueue);
  caps.oversightView = Boolean(caps.canViewOversight);
  caps.financeView = Boolean(caps.canAccessFinance);
  caps.financeWrite = Boolean(caps.canWriteFinance);
  caps.financeApprove = Boolean(caps.canApproveFinance);
  caps.broadcastSend = Boolean(
    caps.canBroadcastAllChurch || caps.canBroadcastBranch || caps.canBroadcastGroup
  );
  return caps;
}

// 1. Health & service diagnostics
app.get("/", (c) => {
  return c.json({
    ok: true,
    service: "GhalyWorld Church Manager API",
    health: "/health",
  });
});

app.get("/health", async (c) => {
  const pool = getPool();
  await pool.query("SELECT 1");
  let storageOk = false;
  try {
    storageOk = await checkStorageBucket();
  } catch {
    storageOk = false;
  }
  return c.json({
    ok: true,
    runtime: "neon-functions",
    branch: process.env.NEON_BRANCH || "production",
    services: {
      postgres: true,
      auth: Boolean(process.env.NEON_AUTH_BASE_URL),
      objectStorage: storageOk,
      realtime: Boolean(process.env.NEON_REALTIME_URL),
    },
  });
});

// 2. Neon Auth endpoints
app.post("/auth/password-policy-check", async (c) => {
  const rl = await checkPersistentRateLimit(`pw-check:${getClientIp(c)}`, 60, 60_000);
  if (!rl.allowed) return errorJson(c, 429, "RATE_LIMITED", "Too many requests. Please try again shortly.");
  const body = (await c.req.json().catch(() => ({}))) as { password?: string };
  return c.json(validatePasswordPolicy(String(body.password || "")));
});

app.post("/auth/signup", async (c) => {
  const rl = await checkPersistentRateLimit(`signup:${getClientIp(c)}`, 15, 60_000);
  if (!rl.allowed) return errorJson(c, 429, "RATE_LIMITED", "Too many signup attempts. Please wait a minute.");
  const body = (await c.req.json().catch(() => ({}))) as {
    email?: string;
    password?: string;
    displayName?: string;
  };
  if (!body.email || !body.password || !body.displayName) {
    return errorJson(c, 400, "VALIDATION_ERROR", "displayName, email, and password are required.");
  }
  const pwCheck = validatePasswordPolicy(body.password);
  if (!pwCheck.allowed) {
    return errorJson(c, 400, "WEAK_PASSWORD", pwCheck.message);
  }
  try {
    const result = await signUpWithNeonAuth({
      email: body.email,
      password: body.password,
      name: body.displayName,
    });
    return c.json(result, 201);
  } catch (err) {
    const msg = err instanceof Error ? err.message : "Sign up failed.";
    if (msg.toLowerCase().includes("already exists") || msg.toLowerCase().includes("already in use")) {
      return errorJson(c, 409, "EMAIL_ALREADY_EXISTS", "An account with this email already exists. Please sign in instead.");
    }
    return errorJson(c, 400, "AUTH_SIGNUP_FAILED", msg);
  }
});

app.post("/billing/checkout", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const plan = resolveCheckoutPlan(body.planCode, body.billingCycle);
  if (!plan) {
    return errorJson(c, 400, "INVALID_PLAN", "Select a supported paid plan and billing cycle.");
  }
  if (!user.email || !process.env.PAYSTACK_SECRET_KEY || !process.env.PAYSTACK_CALLBACK_URL) {
    return errorJson(c, 503, "PAYMENTS_NOT_CONFIGURED", "Secure checkout is not available until Paystack is configured.");
  }

  const pool = getPool();
  await pool.query(
    `UPDATE payment_checkouts SET status = 'failed'
     WHERE owner_uid = $1 AND status = 'pending' AND created_at < NOW() - INTERVAL '1 day'`,
    [user.uid]
  );
  const existing = await pool.query(
    `SELECT reference_code, authorization_url, status, amount_minor, currency
     FROM payment_checkouts
     WHERE owner_uid = $1 AND plan_code = $2 AND billing_cycle = $3
       AND status IN ('pending', 'paid')
     ORDER BY created_at DESC LIMIT 1`,
    [user.uid, plan.planCode, plan.billingCycle]
  );
  if (existing.rows[0]) {
    return c.json({
      ok: true,
      status: existing.rows[0].status,
      referenceCode: existing.rows[0].reference_code,
      authorizationUrl: existing.rows[0].authorization_url,
      amountMinor: Number(existing.rows[0].amount_minor),
      currency: existing.rows[0].currency,
    });
  }
  const referenceCode = `GW-${randomUUID().replaceAll("-", "").toUpperCase()}`;
  await pool.query(
    `INSERT INTO payment_checkouts
       (reference_code, owner_uid, email, plan_code, billing_cycle, amount_minor, currency)
     VALUES ($1, $2, $3, $4, $5, $6, $7)`,
    [referenceCode, user.uid, user.email.trim().toLowerCase(), plan.planCode, plan.billingCycle, plan.amountMinor, plan.currency]
  );
  try {
    const checkout = await initializePaystackTransaction({
      email: user.email.trim().toLowerCase(),
      reference: referenceCode,
      plan,
    });
    await pool.query(
      `UPDATE payment_checkouts SET authorization_url = $1 WHERE reference_code = $2`,
      [checkout.authorizationUrl, referenceCode]
    );
    return c.json({
      ok: true,
      status: "pending",
      referenceCode,
      authorizationUrl: checkout.authorizationUrl,
      amountMinor: plan.amountMinor,
      currency: plan.currency,
    }, 201);
  } catch {
    await pool.query(
      `UPDATE payment_checkouts SET status = 'failed' WHERE reference_code = $1 AND status = 'pending'`,
      [referenceCode]
    );
    return errorJson(c, 502, "PAYMENT_INITIALIZATION_FAILED", "Paystack could not initialize checkout. Please try again.");
  }
});

app.post("/billing/verify", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const referenceCode = String(body.referenceCode || "").trim();
  if (!referenceCode) return errorJson(c, 400, "VALIDATION_ERROR", "Payment reference is required.");

  const pool = getPool();
  const checkoutRes = await pool.query(
    `SELECT reference_code, plan_code, billing_cycle, amount_minor, currency, status
     FROM payment_checkouts WHERE reference_code = $1 AND owner_uid = $2 LIMIT 1`,
    [referenceCode, user.uid]
  );
  const checkout = checkoutRes.rows[0];
  if (!checkout) return errorJson(c, 404, "CHECKOUT_NOT_FOUND", "This payment reference does not belong to your account.");
  if (String(checkout.status) === "paid" || String(checkout.status) === "consumed") {
    return c.json({ ok: true, status: "paid", referenceCode });
  }
  if (String(checkout.status) !== "pending") {
    return errorJson(c, 409, "CHECKOUT_NOT_PENDING", "This checkout is no longer pending.");
  }

  let verified: Awaited<ReturnType<typeof verifyPaystackTransaction>>;
  try {
    verified = await verifyPaystackTransaction({ reference: referenceCode });
  } catch {
    return errorJson(c, 502, "PAYMENT_VERIFICATION_FAILED", "Paystack could not verify this transaction. Try again shortly.");
  }
  if (verified.status !== "success") {
    return c.json({ ok: true, status: "pending", referenceCode });
  }
  if (
    verified.reference !== referenceCode ||
    verified.amount !== Number(checkout.amount_minor) ||
    verified.currency !== String(checkout.currency) ||
    verified.email !== String(user.email).trim().toLowerCase()
  ) {
    return errorJson(c, 409, "PAYMENT_DETAILS_MISMATCH", "The verified transaction does not match this checkout.");
  }

  await pool.query(
    `UPDATE payment_checkouts
     SET status = 'paid', paid_at = NOW()
     WHERE reference_code = $1 AND owner_uid = $2 AND status = 'pending'`,
    [referenceCode, user.uid]
  );
  return c.json({ ok: true, status: "paid", referenceCode });
});

app.post("/webhooks/paystack", async (c) => {
  const secret = process.env.PAYSTACK_SECRET_KEY;
  if (!secret) return errorJson(c, 503, "PAYMENTS_NOT_CONFIGURED", "Payment webhook is not configured.");
  const rawBody = await c.req.text();
  if (!verifyPaystackWebhookSignature(rawBody, c.req.header("x-paystack-signature"), secret)) {
    return errorJson(c, 401, "INVALID_WEBHOOK_SIGNATURE", "Webhook signature is invalid.");
  }

  let event: {
    event?: string;
    data?: { id?: number | string; reference?: string; status?: string; amount?: number; currency?: string };
  };
  try {
    event = JSON.parse(rawBody) as typeof event;
  } catch {
    return errorJson(c, 400, "INVALID_WEBHOOK_BODY", "Webhook body is not valid JSON.");
  }
  const data = event.data;
  if (event.event !== "charge.success" || !data?.reference || data.status !== "success") {
    return c.json({ ok: true, ignored: true });
  }

  const pool = getPool();
  const eventKey = String(data.id || createHash("sha256").update(rawBody).digest("hex"));
  const client = await pool.connect();
  try {
    await client.query("BEGIN");
    const inserted = await client.query(
      `INSERT INTO paystack_webhook_events (event_key) VALUES ($1) ON CONFLICT DO NOTHING RETURNING event_key`,
      [eventKey]
    );
    if (inserted.rowCount === 0) {
      await client.query("COMMIT");
      return c.json({ ok: true, duplicate: true });
    }
    await client.query(
      `UPDATE payment_checkouts
       SET status = 'paid', paid_at = COALESCE(paid_at, NOW())
       WHERE reference_code = $1 AND status = 'pending'
         AND amount_minor = $2 AND currency = $3`,
      [data.reference, Number(data.amount), String(data.currency || "")]
    );
    await client.query("COMMIT");
    return c.json({ ok: true });
  } catch (err) {
    await client.query("ROLLBACK");
    throw err;
  } finally {
    client.release();
  }
});

app.post("/auth/login", async (c) => {
  const rl = await checkPersistentRateLimit(`login:${getClientIp(c)}`, 20, 60_000);
  if (!rl.allowed) return errorJson(c, 429, "RATE_LIMITED", "Too many sign-in attempts. Please wait a minute.");
  const body = (await c.req.json().catch(() => ({}))) as {
    email?: string;
    password?: string;
  };
  if (!body.email || !body.password) {
    return errorJson(c, 400, "VALIDATION_ERROR", "email and password are required.");
  }
  try {
    const result = await signInWithNeonAuth({
      email: body.email,
      password: body.password,
    });
    return c.json(result);
  } catch (err) {
    return errorJson(c, 401, "AUTH_LOGIN_FAILED", err instanceof Error ? err.message : "Invalid email or password.");
  }
});

app.get("/auth/session", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Invalid or missing bearer token.");
  return c.json({ user });
});

// 3. Workspaces & Tenant Setup
app.get("/workspaces", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const pool = getPool();
  const { rows } = await pool.query(
    `SELECT t.id AS "tenantId", t.name AS "tenantName", t.slug, t.default_currency AS "defaultCurrency",
            t.default_timezone AS "defaultTimezone", m.is_tenant_owner AS "isTenantOwner", m.roles
     FROM tenant_memberships m
     JOIN tenants t ON t.id = m.tenant_id
     WHERE m.user_uid = $1
     ORDER BY t.created_at DESC`,
    [user.uid]
  );
  return c.json({ workspaces: rows });
});

app.post("/tenants/setup", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const churchName = String(body.churchName || "").trim();
  const branchName = String(body.branchName || "").trim();
  const branchCode = String(body.branchCode || "MAIN").trim().toUpperCase();
  const currency = String(body.currency || "GHS").trim().toUpperCase();
  const timezone = String(body.timezone || "Africa/Accra").trim();
  const leaderFullName = String(body.leaderFullName || user.displayName || "Senior Pastor").trim();
  const leaderPhone = body.leaderPhone ? String(body.leaderPhone).trim() : null;
  const requestedPlanCode = String(body.planCode || "starter").trim();
  const requestedBillingCycle = String(body.billingCycle || "monthly").trim();
  const paymentReference = String(body.paymentReference || "").trim();
  const sundayTime = body.sundayServiceTime ? String(body.sundayServiceTime).trim() : null;

  if (churchName.length < 2 || branchName.length < 2) {
    return errorJson(c, 400, "VALIDATION_ERROR", "Church name and primary branch name are required.");
  }
  if (requestedPlanCode === "starter") {
    if (paymentReference || requestedBillingCycle !== "monthly") {
      return errorJson(c, 400, "INVALID_PLAN_SELECTION", "The free Starter plan does not require checkout.");
    }
  } else if (!resolveCheckoutPlan(requestedPlanCode, requestedBillingCycle) || !paymentReference) {
    return errorJson(c, 402, "PAYMENT_REQUIRED", "Complete verified Paystack checkout before activating a paid plan.");
  }

  const baseSlug = churchName
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-|-$/g, "") || "church";
  const slug = `${baseSlug}-${Math.random().toString(36).slice(2, 7)}`;

  const pool = getPool();
  const client = await pool.connect();
  try {
    await client.query("BEGIN");
    let planCode = "starter";
    let billingCycle = "monthly";
    if (requestedPlanCode !== "starter") {
      const checkoutRes = await client.query(
        `SELECT reference_code, plan_code, billing_cycle, amount_minor, currency, status, tenant_id
         FROM payment_checkouts
         WHERE reference_code = $1 AND owner_uid = $2
         FOR UPDATE`,
        [paymentReference, user.uid]
      );
      const checkout = checkoutRes.rows[0];
      if (!checkout) {
        await client.query("ROLLBACK");
        return errorJson(c, 402, "PAYMENT_REQUIRED", "No verified checkout was found for this account.");
      }
      if (String(checkout.status) === "consumed" && checkout.tenant_id) {
        const branchRes = await client.query(
          `SELECT id FROM branches WHERE tenant_id = $1 AND is_primary = TRUE ORDER BY created_at LIMIT 1`,
          [checkout.tenant_id]
        );
        await client.query("COMMIT");
        return c.json({ ok: true, tenantId: checkout.tenant_id, branchId: branchRes.rows[0]?.id });
      }
      const paidPlan = resolveCheckoutPlan(checkout.plan_code, checkout.billing_cycle);
      if (
        String(checkout.status) !== "paid" ||
        !paidPlan ||
        paidPlan.planCode !== requestedPlanCode ||
        paidPlan.billingCycle !== requestedBillingCycle ||
        Number(checkout.amount_minor) !== paidPlan.amountMinor ||
        String(checkout.currency) !== paidPlan.currency
      ) {
        await client.query("ROLLBACK");
        return errorJson(c, 402, "PAYMENT_REQUIRED", "The payment is not verified for the selected plan.");
      }
      planCode = paidPlan.planCode;
      billingCycle = paidPlan.billingCycle;
    }
    const tRes = await client.query(
      `INSERT INTO tenants (name, slug, default_currency, default_timezone, subscription_plan_code, billing_cycle, owner_uid)
       VALUES ($1, $2, $3, $4, $5, $6, $7)
       RETURNING id`,
      [churchName, slug, currency, timezone, planCode, billingCycle, user.uid]
    );
    const tenantId = tRes.rows[0].id as string;

    const bRes = await client.query(
      `INSERT INTO branches (tenant_id, name, code, timezone, currency, is_primary, default_service_recorder_uid)
       VALUES ($1, $2, $3, $4, $5, TRUE, $6)
       RETURNING id`,
      [tenantId, branchName, branchCode, timezone, currency, user.uid]
    );
    const branchId = bRes.rows[0].id as string;

    await client.query(
      `INSERT INTO tenant_memberships (tenant_id, user_uid, email, display_name, phone_e164, is_tenant_owner, roles, authorized_branch_ids)
       VALUES ($1, $2, $3, $4, $5, TRUE, $6::jsonb, $7::jsonb)`,
      [
        tenantId,
        user.uid,
        user.email,
        leaderFullName,
        leaderPhone,
        JSON.stringify(["senior_pastor"]),
        JSON.stringify([branchId]),
      ]
    );

    if (paymentReference) {
      await client.query(
        `UPDATE payment_checkouts
         SET status = 'consumed', tenant_id = $1, consumed_at = NOW()
         WHERE reference_code = $2 AND owner_uid = $3 AND status = 'paid'`,
        [tenantId, paymentReference, user.uid]
      );
    }

    if (sundayTime) {
      const today = new Date().toISOString().slice(0, 10);
      await client.query(
        `INSERT INTO activities (tenant_id, branch_id, title, activity_type, mode, service_date_local, local_start_time, local_closing_time, timezone, recurrence_pattern)
         VALUES ($1, $2, 'Sunday Service', 'sunday_service', 'in_person', $3, $4, '12:00', $5, 'weekly')`,
        [tenantId, branchId, today, sundayTime, timezone]
      );
    }

    await client.query("COMMIT");
    return c.json({ tenantId, branchId, slug, role: "senior_pastor" }, 201);
  } catch (err) {
    await client.query("ROLLBACK");
    console.error("[tenants/setup] failed:", err);
    return errorJson(c, 500, "SETUP_FAILED", "Failed to set up church workspace.");
  } finally {
    client.release();
  }
});

app.get("/tenant/context", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access to this tenant workspace.");

  const pool = getPool();
  const [tenantRes, branchesRes, staffRes] = await Promise.all([
    pool.query(`SELECT * FROM tenants WHERE id = $1`, [access.tenantId]),
    pool.query(`SELECT * FROM branches WHERE tenant_id = $1 ORDER BY is_primary DESC, created_at ASC`, [access.tenantId]),
    pool.query(`SELECT user_uid, display_name, email, roles FROM tenant_memberships WHERE tenant_id = $1`, [access.tenantId]),
  ]);

  const t = tenantRes.rows[0];
  const roles = access.authCtx.roles;
  const isSenior = isSeniorPastorOrOwner(access.authCtx);
  const canViewDirectory = hasAnyRole(access.authCtx, ROLE_GROUPS.LEADERSHIP_OVERSIGHT);

  const enabledModsObj = (t.enabled_modules as Record<string, unknown>) || {};
  const enabledModulesList = Object.entries(enabledModsObj).map(([moduleKey, isEnabled]) => ({
    moduleKey,
    isEnabled: Boolean(isEnabled),
  }));

  const allBranchIds = branchesRes.rows.map((b) => String(b.id));
  const authorizedBranchIds = resolveEffectiveBranchIds(access.authCtx, allBranchIds);

  return c.json({
    tenant: {
      id: t.id,
      name: t.name,
      slug: t.slug,
      defaultCurrency: t.default_currency,
      defaultTimezone: t.default_timezone,
      firstTimerHoursPolicy: t.first_timer_hours_policy,
      requireTwoPersonFinanceApproval: t.require_two_person_finance_approval,
      subscriptionPlanCode: t.subscription_plan_code,
      defaultReportReminderDelaysMinutes: t.default_report_reminder_delays_minutes,
      defaultReportDeadlineMinutes: t.default_report_deadline_minutes,
      useActualClosingForReminders: t.use_actual_closing_for_reminders,
      firstLoginSetupCompleted: Boolean(t.first_login_setup_completed),
    },
    tenantId: t.id,
    name: t.name,
    slug: t.slug,
    defaultCurrency: t.default_currency,
    defaultTimezone: t.default_timezone,
    isTenantOwner: access.authCtx.isTenantOwner,
    isPlatformAdmin: isPlatformAdminUser(user),
    isSeniorPastor: isSenior,
    primaryRole: roles[0] || "member",
    branches: branchesRes.rows
      .filter((b) => isSenior || authorizedBranchIds.includes(String(b.id)))
      .map((b) => ({
        id: b.id,
        name: b.name,
        code: b.code,
        timezone: b.timezone,
        currency: b.currency,
        address: b.address,
        isPrimary: b.is_primary,
        branchPastorUid: b.branch_pastor_uid ?? null,
        branchPastorName: b.branch_pastor_name ?? null,
        defaultServiceRecorderUid: b.default_service_recorder_uid,
        defaultReportReminderDelaysMinutes: b.default_report_reminder_delays_minutes,
        defaultReportDeadlineMinutes: b.default_report_deadline_minutes,
        useActualClosingForReminders: b.use_actual_closing_for_reminders,
      })),
    authorizedBranchIds,
    weeklyTemplates: [],
    staffDirectory: canViewDirectory
      ? staffRes.rows.map((s) => ({
          uid: s.user_uid,
          displayName: s.display_name,
          email: s.email,
          roles: s.roles,
        }))
      : staffRes.rows
          .filter((s) => String(s.user_uid) === user.uid)
          .map((s) => ({
            uid: s.user_uid,
            displayName: s.display_name,
            email: s.email,
            roles: s.roles,
          })),
    enabledModules: enabledModulesList,
    capabilities: computeCapabilitiesForRoles(roles, access.authCtx.isTenantOwner),
  });
});

app.patch("/tenant/settings", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.CHURCH_SETTINGS, "Only Senior Pastors or Church Admins can update church settings.");
  if (roleErr) return roleErr;
  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const pool = getPool();
  await pool.query(
    `UPDATE tenants
     SET default_report_reminder_delays_minutes = COALESCE($2::jsonb, default_report_reminder_delays_minutes),
         default_report_deadline_minutes = COALESCE($3, default_report_deadline_minutes),
         use_actual_closing_for_reminders = COALESCE($4, use_actual_closing_for_reminders)
     WHERE id = $1`,
    [
      access.tenantId,
      body.defaultReportReminderDelaysMinutes ? JSON.stringify(body.defaultReportReminderDelaysMinutes) : null,
      typeof body.defaultReportDeadlineMinutes === "number" ? body.defaultReportDeadlineMinutes : null,
      typeof body.useActualClosingForReminders === "boolean" ? body.useActualClosingForReminders : null,
    ]
  );
  return c.json({ ok: true });
});

app.post("/tenant/branches", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.CHURCH_SETTINGS, "Only Senior Pastors or Church Admins can create branches.");
  if (roleErr) return roleErr;
  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const pool = getPool();
  const { rows } = await pool.query(
    `INSERT INTO branches (tenant_id, name, code, timezone, currency)
     VALUES ($1, $2, $3, $4, $5)
     RETURNING id, name, code, timezone, currency`,
    [
      access.tenantId,
      String(body.name || "New Branch"),
      String(body.code || "BR").toUpperCase(),
      String(body.timezone || "Africa/Accra"),
      String(body.currency || "GHS").toUpperCase(),
    ]
  );
  return c.json({ branch: rows[0] }, 201);
});

const UUID_REGEX = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

function getLiveKitConfig() {
  const serverUrl = process.env.LIVEKIT_URL?.trim();
  const apiKey = process.env.LIVEKIT_API_KEY?.trim();
  const apiSecret = process.env.LIVEKIT_API_SECRET?.trim();
  if (!serverUrl || !apiKey || !apiSecret) return null;
  return { serverUrl, apiKey, apiSecret };
}

function meetingRoomName(tenantId: string, activityId: string): string {
  return `gw_${tenantId}_${activityId}`;
}

async function resolveOrCreateActivityId(
  client: { query: (sql: string, params?: unknown[]) => Promise<{ rows: Record<string, unknown>[] }> },
  tenantId: string,
  opts: { activityId?: string | null; branchId?: string | null; serviceDateLocal?: string; activityType?: string }
): Promise<string> {
  if (opts.activityId && UUID_REGEX.test(opts.activityId)) {
    const existing = await client.query(
      `SELECT id FROM activities WHERE id = $1 AND tenant_id = $2 LIMIT 1`,
      [opts.activityId, tenantId]
    );
    if (existing.rows[0]?.id) {
      return String(existing.rows[0].id);
    }
  }

  let resolvedBranchId = opts.branchId && UUID_REGEX.test(opts.branchId) ? opts.branchId : null;
  if (!resolvedBranchId) {
    const brRes = await client.query(
      `SELECT id FROM branches WHERE tenant_id = $1 ORDER BY is_primary DESC, created_at ASC LIMIT 1`,
      [tenantId]
    );
    resolvedBranchId = brRes.rows[0]?.id ? String(brRes.rows[0].id) : null;
  }

  const targetType = opts.activityType || "sunday_service";
  const actRes = await client.query(
    `SELECT id FROM activities
     WHERE tenant_id = $1
       AND ($2::uuid IS NULL OR branch_id = $2::uuid)
     ORDER BY CASE WHEN activity_type = $3 THEN 0 WHEN activity_type = 'sunday_service' THEN 1 ELSE 2 END, created_at ASC
     LIMIT 1`,
    [tenantId, resolvedBranchId, targetType]
  );
  if (actRes.rows[0]?.id) {
    return String(actRes.rows[0].id);
  }

  const serviceDate = opts.serviceDateLocal || new Date().toISOString().slice(0, 10);
  const title = targetType === "midweek_service" ? "Midweek Service" : "Sunday Service";
  const created = await client.query(
    `INSERT INTO activities (tenant_id, branch_id, title, activity_type, mode, service_date_local, status)
     VALUES ($1, $2, $3, $4, 'in_person', $5, 'completed')
     RETURNING id`,
    [tenantId, resolvedBranchId, title, targetType, serviceDate]
  );
  return String(created.rows[0].id);
}

interface BulkStatsRowInput {
  activityId?: unknown;
  branchId?: unknown;
  serviceDateLocal?: unknown;
  activityType?: unknown;
  attendeesAbove12?: unknown;
  attendeesBelow12?: unknown;
  totalAttendance?: unknown;
  anonymousHeadcount?: unknown;
  newConvertsCount?: unknown;
  firstTimersCount?: unknown;
  titheAmount?: unknown;
  offeringAmount?: unknown;
  serviceNotes?: unknown;
}

async function upsertServiceStatsBulk(
  tenantId: string,
  rows: BulkStatsRowInput[],
  defaultBranchId?: string | null,
  defaultActivityId?: string | null
): Promise<number> {
  if (!rows.length) return 0;
  const pool = getPool();
  const client = await pool.connect();
  const activityCache = new Map<string, string>();
  let importedCount = 0;

  try {
    await client.query("BEGIN");
    for (const row of rows) {
      const serviceDate = String(row.serviceDateLocal || "").trim() || new Date().toISOString().slice(0, 10);
      const rowBranchId = row.branchId ? String(row.branchId) : defaultBranchId || "";
      const rowActivityId = row.activityId ? String(row.activityId) : defaultActivityId || "";
      const activityType = row.activityType ? String(row.activityType) : "sunday_service";
      const cacheKey = `${rowActivityId}::${rowBranchId}::${activityType}`;

      let resolvedActivityId = activityCache.get(cacheKey);
      if (!resolvedActivityId) {
        resolvedActivityId = await resolveOrCreateActivityId(client, tenantId, {
          activityId: rowActivityId || null,
          branchId: rowBranchId || null,
          serviceDateLocal: serviceDate,
          activityType,
        });
        activityCache.set(cacheKey, resolvedActivityId);
      }

      const above12 = Math.max(0, Math.round(Number(row.attendeesAbove12 ?? 0) || 0));
      const below12 = Math.max(0, Math.round(Number(row.attendeesBelow12 ?? 0) || 0));
      const rawTotal = Number(row.totalAttendance ?? row.anonymousHeadcount ?? 0) || 0;
      const totalAttendance = Math.max(0, Math.round(rawTotal > 0 ? rawTotal : above12 + below12));
      const newConverts = Math.max(0, Math.round(Number(row.newConvertsCount ?? 0) || 0));
      const firstTimers = Math.max(0, Math.round(Number(row.firstTimersCount ?? 0) || 0));
      const tithe = Math.max(0, Number(row.titheAmount ?? 0) || 0);
      const offering = Math.max(0, Number(row.offeringAmount ?? 0) || 0);
      const notes = row.serviceNotes ? String(row.serviceNotes) : null;

      const hasAnyValue =
        above12 > 0 ||
        below12 > 0 ||
        totalAttendance > 0 ||
        newConverts > 0 ||
        firstTimers > 0 ||
        tithe > 0 ||
        offering > 0;
      if (!hasAnyValue) {
        continue;
      }

      await client.query(
        `INSERT INTO service_stats (tenant_id, activity_id, service_date_local, attendees_above_12, attendees_below_12,
                                    total_attendance, new_converts_count, first_timers_count, tithe_amount, offering_amount, service_notes)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11)
         ON CONFLICT (tenant_id, activity_id, service_date_local)
         DO UPDATE SET
           attendees_above_12 = EXCLUDED.attendees_above_12,
           attendees_below_12 = EXCLUDED.attendees_below_12,
           total_attendance = EXCLUDED.total_attendance,
           new_converts_count = EXCLUDED.new_converts_count,
           first_timers_count = EXCLUDED.first_timers_count,
           tithe_amount = EXCLUDED.tithe_amount,
           offering_amount = EXCLUDED.offering_amount,
           service_notes = COALESCE(EXCLUDED.service_notes, service_stats.service_notes),
           updated_at = NOW()`,
        [
          tenantId,
          resolvedActivityId,
          serviceDate,
          above12,
          below12,
          totalAttendance,
          newConverts,
          firstTimers,
          tithe,
          offering,
          notes,
        ]
      );
      importedCount += 1;
    }
    await client.query("COMMIT");
    return importedCount;
  } catch (err) {
    await client.query("ROLLBACK");
    throw err;
  } finally {
    client.release();
  }
}

app.post("/tenant/first-login-setup", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  if (!isSeniorPastorOrOwner(access.authCtx)) {
    return errorJson(c, 403, "FORBIDDEN_ROLE", "Only the Senior Pastor can complete initial workspace setup.");
  }

  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const sameAsSeniorPastor = Boolean(body.sameAsSeniorPastor);
  const requestedBranchId = body.branchId ? String(body.branchId).trim() : null;
  const statsRows = Array.isArray(body.statsRows) ? (body.statsRows as BulkStatsRowInput[]) : [];

  const pool = getPool();
  const branchesRes = await pool.query(
    `SELECT id, name FROM branches WHERE tenant_id = $1 ORDER BY is_primary DESC, created_at ASC`,
    [access.tenantId]
  );
  const targetBranchId =
    requestedBranchId && branchesRes.rows.some((b) => b.id === requestedBranchId)
      ? requestedBranchId
      : (branchesRes.rows[0]?.id as string | undefined) || null;

  let assignedPastorUid = user.uid;
  let assignedPastorName = user.displayName || "Senior Pastor";

  if (sameAsSeniorPastor) {
    const existingRoles = Array.isArray(access.membership.roles)
      ? (access.membership.roles as string[])
      : ["senior_pastor"];
    if (!existingRoles.includes("branch_pastor")) {
      const updatedRoles = [...existingRoles, "branch_pastor"];
      await pool.query(
        `UPDATE tenant_memberships SET roles = $1::jsonb WHERE tenant_id = $2 AND user_uid = $3`,
        [JSON.stringify(updatedRoles), access.tenantId, user.uid]
      );
    }
  } else {
    const branchPastorName = String(body.branchPastorName || "").trim();
    const branchPastorEmail = String(body.branchPastorEmail || "").trim().toLowerCase();
    const branchPastorPassword = String(body.branchPastorPassword || "");

    if (!branchPastorName) {
      return errorJson(c, 400, "VALIDATION_ERROR", "Branch Pastor full name is required.");
    }
    if (!branchPastorEmail || !branchPastorEmail.includes("@")) {
      return errorJson(c, 400, "VALIDATION_ERROR", "Valid Branch Pastor email is required.");
    }

    const existingMember = await pool.query(
      `SELECT user_uid, display_name, roles FROM tenant_memberships WHERE tenant_id = $1 AND LOWER(email) = $2 LIMIT 1`,
      [access.tenantId, branchPastorEmail]
    );

    if (existingMember.rows[0]) {
      assignedPastorUid = String(existingMember.rows[0].user_uid);
      assignedPastorName = branchPastorName || String(existingMember.rows[0].display_name || "");
      const roles = Array.isArray(existingMember.rows[0].roles)
        ? (existingMember.rows[0].roles as string[])
        : [];
      if (!roles.includes("branch_pastor")) {
        await pool.query(
          `UPDATE tenant_memberships SET roles = $1::jsonb, display_name = $2 WHERE tenant_id = $3 AND user_uid = $4`,
          [JSON.stringify([...roles, "branch_pastor"]), assignedPastorName, access.tenantId, assignedPastorUid]
        );
      }
    } else {
      const pwCheck = validatePasswordPolicy(branchPastorPassword);
      if (!pwCheck.allowed) {
        return errorJson(c, 400, "VALIDATION_ERROR", pwCheck.message);
      }
      try {
        const created = await signUpWithNeonAuth({
          email: branchPastorEmail,
          password: branchPastorPassword,
          name: branchPastorName,
        });
        assignedPastorUid = created.user.uid;
        assignedPastorName = branchPastorName;
        const initialBranches = targetBranchId ? [targetBranchId] : [];
        await pool.query(
          `INSERT INTO tenant_memberships (tenant_id, user_uid, email, display_name, roles, authorized_branch_ids, is_tenant_owner)
           VALUES ($1, $2, $3, $4, '["branch_pastor"]'::jsonb, $5::jsonb, false)
           ON CONFLICT (tenant_id, user_uid) DO UPDATE SET
             display_name = EXCLUDED.display_name,
             email = EXCLUDED.email,
             authorized_branch_ids = EXCLUDED.authorized_branch_ids`,
          [access.tenantId, assignedPastorUid, branchPastorEmail, assignedPastorName, JSON.stringify(initialBranches)]
        );
      } catch (err) {
        const msg = err instanceof Error ? err.message : "Could not create Branch Pastor account.";
        return errorJson(c, 400, "BRANCH_PASTOR_SETUP_ERROR", msg);
      }
    }
  }

  if (targetBranchId) {
    await pool.query(
      `UPDATE branches
       SET branch_pastor_uid = $1,
           branch_pastor_name = $2,
           default_service_recorder_uid = COALESCE(default_service_recorder_uid, $1)
       WHERE id = $3 AND tenant_id = $4`,
      [assignedPastorUid, assignedPastorName, targetBranchId, access.tenantId]
    );
  }

  const importedStatsCount = statsRows.length
    ? await upsertServiceStatsBulk(access.tenantId, statsRows, targetBranchId)
    : 0;

  await pool.query(`UPDATE tenants SET first_login_setup_completed = TRUE WHERE id = $1`, [access.tenantId]);

  return c.json({
    ok: true,
    firstLoginSetupCompleted: true,
    branchPastorUid: assignedPastorUid,
    branchPastorName: assignedPastorName,
    importedStatsCount,
  });
});

interface StatsSeriesSummary {
  average: number;
  latest: number;
  total: number;
  deltaPercent: number | null;
  points: Array<{ label: string; value: number }>;
}

interface OfferingSeriesSummary {
  currency: string;
  totalMinor: number;
  averageMinor: number;
  deltaPercent: number | null;
  points: Array<{ label: string; value: number }>;
}

function computeDeltaPercent(values: number[]): number | null {
  if (values.length < 2) return null;
  const prev = values[values.length - 2];
  const curr = values[values.length - 1];
  if (prev === 0) return curr > 0 ? 100 : 0;
  return Number((((curr - prev) / prev) * 100).toFixed(1));
}

function buildAttendanceSeriesSummary(
  rows: Array<{ serviceDateLocal: string; totalAttendance: number }>
): StatsSeriesSummary {
  const ordered = [...rows].sort((a, b) => a.serviceDateLocal.localeCompare(b.serviceDateLocal));
  const points = ordered.map((r) => ({ label: r.serviceDateLocal, value: r.totalAttendance }));
  const values = points.map((p) => p.value);
  const total = values.reduce((acc, v) => acc + v, 0);
  const average = values.length ? Math.round(total / values.length) : 0;
  const latest = values.length ? values[values.length - 1] : 0;
  return {
    average,
    latest,
    total,
    deltaPercent: computeDeltaPercent(values),
    points,
  };
}

function buildOfferingSeriesSummary(
  rows: Array<{ serviceDateLocal: string; offeringTotal: number }>,
  currency: string
): OfferingSeriesSummary {
  const ordered = [...rows].sort((a, b) => a.serviceDateLocal.localeCompare(b.serviceDateLocal));
  const points = ordered.map((r) => ({ label: r.serviceDateLocal, value: Number(r.offeringTotal.toFixed(2)) }));
  const values = points.map((p) => p.value);
  const totalMajor = values.reduce((acc, v) => acc + v, 0);
  const totalMinor = Math.round(totalMajor * 100);
  const averageMinor = values.length ? Math.round(totalMinor / values.length) : 0;
  return {
    currency,
    totalMinor,
    averageMinor,
    deltaPercent: computeDeltaPercent(values),
    points,
  };
}

const EXPENSE_CATEGORY_LABELS: Record<string, string> = {
  utilities: "Utilities & Electricity",
  rent_facility: "Rent & Facility",
  pastoral_staff: "Pastoral & Staff Allowances",
  outreach_missions: "Outreach & Missions",
  media_equipment: "Media & Equipment",
  maintenance: "Maintenance & Repairs",
  welfare_benevolence: "Welfare & Benevolence",
  admin_supplies: "Admin & Supplies",
  transport: "Transport & Logistics",
  general: "General Ministry",
};

const DEFAULT_FINANCE_ACCOUNTS = [
  { id: "acc-cash-vault", name: "Church Cash Vault", accountType: "cash" },
  { id: "acc-main-bank", name: "Main Church Bank Account", accountType: "bank" },
  { id: "acc-momo", name: "Mobile Money (MoMo)", accountType: "mobile_money" },
];

const DEFAULT_FINANCE_FUNDS = [
  { id: "fund-general", name: "General Ministry Fund" },
  { id: "fund-building", name: "Building & Facility Fund" },
  { id: "fund-missions", name: "Missions & Outreach Fund" },
  { id: "fund-welfare", name: "Welfare & Benevolence Fund" },
];

const DEFAULT_FINANCE_CATEGORIES = [
  { id: "utilities", name: "Utilities & Electricity", entryKind: "expense" },
  { id: "rent_facility", name: "Rent & Facility", entryKind: "expense" },
  { id: "pastoral_staff", name: "Pastoral & Staff Allowances", entryKind: "expense" },
  { id: "outreach_missions", name: "Outreach & Missions", entryKind: "expense" },
  { id: "media_equipment", name: "Media & Equipment", entryKind: "expense" },
  { id: "maintenance", name: "Maintenance & Repairs", entryKind: "expense" },
  { id: "welfare_benevolence", name: "Welfare & Benevolence", entryKind: "expense" },
  { id: "admin_supplies", name: "Admin & Supplies", entryKind: "expense" },
  { id: "transport", name: "Transport & Logistics", entryKind: "expense" },
  { id: "general", name: "General Ministry", entryKind: "expense" },
  { id: "tithe", name: "Tithes", entryKind: "income" },
  { id: "offering", name: "Sunday & Service Offerings", entryKind: "income" },
  { id: "donation", name: "Special Donations & Pledges", entryKind: "income" },
];

function formatCategoryLabel(category: string): string {
  const key = (category || "general").toLowerCase().trim();
  if (EXPENSE_CATEGORY_LABELS[key]) return EXPENSE_CATEGORY_LABELS[key];
  return key
    .split(/[_\s-]+/)
    .filter(Boolean)
    .map((w) => w.charAt(0).toUpperCase() + w.slice(1))
    .join(" ");
}

function computeHalfGrowthPercent(values: number[]): number | null {
  if (values.length < 2) return null;
  if (values.length < 4) return computeDeltaPercent(values);
  const mid = Math.floor(values.length / 2);
  const earlierAvg = values.slice(0, mid).reduce((a, b) => a + b, 0) / mid;
  const recentAvg = values.slice(mid).reduce((a, b) => a + b, 0) / (values.length - mid);
  if (earlierAvg <= 0) return recentAvg > 0 ? 100 : 0;
  return Number((((recentAvg - earlierAvg) / earlierAvg) * 100).toFixed(1));
}

interface RoleTodoTemplate {
  id: string;
  title: string;
  subtitle: string;
  scheduleLabel: string;
  activeDays: number[];
  startMinutes: number | null;
  endMinutes: number | null;
}

const ROLE_TODO_CATALOG: Record<string, RoleTodoTemplate[]> = {
  branch_pastor: [
    {
      id: "bp_sunday_service",
      title: "Lead Sunday service",
      subtitle: "Pre-service briefing & pulpit readiness",
      scheduleLabel: "Sun 06:00–13:30",
      activeDays: [7],
      startMinutes: 360,
      endMinutes: 810,
    },
    {
      id: "bp_midweek_word",
      title: "Midweek Bible service",
      subtitle: "Lead midweek word & prayer session",
      scheduleLabel: "Wed 17:00–21:00",
      activeDays: [3],
      startMinutes: 1020,
      endMinutes: 1260,
    },
    {
      id: "bp_weekly_report",
      title: "Approve weekly reports",
      subtitle: "Sign off Sunday attendance & summaries",
      scheduleLabel: "Sun–Mon",
      activeDays: [7, 1],
      startMinutes: 720,
      endMinutes: 1380,
    },
    {
      id: "bp_branch_care",
      title: "Care calls & visits",
      subtitle: "Follow up on open care cases",
      scheduleLabel: "Daily",
      activeDays: [],
      startMinutes: null,
      endMinutes: null,
    },
  ],
  sunday_school_pastor: [
    {
      id: "ss_teacher_sync",
      title: "Brief class teachers",
      subtitle: "Confirm age-group teacher coverage",
      scheduleLabel: "Sun 06:30–09:30",
      activeDays: [7],
      startMinutes: 390,
      endMinutes: 570,
    },
    {
      id: "ss_sunday_checkin",
      title: "Children check-in (<12)",
      subtitle: "Record Sunday School headcount",
      scheduleLabel: "Sun 07:00–13:00",
      activeDays: [7],
      startMinutes: 420,
      endMinutes: 780,
    },
    {
      id: "ss_sunday_prep",
      title: "Prepare Sunday lesson",
      subtitle: "Classroom setup & craft materials",
      scheduleLabel: "Sat 10:00–20:00",
      activeDays: [6],
      startMinutes: 600,
      endMinutes: 1200,
    },
    {
      id: "ss_family_followup",
      title: "Family follow-up calls",
      subtitle: "Check in on new & absent kids",
      scheduleLabel: "Daily",
      activeDays: [],
      startMinutes: null,
      endMinutes: null,
    },
  ],
  group_leader: [
    {
      id: "gl_rehearsal",
      title: "Lead group gathering",
      subtitle: "Rehearsal or fellowship meeting",
      scheduleLabel: "Thu–Sat",
      activeDays: [4, 5, 6],
      startMinutes: 900,
      endMinutes: 1320,
    },
    {
      id: "gl_roster",
      title: "Mark group attendance",
      subtitle: "Submit present & absent members",
      scheduleLabel: "Sun 07:00–14:30",
      activeDays: [7],
      startMinutes: 420,
      endMinutes: 870,
    },
    {
      id: "gl_requests",
      title: "Review join requests",
      subtitle: "Welcome pending group applicants",
      scheduleLabel: "Daily",
      activeDays: [],
      startMinutes: null,
      endMinutes: null,
    },
    {
      id: "gl_notice",
      title: "Send group update",
      subtitle: "Post upcoming schedule reminder",
      scheduleLabel: "Daily",
      activeDays: [],
      startMinutes: null,
      endMinutes: null,
    },
  ],
  co_leader: [
    {
      id: "cl_checkin",
      title: "Log group check-in",
      subtitle: "Assist with roster & visitor welcome",
      scheduleLabel: "Sun 07:00–14:00",
      activeDays: [7],
      startMinutes: 420,
      endMinutes: 840,
    },
    {
      id: "cl_rehearsal",
      title: "Support midweek prep",
      subtitle: "Coordinate setup & member readiness",
      scheduleLabel: "Wed 16:00–21:00",
      activeDays: [3],
      startMinutes: 960,
      endMinutes: 1260,
    },
    {
      id: "cl_care",
      title: "Absent member call",
      subtitle: "Reach out to missed attendees",
      scheduleLabel: "Daily",
      activeDays: [],
      startMinutes: null,
      endMinutes: null,
    },
    {
      id: "cl_handover",
      title: "Sync notes with leader",
      subtitle: "Share updates from care calls",
      scheduleLabel: "Daily",
      activeDays: [],
      startMinutes: null,
      endMinutes: null,
    },
  ],
  church_admin: [
    {
      id: "ca_midweek_setup",
      title: "Publish weekly schedule",
      subtitle: "Confirm midweek & Sunday venues",
      scheduleLabel: "Mon–Wed",
      activeDays: [1, 2, 3],
      startMinutes: 480,
      endMinutes: 1080,
    },
    {
      id: "ca_sunday_desk",
      title: "Coordinate admin desk",
      subtitle: "Verify service report checklists",
      scheduleLabel: "Sun 06:30–14:30",
      activeDays: [7],
      startMinutes: 390,
      endMinutes: 870,
    },
    {
      id: "ca_duplicates",
      title: "Resolve duplicate profiles",
      subtitle: "Merge flagged directory matches",
      scheduleLabel: "Daily",
      activeDays: [],
      startMinutes: null,
      endMinutes: null,
    },
    {
      id: "ca_notices",
      title: "Review support tickets",
      subtitle: "Triage member inquiries & requests",
      scheduleLabel: "Daily",
      activeDays: [],
      startMinutes: null,
      endMinutes: null,
    },
  ],
  service_recorder: [
    {
      id: "sr_sunday_report",
      title: "Submit Sunday report",
      subtitle: "Adults, youth, converts & notes",
      scheduleLabel: "Sun 08:00–18:00",
      activeDays: [7],
      startMinutes: 480,
      endMinutes: 1080,
    },
    {
      id: "sr_first_timers",
      title: "Verify first-timer cards",
      subtitle: "Log new visitor phone numbers",
      scheduleLabel: "Sun 09:00–20:00",
      activeDays: [7],
      startMinutes: 540,
      endMinutes: 1200,
    },
    {
      id: "sr_midweek_report",
      title: "Submit midweek stats",
      subtitle: "Record Wednesday service numbers",
      scheduleLabel: "Wed 17:30–22:00",
      activeDays: [3],
      startMinutes: 1050,
      endMinutes: 1320,
    },
    {
      id: "sr_notes_audit",
      title: "Finalize service notes",
      subtitle: "Review submitted counts & highlights",
      scheduleLabel: "Daily",
      activeDays: [],
      startMinutes: null,
      endMinutes: null,
    },
  ],
  attendance_volunteer: [
    {
      id: "av_headcount",
      title: "Capture service headcount",
      subtitle: "Adults, children & overflow count",
      scheduleLabel: "Sun 07:00–13:30",
      activeDays: [7],
      startMinutes: 420,
      endMinutes: 810,
    },
    {
      id: "av_visitors",
      title: "Welcome & log visitors",
      subtitle: "Register first-timers at welcome desk",
      scheduleLabel: "Sun 07:30–13:00",
      activeDays: [7],
      startMinutes: 450,
      endMinutes: 780,
    },
    {
      id: "av_midweek",
      title: "Midweek gate tally",
      subtitle: "Track Wednesday arrival headcount",
      scheduleLabel: "Wed 17:00–21:00",
      activeDays: [3],
      startMinutes: 1020,
      endMinutes: 1260,
    },
    {
      id: "av_sync",
      title: "Sync offline counts",
      subtitle: "Confirm roster tallies are saved",
      scheduleLabel: "Daily",
      activeDays: [],
      startMinutes: null,
      endMinutes: null,
    },
  ],
  finance_officer: [
    {
      id: "fo_sunday_count",
      title: "Verify Sunday offering",
      subtitle: "Double-count cash & MoMo deposits",
      scheduleLabel: "Sun 09:00–18:00",
      activeDays: [7],
      startMinutes: 540,
      endMinutes: 1080,
    },
    {
      id: "fo_bank_deposit",
      title: "Lodge weekend cash",
      subtitle: "Upload deposit slip & ledger ref",
      scheduleLabel: "Mon 08:00–16:30",
      activeDays: [1],
      startMinutes: 480,
      endMinutes: 990,
    },
    {
      id: "fo_approvals",
      title: "Review pending approvals",
      subtitle: "Complete 2nd-person finance sign-off",
      scheduleLabel: "Daily",
      activeDays: [],
      startMinutes: null,
      endMinutes: null,
    },
    {
      id: "fo_expenses",
      title: "Log expense receipts",
      subtitle: "Reconcile disbursements & bills",
      scheduleLabel: "Daily",
      activeDays: [],
      startMinutes: null,
      endMinutes: null,
    },
  ],
  sermon_publisher: [
    {
      id: "sp_sunday_upload",
      title: "Upload Sunday sermon",
      subtitle: "Trim audio/video & attach artwork",
      scheduleLabel: "Sun–Mon",
      activeDays: [7, 1],
      startMinutes: 660,
      endMinutes: 1320,
    },
    {
      id: "sp_midweek_clip",
      title: "Clip midweek teaching",
      subtitle: "Publish Wednesday teaching highlight",
      scheduleLabel: "Thu 08:00–18:00",
      activeDays: [4],
      startMinutes: 480,
      endMinutes: 1080,
    },
    {
      id: "sp_metadata",
      title: "Tag speaker & scripture",
      subtitle: "Add sermon series & Bible passage",
      scheduleLabel: "Daily",
      activeDays: [],
      startMinutes: null,
      endMinutes: null,
    },
    {
      id: "sp_publish",
      title: "Publish queued media",
      subtitle: "Release reviewed sermons to library",
      scheduleLabel: "Daily",
      activeDays: [],
      startMinutes: null,
      endMinutes: null,
    },
  ],
  member: [
    {
      id: "mb_sunday_rsvp",
      title: "Confirm Sunday attendance",
      subtitle: "RSVP & invite family or guests",
      scheduleLabel: "Fri–Sun",
      activeDays: [5, 6, 7],
      startMinutes: 420,
      endMinutes: 1080,
    },
    {
      id: "mb_midweek_join",
      title: "Midweek service check-in",
      subtitle: "Join Wednesday prayer & Word",
      scheduleLabel: "Wed 17:00–21:00",
      activeDays: [3],
      startMinutes: 1020,
      endMinutes: 1260,
    },
    {
      id: "mb_sermon_devotion",
      title: "Listen to latest sermon",
      subtitle: "Catch up on this week’s message",
      scheduleLabel: "Daily",
      activeDays: [],
      startMinutes: null,
      endMinutes: null,
    },
    {
      id: "mb_group_connect",
      title: "Check fellowship updates",
      subtitle: "Read group notices & prayers",
      scheduleLabel: "Daily",
      activeDays: [],
      startMinutes: null,
      endMinutes: null,
    },
  ],
  platform_admin: [
    {
      id: "pa_sunday_watch",
      title: "Peak Sunday uptime watch",
      subtitle: "Monitor church check-in & upload load",
      scheduleLabel: "Sun 06:00–15:00",
      activeDays: [7],
      startMinutes: 360,
      endMinutes: 900,
    },
    {
      id: "pa_support",
      title: "Audit support queue",
      subtitle: "Process authorized tenant tickets",
      scheduleLabel: "Mon–Fri",
      activeDays: [1, 2, 3, 4, 5],
      startMinutes: 480,
      endMinutes: 1080,
    },
    {
      id: "pa_health",
      title: "Check API & DB health",
      subtitle: "Review Neon compute & latency metrics",
      scheduleLabel: "Daily",
      activeDays: [],
      startMinutes: null,
      endMinutes: null,
    },
    {
      id: "pa_grants",
      title: "Expire stale support grants",
      subtitle: "Verify temporary access timeboxes",
      scheduleLabel: "Daily",
      activeDays: [],
      startMinutes: null,
      endMinutes: null,
    },
  ],
  care_coordinator: [
    {
      id: "cc_first_timers",
      title: "Call Sunday first-timers",
      subtitle: "Complete 48-hour warm welcome outreach",
      scheduleLabel: "Mon–Tue",
      activeDays: [1, 2],
      startMinutes: 480,
      endMinutes: 1140,
    },
    {
      id: "cc_sunday_desk",
      title: "Greet newcomers on site",
      subtitle: "Host welcome lounge after service",
      scheduleLabel: "Sun 08:30–14:00",
      activeDays: [7],
      startMinutes: 510,
      endMinutes: 840,
    },
    {
      id: "cc_queue",
      title: "Clear overdue care cases",
      subtitle: "Assign pastoral calls & home visits",
      scheduleLabel: "Daily",
      activeDays: [],
      startMinutes: null,
      endMinutes: null,
    },
    {
      id: "cc_notes",
      title: "Log care follow-up notes",
      subtitle: "Update outcome & prayer needs",
      scheduleLabel: "Daily",
      activeDays: [],
      startMinutes: null,
      endMinutes: null,
    },
  ],
  usher_greeter: [
    {
      id: "ug_sunday_welcome",
      title: "Sanctuary door welcome",
      subtitle: "Greet arrivals & hand visitor cards",
      scheduleLabel: "Sun 07:00–12:30",
      activeDays: [7],
      startMinutes: 420,
      endMinutes: 750,
    },
    {
      id: "ug_midweek_ushers",
      title: "Midweek seating prep",
      subtitle: "Ready sanctuary rows & envelopes",
      scheduleLabel: "Wed 17:00–20:30",
      activeDays: [3],
      startMinutes: 1020,
      endMinutes: 1230,
    },
    {
      id: "ug_visitor_cards",
      title: "Deliver visitor cards",
      subtitle: "Hand filled cards to care desk",
      scheduleLabel: "Daily",
      activeDays: [],
      startMinutes: null,
      endMinutes: null,
    },
  ],
  media_tech: [
    {
      id: "mt_sunday_av",
      title: "Sound & projection check",
      subtitle: "Test mics, slides & livestream audio",
      scheduleLabel: "Sun 06:30–13:00",
      activeDays: [7],
      startMinutes: 390,
      endMinutes: 780,
    },
    {
      id: "mt_midweek_av",
      title: "Midweek AV setup",
      subtitle: "Prepare mics & lyrics deck",
      scheduleLabel: "Wed 17:00–21:00",
      activeDays: [3],
      startMinutes: 1020,
      endMinutes: 1260,
    },
    {
      id: "mt_archive",
      title: "Back up service recording",
      subtitle: "Verify raw audio/video archive upload",
      scheduleLabel: "Daily",
      activeDays: [],
      startMinutes: null,
      endMinutes: null,
    },
  ],
};

function resolveTodayLocalDate(timeZone: string): string {
  try {
    return new Intl.DateTimeFormat("en-CA", {
      timeZone: timeZone || "Africa/Accra",
      year: "numeric",
      month: "2-digit",
      day: "2-digit",
    }).format(new Date());
  } catch {
    return new Date().toISOString().slice(0, 10);
  }
}

function buildActivityChecklistForRole(
  roleCode: string,
  periodKey: string,
  completedIds: Set<string>
) {
  const key = roleCode.trim().toLowerCase();
  const templates = ROLE_TODO_CATALOG[key] || [
    {
      id: "min_sunday_duty",
      title: "Sunday service duty",
      subtitle: "Complete assigned Sunday ministry task",
      scheduleLabel: "Sun 07:00–13:30",
      activeDays: [7],
      startMinutes: 420,
      endMinutes: 810,
    },
    {
      id: "min_midweek_duty",
      title: "Midweek check-in",
      subtitle: "Participate in Wednesday ministry prep",
      scheduleLabel: "Wed 17:00–21:00",
      activeDays: [3],
      startMinutes: 1020,
      endMinutes: 1260,
    },
    {
      id: "min_daily_update",
      title: "Review ministry tasks",
      subtitle: "Keep daily follow-ups & updates current",
      scheduleLabel: "Daily",
      activeDays: [],
      startMinutes: null,
      endMinutes: null,
    },
  ];
  return templates.map((t) => ({
    ...t,
    periodKey,
    completed: completedIds.has(t.id),
  }));
}

// 4. Today Dashboard
app.get("/today", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");

  const selectedBranchId = c.req.query("branchId")?.trim() || null;
  const branchErr = enforceBranchAccess(c, access, selectedBranchId);
  if (branchErr) return branchErr;
  const pool = getPool();
  const [tenantRes, branchesRes, actsRes, careRes, statsRowsRes, financeRowsRes, staffRes, peopleCountRes, todoCompletionsRes] =
    await Promise.all([
      pool.query(
        `SELECT name, default_timezone, default_currency, first_login_setup_completed FROM tenants WHERE id = $1`,
        [access.tenantId]
      ),
      pool.query(
        `SELECT id, name, code, currency, branch_pastor_uid, branch_pastor_name
         FROM branches WHERE tenant_id = $1 ORDER BY is_primary DESC, created_at ASC`,
        [access.tenantId]
      ),
      pool.query(
        `SELECT id, branch_id AS "branchId", title, activity_type AS "activityType", mode,
                service_date_local AS "serviceDateLocal", local_start_time AS "localStartTime",
                local_closing_time AS "localClosingTime", status
         FROM activities WHERE tenant_id = $1 ORDER BY service_date_local DESC LIMIT 20`,
        [access.tenantId]
      ),
      pool.query(
        `SELECT id, branch_id AS "branchId", person_name AS "personName", bucket, status, deadline_at AS "deadlineAt", notes
         FROM care_cases WHERE tenant_id = $1 AND status = 'open' ORDER BY created_at DESC LIMIT 25`,
        [access.tenantId]
      ),
      pool.query(
        `SELECT ss.id, ss.activity_id AS "activityId", ss.service_date_local AS "serviceDateLocal",
                ss.attendees_above_12 AS "attendeesAbove12", ss.attendees_below_12 AS "attendeesBelow12",
                ss.total_attendance AS "totalAttendance", ss.new_converts_count AS "newConvertsCount",
                ss.first_timers_count AS "firstTimersCount", ss.tithe_amount AS "titheAmount",
                ss.offering_amount AS "offeringAmount",
                a.branch_id AS "branchId", COALESCE(a.activity_type, 'sunday_service') AS "activityType",
                a.title AS "activityTitle"
         FROM service_stats ss
         LEFT JOIN activities a ON a.id = ss.activity_id
         WHERE ss.tenant_id = $1
         ORDER BY ss.service_date_local ASC`,
        [access.tenantId]
      ),
      pool.query(
        `SELECT id, branch_id AS "branchId", entry_kind AS "entryKind",
                COALESCE(category, 'general') AS category,
                COALESCE(payment_method, 'cash') AS "paymentMethod",
                currency, amount_minor AS "amountMinor", status,
                transaction_date AS "transactionDate", description,
                COALESCE(is_inter_branch, FALSE) AS "isInterBranch"
         FROM finance_entries
         WHERE tenant_id = $1 AND status != 'rejected'
         ORDER BY transaction_date ASC, created_at ASC`,
        [access.tenantId]
      ),
      pool.query(
        `SELECT user_uid, display_name, email, roles FROM tenant_memberships WHERE tenant_id = $1`,
        [access.tenantId]
      ),
      pool.query(`SELECT COUNT(*)::int AS total FROM people WHERE tenant_id = $1`, [access.tenantId]),
      pool
        .query(
          `SELECT item_id, period_key, completed FROM role_todo_completions
           WHERE tenant_id = $1 AND user_uid = $2 AND completed = TRUE`,
          [access.tenantId, user.uid]
        )
        .catch(() => ({
          rows: [] as Array<{ item_id: string; period_key: string; completed: boolean }>,
        })),
    ]);

  const t = tenantRes.rows[0];
  const defaultCurrency = String(t?.default_currency || "GHS");
  const primaryBranch = branchesRes.rows[0] || null;
  const branchNameById = new Map<string, string>(
    branchesRes.rows.map((b) => [String(b.id), String(b.name || "Main Campus")])
  );

  const normalizedStats = statsRowsRes.rows
    .map((r) => ({
      serviceDateLocal: String(r.serviceDateLocal || ""),
      attendeesAbove12: Number(r.attendeesAbove12 || 0),
      attendeesBelow12: Number(r.attendeesBelow12 || 0),
      totalAttendance: Number(r.totalAttendance || 0),
      newConvertsCount: Number(r.newConvertsCount || 0),
      firstTimersCount: Number(r.firstTimersCount || 0),
      titheAmount: Number(r.titheAmount || 0),
      offeringAmount: Number(r.offeringAmount || 0),
      offeringTotal: Number(r.offeringAmount || 0) + Number(r.titheAmount || 0),
      branchId: r.branchId ? String(r.branchId) : primaryBranch?.id ? String(primaryBranch.id) : null,
      activityType: String(r.activityType || "sunday_service"),
    }))
    .filter(
      (s) =>
        s.totalAttendance > 0 ||
        s.attendeesAbove12 > 0 ||
        s.attendeesBelow12 > 0 ||
        s.offeringTotal > 0 ||
        s.firstTimersCount > 0 ||
        s.newConvertsCount > 0
    );

  const normalizedFinance = financeRowsRes.rows.map((r) => ({
    id: String(r.id),
    branchId: r.branchId ? String(r.branchId) : primaryBranch?.id ? String(primaryBranch.id) : null,
    entryKind: String(r.entryKind || "income"),
    category: String(r.category || "general"),
    paymentMethod: String(r.paymentMethod || "cash"),
    currency: String(r.currency || defaultCurrency),
    amountMinor: Number(r.amountMinor || 0),
    status: String(r.status || "posted"),
    transactionDate: String(r.transactionDate || ""),
    description: String(r.description || ""),
    isInterBranch: Boolean(r.isInterBranch),
  }));

  const scopedStats = selectedBranchId
    ? normalizedStats.filter((s) => s.branchId === selectedBranchId)
    : normalizedStats;

  const scopedFinance = selectedBranchId
    ? normalizedFinance.filter((f) => f.branchId === selectedBranchId)
    : normalizedFinance;

  const isMidweek = (type: string) =>
    type === "midweek_service" || type === "prayer_meeting" || type === "bible_study";
  const isSpecial = (type: string) => type === "special_service" || type === "conference" || type === "revival";

  const sundayStats = scopedStats.filter(
    (s) => s.activityType === "sunday_service" || (!isMidweek(s.activityType) && !isSpecial(s.activityType))
  );
  const midweekStats = scopedStats.filter((s) => isMidweek(s.activityType));
  const specialStats = scopedStats.filter((s) => isSpecial(s.activityType));
  const prayerStats = scopedStats.filter((s) => s.activityType === "prayer_meeting");
  const outreachStats = scopedStats.filter((s) => s.activityType === "outreach");
  const rehearsalStats = scopedStats.filter(
    (s) => s.activityType === "rehearsals" || s.activityType === "choir_rehearsal"
  );

  const weeklyMap = new Map<string, { totalAttendance: number; offeringTotal: number }>();
  for (const s of scopedStats) {
    const curr = weeklyMap.get(s.serviceDateLocal) || { totalAttendance: 0, offeringTotal: 0 };
    curr.totalAttendance += s.totalAttendance;
    curr.offeringTotal += s.offeringTotal;
    weeklyMap.set(s.serviceDateLocal, curr);
  }
  const weeklyRows = Array.from(weeklyMap.entries()).map(([serviceDateLocal, val]) => ({
    serviceDateLocal,
    totalAttendance: val.totalAttendance,
    offeringTotal: val.offeringTotal,
  }));

  // Sunday School attendance is tracked via attendees_below_12 across services
  const sundaySchoolMap = new Map<string, number>();
  for (const s of scopedStats) {
    if (
      s.activityType === "sunday_service" ||
      (!isMidweek(s.activityType) && !isSpecial(s.activityType)) ||
      s.attendeesBelow12 > 0
    ) {
      sundaySchoolMap.set(
        s.serviceDateLocal,
        (sundaySchoolMap.get(s.serviceDateLocal) || 0) + s.attendeesBelow12
      );
    }
  }
  const sundaySchoolRows = Array.from(sundaySchoolMap.entries()).map(
    ([serviceDateLocal, totalAttendance]) => ({
      serviceDateLocal,
      totalAttendance,
    })
  );
  const sundaySchoolBase = buildAttendanceSeriesSummary(sundaySchoolRows);
  const sundaySchoolTotal = sundaySchoolBase.total;

  const uniqueAtt = scopedStats.reduce((sum, s) => sum + s.totalAttendance, 0);
  const sundaySchoolSeries = {
    ...sundaySchoolBase,
    shareOfAttendancePercent:
      uniqueAtt > 0 ? Number(((sundaySchoolTotal / uniqueAtt) * 100).toFixed(1)) : 0,
  };
  const totalOffMajor = scopedStats.reduce((sum, s) => sum + s.offeringTotal, 0);
  const totalFirstTimers = scopedStats.reduce((sum, s) => sum + s.firstTimersCount, 0);
  const totalNewConverts = scopedStats.reduce((sum, s) => sum + s.newConvertsCount, 0);

  const selectedBranch = selectedBranchId
    ? branchesRes.rows.find((b) => String(b.id) === selectedBranchId)
    : null;
  const activeCurrency = String(selectedBranch?.currency || defaultCurrency);
  const scopeLabel = selectedBranch ? String(selectedBranch.name) : "All Branches";

  // Build real Expense series & category breakdown from finance_entries
  const scopedExpenses = scopedFinance.filter((f) => f.entryKind === "expense" && f.status === "posted");
  const scopedLedgerIncome = scopedFinance.filter(
    (f) => f.entryKind === "income" && f.status === "posted" && !f.isInterBranch
  );

  const expenseByDateMap = new Map<string, number>();
  const expenseByCategoryMap = new Map<string, { totalMinor: number; count: number }>();
  for (const exp of scopedExpenses) {
    const d = exp.transactionDate || new Date().toISOString().slice(0, 10);
    expenseByDateMap.set(d, (expenseByDateMap.get(d) || 0) + exp.amountMinor);
    const cat = exp.category || "general";
    const cur = expenseByCategoryMap.get(cat) || { totalMinor: 0, count: 0 };
    cur.totalMinor += exp.amountMinor;
    cur.count += 1;
    expenseByCategoryMap.set(cat, cur);
  }

  const totalExpenseMinor = scopedExpenses.reduce((acc, e) => acc + e.amountMinor, 0);
  const ledgerIncomeMinor = scopedLedgerIncome.reduce((acc, i) => acc + i.amountMinor, 0);
  const serviceOfferingMinor = Math.round(totalOffMajor * 100);
  const totalIncomeMinor = serviceOfferingMinor + ledgerIncomeMinor;
  const netSurplusMinor = totalIncomeMinor - totalExpenseMinor;

  const expensePoints = Array.from(expenseByDateMap.entries())
    .sort((a, b) => a[0].localeCompare(b[0]))
    .map(([label, minor]) => ({ label, value: Number((minor / 100).toFixed(2)) }));

  const expenseByCategory = Array.from(expenseByCategoryMap.entries())
    .map(([category, info]) => ({
      category,
      label: formatCategoryLabel(category),
      totalMinor: info.totalMinor,
      count: info.count,
      sharePercent:
        totalExpenseMinor > 0 ? Number(((info.totalMinor / totalExpenseMinor) * 100).toFixed(1)) : 0,
    }))
    .sort((a, b) => b.totalMinor - a.totalMinor);

  const expenseSeries = {
    currency: activeCurrency,
    totalMinor: totalExpenseMinor,
    averageMinor: expensePoints.length ? Math.round(totalExpenseMinor / expensePoints.length) : 0,
    deltaPercent: computeDeltaPercent(expensePoints.map((p) => p.value)),
    entryCount: scopedExpenses.length,
    points: expensePoints,
    byCategory: expenseByCategory,
    recentExpenses: [...scopedExpenses]
      .reverse()
      .slice(0, 6)
      .map((e) => ({
        id: e.id,
        description: e.description,
        category: e.category,
        categoryLabel: formatCategoryLabel(e.category),
        paymentMethod: e.paymentMethod,
        amountMinor: e.amountMinor,
        currency: e.currency,
        transactionDate: e.transactionDate,
      })),
  };

  // Compute Church Performance Analysis strictly from Postgres data
  const orderedAttendanceVals = weeklyRows
    .sort((a, b) => a.serviceDateLocal.localeCompare(b.serviceDateLocal))
    .map((r) => r.totalAttendance);
  const orderedOfferingVals = weeklyRows
    .sort((a, b) => a.serviceDateLocal.localeCompare(b.serviceDateLocal))
    .map((r) => r.offeringTotal);

  const attendanceGrowthPercent = computeHalfGrowthPercent(orderedAttendanceVals);
  const offeringGrowthPercent = computeHalfGrowthPercent(orderedOfferingVals);
  const expenseRatioPercent =
    totalIncomeMinor > 0 ? Number(((totalExpenseMinor / totalIncomeMinor) * 100).toFixed(1)) : null;
  const givingPerAttendeeMinor = uniqueAtt > 0 ? Math.round(totalIncomeMinor / uniqueAtt) : 0;

  const expectedReports = Math.max(scopedStats.length, actsRes.rows.length);
  const reportingRatePercent =
    expectedReports > 0 ? Math.min(100, Math.round((scopedStats.length / expectedReports) * 100)) : 0;

  const careOverdueCount = careRes.rows.filter(
    (cr) => cr.deadlineAt && new Date(String(cr.deadlineAt)).getTime() < Date.now()
  ).length;
  const followedUpCount = Math.max(0, totalFirstTimers - careRes.rows.length);
  const firstTimerFollowUpRatePercent =
    totalFirstTimers > 0
      ? Math.min(100, Math.round((followedUpCount / totalFirstTimers) * 100))
      : careRes.rows.length === 0
      ? 100
      : 0;

  const hasAnyPerformanceData =
    scopedStats.length > 0 || scopedExpenses.length > 0 || scopedLedgerIncome.length > 0;

  const attendanceScore = !scopedStats.length
    ? 0
    : attendanceGrowthPercent === null
    ? 70
    : Math.max(20, Math.min(100, Math.round(75 + attendanceGrowthPercent * 1.5)));

  const stewardshipScore =
    totalIncomeMinor === 0 && totalExpenseMinor === 0
      ? 0
      : expenseRatioPercent === null
      ? totalIncomeMinor > 0
        ? 75
        : 40
      : expenseRatioPercent <= 65
      ? 92
      : expenseRatioPercent <= 80
      ? 78
      : expenseRatioPercent <= 95
      ? 58
      : 35;

  const discipleshipScore =
    totalFirstTimers === 0 && careRes.rows.length === 0
      ? scopedStats.length > 0
        ? 65
        : 0
      : Math.max(25, Math.min(100, Math.round(firstTimerFollowUpRatePercent - careOverdueCount * 8)));

  const reportingScore = reportingRatePercent;

  const overallScore = hasAnyPerformanceData
    ? Math.round(
        attendanceScore * 0.3 +
          stewardshipScore * 0.3 +
          discipleshipScore * 0.2 +
          reportingScore * 0.2
      )
    : null;

  const healthStatus =
    overallScore === null
      ? "Getting Started"
      : overallScore >= 80
      ? "Thriving"
      : overallScore >= 65
      ? "Healthy"
      : overallScore >= 50
      ? "Steady"
      : "Needs Attention";

  const performanceInsights: Array<{
    id: string;
    severity: "positive" | "info" | "warning" | "critical";
    title: string;
    detail: string;
    deepLinkRoute: string;
  }> = [];

  if (!hasAnyPerformanceData) {
    performanceInsights.push({
      id: "insight-start-logging",
      severity: "info",
      title: "Record service stats and expenses to activate full performance analytics",
      detail:
        "Upload your Excel/CSV attendance sheet or record your first Sunday service and expense entry to calculate real church health scores.",
      deepLinkRoute: "/activities",
    });
  } else {
    if (attendanceGrowthPercent !== null) {
      if (attendanceGrowthPercent >= 5) {
        performanceInsights.push({
          id: "insight-att-growth",
          severity: "positive",
          title: `Attendance grew by +${attendanceGrowthPercent}% across recent services`,
          detail:
            "Congregation momentum is positive. Reinforce first-timer follow-up and small-group onboarding to retain new worshippers.",
          deepLinkRoute: "/activities",
        });
      } else if (attendanceGrowthPercent <= -8) {
        performanceInsights.push({
          id: "insight-att-dip",
          severity: "warning",
          title: `Attendance dipped by ${attendanceGrowthPercent}% compared to earlier services`,
          detail:
            "Review midweek engagement, check absentee follow-ups in Care, and coordinate with branch leaders.",
          deepLinkRoute: "/care",
        });
      }
    }

    if (totalExpenseMinor === 0) {
      performanceInsights.push({
        id: "insight-log-expenses",
        severity: "info",
        title: "No church expenses logged yet",
        detail:
          "Start recording utilities, rent, outreach, and ministry expenses so Net Balance and Expense Ratio reflect true stewardship.",
        deepLinkRoute: "/finance",
      });
    } else if (expenseRatioPercent !== null) {
      if (expenseRatioPercent > 85) {
        performanceInsights.push({
          id: "insight-high-expense-ratio",
          severity: "critical",
          title: `Expense ratio is high at ${expenseRatioPercent}% of income`,
          detail: `Expenses (${activeCurrency} ${(totalExpenseMinor / 100).toFixed(2)}) are close to or exceeding total income (${activeCurrency} ${(totalIncomeMinor / 100).toFixed(2)}). Review top categories in Finance.`,
          deepLinkRoute: "/finance",
        });
      } else {
        performanceInsights.push({
          id: "insight-healthy-surplus",
          severity: "positive",
          title: `Healthy financial margin (${expenseRatioPercent}% expense-to-income ratio)`,
          detail: `Net surplus is ${activeCurrency} ${(netSurplusMinor / 100).toFixed(2)} across ${scopedStats.length} service records and ${scopedExpenses.length} expense entries.`,
          deepLinkRoute: "/finance",
        });
      }
    }

    if (careOverdueCount > 0) {
      performanceInsights.push({
        id: "insight-care-overdue",
        severity: "warning",
        title: `${careOverdueCount} pastoral care follow-up${careOverdueCount === 1 ? "" : "s"} overdue`,
        detail: "Assign follow-up calls so first-timers and members needing care receive timely support.",
        deepLinkRoute: "/care",
      });
    }
  }

  const churchPerformance = {
    overallScore,
    healthStatus,
    currency: activeCurrency,
    totalIncomeMinor,
    serviceOfferingMinor,
    ledgerIncomeMinor,
    totalExpenseMinor,
    netSurplusMinor,
    expenseRatioPercent,
    givingPerAttendeeMinor,
    attendanceGrowthPercent,
    offeringGrowthPercent,
    firstTimerFollowUpRatePercent,
    reportingRatePercent,
    totalMembersCount: Number(peopleCountRes.rows[0]?.total || 0),
    totalServicesRecorded: scopedStats.length,
    totalExpenseEntries: scopedExpenses.length,
    pillars: [
      {
        key: "attendance",
        label: "Attendance Momentum",
        score: attendanceScore,
        metricValue:
          attendanceGrowthPercent !== null
            ? `${attendanceGrowthPercent >= 0 ? "+" : ""}${attendanceGrowthPercent}%`
            : `${scopedStats.length} services`,
        summary:
          scopedStats.length > 0
            ? `Avg ${Math.round(uniqueAtt / scopedStats.length)} attendees per recorded service`
            : "Record services to track attendance momentum",
      },
      {
        key: "stewardship",
        label: "Financial Stewardship",
        score: stewardshipScore,
        metricValue:
          expenseRatioPercent !== null
            ? `${expenseRatioPercent}% spent`
            : totalIncomeMinor > 0
            ? "No expenses logged"
            : "No entries",
        summary: `Net balance ${activeCurrency} ${(netSurplusMinor / 100).toFixed(2)}`,
      },
      {
        key: "discipleship",
        label: "Discipleship & Care",
        score: discipleshipScore,
        metricValue: `${totalFirstTimers} first-timers · ${totalNewConverts} converts`,
        summary:
          careRes.rows.length > 0
            ? `${careRes.rows.length} open care case${careRes.rows.length === 1 ? "" : "s"}`
            : "All care follow-ups caught up",
      },
      {
        key: "reporting",
        label: "Reporting Discipline",
        score: reportingScore,
        metricValue: `${reportingRatePercent}%`,
        summary: `${scopedStats.length} of ${expectedReports} scheduled services reported`,
      },
    ],
    insights: performanceInsights,
  };

  const branchComparison = branchesRes.rows.map((b) => {
    const bId = String(b.id);
    const bStats = normalizedStats.filter((s) => s.branchId === bId);
    const bSunday = bStats.filter(
      (s) => s.activityType === "sunday_service" || (!isMidweek(s.activityType) && !isSpecial(s.activityType))
    );
    const bMidweek = bStats.filter((s) => isMidweek(s.activityType));
    const bCare = careRes.rows.filter((cr) => !cr.branchId || String(cr.branchId) === bId);
    const bIncomeMinor = normalizedFinance
      .filter((fr) => fr.branchId === bId && fr.entryKind === "income" && fr.status === "posted" && !fr.isInterBranch)
      .reduce((acc, fr) => acc + fr.amountMinor, 0);
    const bExpenseMinor = normalizedFinance
      .filter((fr) => fr.branchId === bId && fr.entryKind === "expense" && fr.status === "posted")
      .reduce((acc, fr) => acc + fr.amountMinor, 0);

    const sundayAvg = bSunday.length
      ? Math.round(bSunday.reduce((acc, r) => acc + r.totalAttendance, 0) / bSunday.length)
      : 0;
    const sundaySchoolAvg = bSunday.length
      ? Math.round(bSunday.reduce((acc, r) => acc + r.attendeesBelow12, 0) / bSunday.length)
      : 0;
    const sundaySchoolLatest = bSunday.length ? bSunday[bSunday.length - 1].attendeesBelow12 : 0;
    const midweekAvg = bMidweek.length
      ? Math.round(bMidweek.reduce((acc, r) => acc + r.totalAttendance, 0) / bMidweek.length)
      : 0;
    const latestAtt = bStats.length ? bStats[bStats.length - 1].totalAttendance : 0;

    return {
      branchId: bId,
      branchName: b.name,
      branchCode: b.code,
      responsiblePastorName: b.branch_pastor_name || user.displayName || "Assigned Pastor",
      attendanceCurrent: latestAtt,
      sundayAttendanceAvg: sundayAvg,
      sundaySchoolAvg,
      sundaySchoolLatest,
      midweekAttendanceAvg: midweekAvg,
      sundayOfferingsMinor: Math.round(bSunday.reduce((acc, r) => acc + r.offeringTotal, 0) * 100),
      midweekOfferingsMinor: Math.round(bMidweek.reduce((acc, r) => acc + r.offeringTotal, 0) * 100),
      financePostedIncomeMinor: bIncomeMinor,
      financePostedExpenseMinor: bExpenseMinor,
      firstTimersCount: bStats.reduce((acc, r) => acc + r.firstTimersCount, 0),
      followUpDueCount: bCare.length,
      carePendingCount: bCare.length,
      workAssignedCount: 0,
      workCompletedCount: 0,
      workOverdueCount: 0,
      currency: b.currency || defaultCurrency,
    };
  });

  const membersNeedingCare = careRes.rows.map((cr) => ({
    personName: cr.personName,
    leaderName: primaryBranch?.branch_pastor_name || user.displayName || "Pastoral Care",
    groupName: cr.bucket === "first_timer_48h" ? "First Timers" : "Care Queue",
    branchName: cr.branchId ? branchNameById.get(String(cr.branchId)) || "Main Campus" : "Main Campus",
    reason: cr.notes || cr.bucket || "Follow-up needed",
    location: cr.branchId ? branchNameById.get(String(cr.branchId)) || "" : "",
    phone: "",
  }));

  const workerAccountability = staffRes.rows.map((s) => ({
    uid: s.user_uid,
    displayName: s.display_name || s.email,
    roles: Array.isArray(s.roles) ? s.roles : [],
    assignedCount: 0,
    completedCount: 0,
    overdueCount: 0,
  }));

  const recommendations = performanceInsights.map((ins) => ({
    title: ins.title,
    summary: ins.detail,
    severity: ins.severity,
    deepLinkRoute: ins.deepLinkRoute,
  }));

  const analyticalDiagnostics = performanceInsights
    .filter((ins) => ins.severity === "warning" || ins.severity === "critical")
    .map((ins) => ({
      title: ins.title,
      detail: ins.detail,
      severity: ins.severity,
      suggestion: ins.detail,
      deepLinkRoute: ins.deepLinkRoute,
    }));

  const roles = access.authCtx.roles;
  const isSenior = isSeniorPastorOrOwner(access.authCtx);
  const primaryRole = roles[0] || "member";
  const isOversightRole = isSenior || roles.includes("branch_pastor");
  const canAccessFinance = hasAnyRole(access.authCtx, ROLE_GROUPS.FINANCE_VIEW);
  const canApproveFinance = canAccessFinance;

  const periodLabel = scopedStats.length
    ? `${scopedStats[0].serviceDateLocal} – ${scopedStats[scopedStats.length - 1].serviceDateLocal}`
    : "Last 30 days";

  const todayLocalDate = resolveTodayLocalDate(String(t?.default_timezone || "Africa/Accra"));
  const completedTodoIds = new Set<string>(
    todoCompletionsRes.rows
      .filter((r) => Boolean(r.completed) && String(r.period_key || "") === todayLocalDate)
      .map((r) => String(r.item_id || ""))
  );
  const todoRoleKey = roles.includes("branch_pastor")
    ? "branch_pastor"
    : roles.includes("sunday_school_pastor")
    ? "sunday_school_pastor"
    : primaryRole;
  const activityChecklist = buildActivityChecklistForRole(
    todoRoleKey,
    todayLocalDate,
    completedTodoIds
  );

  let roleDashboard: Record<string, unknown> | undefined;
  if (!isOversightRole) {
    if (roles.includes("sunday_school_pastor") || primaryRole === "sunday_school_pastor") {
      const ssAvg = sundaySchoolSeries.average;
      const ssLatest = sundaySchoolSeries.latest;
      const ssTotal = sundaySchoolSeries.total;
      const ssShare = sundaySchoolSeries.shareOfAttendancePercent;
      const ssCount = sundaySchoolRows.length;

      roleDashboard = {
        actorSummary: {
          primaryRole: "sunday_school_pastor",
          allRoles: roles,
          scopeLabel,
          reportingPeriod: periodLabel,
        },
        activityChecklist,
        sundaySchoolSeries,
        primaryFocus: {
          title:
            ssCount > 0
              ? `Sunday School Avg: ${ssAvg} Children (${ssShare}% of congregation)`
              : "Record Children's Attendance (Under 12)",
          subtitle:
            ssCount > 0
              ? `Latest service: ${ssLatest} children · Total cumulative attendance: ${ssTotal} across ${ssCount} Sunday records.`
              : "Log your first Sunday School attendance or upload a CSV/XLSX sheet to start tracking children's growth.",
          statusLabel: ssCount > 0 ? "ACTIVE" : "READY",
          deepLinkRoute: "/activities",
          actionLabel: "Open Sunday School Activities",
        },
        performance: {
          assignedCount: ssCount,
          completedOnTimeCount: ssCount,
          overdueCount: careOverdueCount,
          statusLabel: careOverdueCount > 0 ? "Overdue" : (ssCount > 0 ? "On track" : "No assignment"),
          summaryLine:
            ssCount > 0
              ? `Tracking ${ssCount} Sunday School sessions (${ssLatest} children in latest service).`
              : "No Sunday School stats recorded yet.",
        },
        needsAttention: careRes.rows.slice(0, 5).map((cr) => ({
          title: cr.personName,
          ownerName: user.displayName || "Sunday School Pastor",
          status:
            cr.deadlineAt && new Date(String(cr.deadlineAt)).getTime() < Date.now()
              ? "overdue"
              : "due_soon",
          deepLinkRoute: `/care/${cr.id}`,
          actionLabel: "Follow Up",
        })),
        totalAttentionCount: careRes.rows.length,
        viewAllRoute: "/care",
        upcomingAndTools: [
          {
            title: "Record Sunday School Attendance (Under 12)",
            subtitle: "Update weekly children's headcounts & first-timers",
            deepLinkRoute: "/activities",
          },
          {
            title: "Children's Ministry Classes & Groups",
            subtitle: "Manage teachers, age classes & membership",
            deepLinkRoute: "/groups",
          },
          {
            title: "Family & Children Follow-Up",
            subtitle: `${careRes.rows.length} open care case${careRes.rows.length === 1 ? "" : "s"}`,
            deepLinkRoute: "/care",
          },
          {
            title: "Broadcast to Teachers & Parents",
            subtitle: "Send Sunday School notices and schedules",
            deepLinkRoute: "/messages/broadcast",
          },
        ],
        suggestions:
          ssCount > 0
            ? [
                {
                  title: `Sunday School averages ${ssAvg} children (${ssShare}% of church)`,
                  observation: `Latest Sunday recorded ${ssLatest} attendees under age 12 across ${ssCount} services.`,
                  evidenceCompleteness: "Complete",
                  evidence: `Delta vs prior session: ${sundaySchoolSeries.deltaPercent ?? 0}%`,
                  proposedAction:
                    "Open Sunday School Activities to record this week's classes or follow up with new children in Care.",
                  deepLinkRoute: "/activities",
                  deepLinkLabel: "Open Activities",
                },
              ]
            : [
                {
                  title: "Start logging Sunday School attendance",
                  observation: "No attendees under age 12 have been recorded yet for this workspace.",
                  evidenceCompleteness: "Pending",
                  evidence: "0 recorded sessions",
                  proposedAction: "Open Activities and record Attendees Below 12 on Sunday Service stats.",
                  deepLinkRoute: "/activities",
                  deepLinkLabel: "Record Attendance",
                },
              ],
      };
    } else {
      roleDashboard = {
        actorSummary: {
          primaryRole,
          allRoles: roles,
          scopeLabel,
          reportingPeriod: periodLabel,
        },
        activityChecklist,
        primaryFocus: {
          title:
            actsRes.rows.length > 0
              ? `Next Scheduled Activity: ${actsRes.rows[0].title}`
              : "View Scheduled Services & Tasks",
          subtitle:
            actsRes.rows.length > 0
              ? `${actsRes.rows[0].serviceDateLocal} · ${actsRes.rows[0].activityType}`
              : "No upcoming activities scheduled yet.",
          statusLabel: "READY",
          deepLinkRoute:
            primaryRole === "finance_officer"
              ? "/finance"
              : primaryRole === "member"
              ? "/activities"
              : "/activities",
          actionLabel: primaryRole === "finance_officer" ? "Open Finance" : "Open Activities",
        },
        performance: {
          assignedCount: actsRes.rows.length,
          completedOnTimeCount: actsRes.rows.filter((a) => a.status === "completed").length,
          overdueCount: careOverdueCount,
          statusLabel: actsRes.rows.length > 0 ? "On track" : "No assignment",
          summaryLine: `${actsRes.rows.length} workspace activities recorded.`,
        },
        needsAttention:
          primaryRole === "member"
            ? constEmptyList()
            : careRes.rows.slice(0, 5).map((cr) => ({
                title: cr.personName,
                ownerName: user.displayName || primaryRole,
                status: "due_soon",
                deepLinkRoute: `/care/${cr.id}`,
                actionLabel: "Open",
              })),
        totalAttentionCount: primaryRole === "member" ? 0 : careRes.rows.length,
        viewAllRoute: primaryRole === "finance_officer" ? "/finance" : "/activities",
        upcomingAndTools: [
          {
            title: "Activities & Services",
            subtitle: `${actsRes.rows.length} recent schedule item${actsRes.rows.length === 1 ? "" : "s"}`,
            deepLinkRoute: "/activities",
          },
          ifTool(canAccessFinance, {
            title: "Finance & Expenses",
            subtitle: `Income ${activeCurrency} ${(totalIncomeMinor / 100).toFixed(2)}`,
            deepLinkRoute: "/finance",
          }),
        ].filter(Boolean),
        suggestions: [],
      };
    }
  }

  return c.json({
    tenantName: t?.name || "Church Workspace",
    branchTimezone: t?.default_timezone || "Africa/Accra",
    dataAsOfUtc: new Date().toISOString(),
    unreadNotificationsCount: 0,
    canApproveFinance,
    firstLoginSetupCompleted: Boolean(t?.first_login_setup_completed),
    activityChecklistRole: todoRoleKey,
    activityChecklist,
    assignedServiceTasks: [],
    serviceReportOversight: [],
    urgentCareQueue: isOversightRole || roles.includes("sunday_school_pastor") || roles.includes("group_leader") || roles.includes("co_leader")
      ? careRes.rows
      : [],
    upcomingActivities: actsRes.rows,
    metrics: {
      uniqueAttendance: {
        metricId: "unique_attendance",
        displayName: "Total Recorded Attendance",
        numerator: uniqueAtt,
        displaySummary: `${uniqueAtt} total attendance recorded`,
        completenessStatus: scopedStats.length > 0 ? "complete" : "empty",
        incompleteReasons: scopedStats.length > 0 ? [] : ["No service stats recorded yet"],
        disclosures: {},
        dataAsOfUtc: new Date().toISOString(),
        branchTimezone: t?.default_timezone || "Africa/Accra",
        drilldownRoute: "/activities",
      },
      ...(canAccessFinance
        ? {
            financeSummary: {
              metricId: "finance_summary",
              displayName: "Net Church Balance",
              numerator: netSurplusMinor,
              displaySummary: `${activeCurrency} ${(totalIncomeMinor / 100).toFixed(2)} income · ${activeCurrency} ${(totalExpenseMinor / 100).toFixed(2)} expenses`,
              completenessStatus: hasAnyPerformanceData ? "complete" : "empty",
              incompleteReasons: hasAnyPerformanceData ? [] : ["No finance or service offering records yet"],
              disclosures: { byCurrency: [] },
              dataAsOfUtc: new Date().toISOString(),
              branchTimezone: t?.default_timezone || "Africa/Accra",
              drilldownRoute: "/finance",
            },
          }
        : {}),
    },
    ...(isOversightRole
      ? {
          pastoralOversight: {
            isSeniorPastor: isSenior,
            branchCount: branchesRes.rows.length,
            overview: {
              churchName: t?.name || "Church Workspace",
              scopeLabel,
              reportingPeriod: scopedStats.length
                ? `${scopedStats[0].serviceDateLocal} – ${scopedStats[scopedStats.length - 1].serviceDateLocal}`
                : "No reports yet",
              reportingCompleteness: {
                statusLabel: scopedStats.length > 0 ? "Up to date" : "Awaiting data",
                reportedCount: scopedStats.length,
                expectedCount: expectedReports,
              },
              attendanceSeries: {
                sunday_service: buildAttendanceSeriesSummary(sundayStats),
                sunday_school: sundaySchoolSeries,
                midweek_service: buildAttendanceSeriesSummary(midweekStats),
                special_service: buildAttendanceSeriesSummary(specialStats),
                total_weekly: buildAttendanceSeriesSummary(weeklyRows),
                prayer_meeting: buildAttendanceSeriesSummary(prayerStats),
                outreach: buildAttendanceSeriesSummary(outreachStats),
                rehearsals: buildAttendanceSeriesSummary(rehearsalStats),
              },
              offeringSeries: {
                sunday_offerings: buildOfferingSeriesSummary(sundayStats, activeCurrency),
                midweek_offerings: buildOfferingSeriesSummary(midweekStats, activeCurrency),
                weekly_offerings: buildOfferingSeriesSummary(weeklyRows, activeCurrency),
                special_offerings: buildOfferingSeriesSummary(specialStats, activeCurrency),
                total_offerings: buildOfferingSeriesSummary(weeklyRows, activeCurrency),
              },
              expenseSeries,
              churchPerformance,
              firstTimers: {
                totalCount: totalFirstTimers,
                newConvertsCount: totalNewConverts,
                followedUpOnTimeCount: followedUpCount,
                overdueCount: careOverdueCount,
              },
              work: {
                assignedCount: actsRes.rows.length,
                completedOnTimeCount: actsRes.rows.filter((a) => a.status === "completed").length,
                overdueCount: 0,
                blockedCount: 0,
              },
            },
            expenseSeries,
            churchPerformance,
            branchComparison,
            membersNeedingCare,
            workerAccountability,
            recommendations,
            analyticalDiagnostics,
            ...(!isSenior ? { activityChecklist } : {}),
          },
        }
      : { roleDashboard }),
  });
});

app.post("/today/todos/toggle", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");

  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const itemId = String(body.itemId || "").trim();
  const periodKey = String(body.periodKey || "").trim();
  const roleCode = String(body.roleCode || "member").trim();
  const completed = Boolean(body.completed);

  if (!itemId || !periodKey) {
    return errorJson(c, 400, "VALIDATION_ERROR", "itemId and periodKey are required.");
  }

  const pool = getPool();
  await pool.query(
    `INSERT INTO role_todo_completions (tenant_id, user_uid, role_code, item_id, period_key, completed, completed_at)
     VALUES ($1, $2, $3, $4, $5, $6, NOW())
     ON CONFLICT (tenant_id, user_uid, item_id, period_key)
     DO UPDATE SET completed = EXCLUDED.completed, completed_at = NOW()`,
    [access.tenantId, user.uid, roleCode, itemId, periodKey, completed]
  );

  return c.json({ ok: true, itemId, periodKey, completed });
});

function constEmptyList(): Array<Record<string, unknown>> {
  return [];
}

function ifTool(
  cond: boolean,
  val: Record<string, unknown>
): Record<string, unknown> | null {
  return cond ? val : null;
}

// 5. People
app.get("/people", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");

  const pool = getPool();
  if (!hasAnyRole(access.authCtx, ROLE_GROUPS.PEOPLE_DIRECTORY)) {
    // Least privilege: regular members / finance-only users only see their own profile if present
    const { rows } = await pool.query(
      `SELECT id, primary_branch_id AS "primaryBranchId", full_name AS "fullName",
              phone_e164 AS "phoneE164", email, membership_stage AS "membershipStage",
              participation_status AS "participationStatus"
       FROM people WHERE tenant_id = $1 AND LOWER(COALESCE(email, '')) = LOWER($2) LIMIT 1`,
      [access.tenantId, user.email]
    );
    return c.json({ people: rows });
  }

  const isSenior = isSeniorPastorOrOwner(access.authCtx);
  const { rows } = isSenior
    ? await pool.query(
        `SELECT id, primary_branch_id AS "primaryBranchId", full_name AS "fullName",
                phone_e164 AS "phoneE164", email, membership_stage AS "membershipStage",
                participation_status AS "participationStatus"
         FROM people WHERE tenant_id = $1 ORDER BY created_at DESC LIMIT 250`,
        [access.tenantId]
      )
    : await pool.query(
        `SELECT id, primary_branch_id AS "primaryBranchId", full_name AS "fullName",
                phone_e164 AS "phoneE164", email, membership_stage AS "membershipStage",
                participation_status AS "participationStatus"
         FROM people
         WHERE tenant_id = $1
           AND (primary_branch_id IS NULL OR primary_branch_id = ANY($2::uuid[]))
         ORDER BY created_at DESC LIMIT 250`,
        [access.tenantId, access.authCtx.authorizedBranchIds]
      );
  return c.json({ people: rows });
});

app.post("/people", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.PEOPLE_WRITE, "You do not have permission to add people.");
  if (roleErr) return roleErr;

  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const primaryBranchId = body.primaryBranchId && UUID_REGEX.test(String(body.primaryBranchId)) ? String(body.primaryBranchId) : null;
  const branchErr = enforceBranchAccess(c, access, primaryBranchId);
  if (branchErr) return branchErr;

  const fullName = String(body.fullName || "").trim();
  if (fullName.length < 2) return errorJson(c, 400, "VALIDATION_ERROR", "Full name is required.");

  const pool = getPool();
  const { rows } = await pool.query(
    `INSERT INTO people (tenant_id, primary_branch_id, full_name, phone_e164, email, membership_stage)
     VALUES ($1, $2, $3, $4, $5, $6)
     RETURNING id, primary_branch_id AS "primaryBranchId", full_name AS "fullName", phone_e164 AS "phoneE164", email, membership_stage AS "membershipStage"`,
    [
      access.tenantId,
      primaryBranchId,
      fullName,
      body.phoneE164 || null,
      body.email || null,
      String(body.membershipStage || "member"),
    ]
  );
  return c.json({ person: rows[0] }, 201);
});

app.get("/people/:id", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.PEOPLE_DIRECTORY, "You do not have permission to view member profiles.");
  if (roleErr) return roleErr;
  const id = c.req.param("id");
  const pool = getPool();
  const { rows } = await pool.query(
    `SELECT id, primary_branch_id AS "primaryBranchId", full_name AS "fullName", phone_e164 AS "phoneE164", email,
            membership_stage AS "membershipStage", participation_status AS "participationStatus"
     FROM people WHERE id = $1 AND tenant_id = $2`,
    [id, access.tenantId]
  );
  if (rows.length === 0) return errorJson(c, 404, "NOT_FOUND", "Person not found.");
  const branchErr = enforceBranchAccess(c, access, rows[0].primaryBranchId ? String(rows[0].primaryBranchId) : null);
  if (branchErr) return branchErr;
  return c.json({ person: rows[0], careCases: [], movements: [], groups: [] });
});

app.get("/people/:id/timeline", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.PEOPLE_DIRECTORY, "You do not have permission to view member timelines.");
  if (roleErr) return roleErr;
  return c.json({ groupHistory: [], activityTimeline: [], careEvents: [] });
});

app.post("/people/first-timers", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.PEOPLE_WRITE, "You do not have permission to register first-timers.");
  if (roleErr) return roleErr;
  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const branchId = body.branchId && UUID_REGEX.test(String(body.branchId)) ? String(body.branchId) : null;
  const branchErr = enforceBranchAccess(c, access, branchId);
  if (branchErr) return branchErr;
  const fullName = String(body.fullName || "").trim();
  if (fullName.length < 2) return errorJson(c, 400, "VALIDATION_ERROR", "Full name is required.");
  const pool = getPool();
  const { rows } = await pool.query(
    `INSERT INTO people (tenant_id, primary_branch_id, full_name, phone_e164, email, membership_stage)
     VALUES ($1, $2, $3, $4, $5, 'first_timer')
     RETURNING id, full_name AS "fullName"`,
    [access.tenantId, branchId, fullName, body.phoneE164 || null, body.email || null]
  );
  const person = rows[0];
  await pool.query(
    `INSERT INTO care_cases (tenant_id, branch_id, person_id, person_name, bucket, status, deadline_at)
     VALUES ($1, $2, $3, $4, 'first_timer_48h', 'open', NOW() + INTERVAL '48 hours')`,
    [access.tenantId, branchId, person.id, fullName]
  );
  return c.json({ person }, 201);
});

app.post("/people/duplicates/check", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.PEOPLE_DIRECTORY, "You do not have permission to check duplicates.");
  if (roleErr) return roleErr;
  return c.json({ candidates: [] });
});

app.get("/leadership/workload", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.LEADERSHIP_OVERSIGHT, "Only church leadership can view leadership workload.");
  if (roleErr) return roleErr;
  const { rows } = await getPool().query(
    `SELECT user_uid AS uid, display_name AS "displayName", email, roles,
            0::int AS "activeCareCases", 0::int AS "callsCompleted"
     FROM tenant_memberships WHERE tenant_id = $1`,
    [access.tenantId]
  );
  return c.json({ leaders: rows });
});

app.post("/tenant/invitations", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");

  if (!isSeniorPastorOrOwner(access.authCtx)) {
    return errorJson(c, 403, "FORBIDDEN", "Only Senior Pastors can create leadership invitations.");
  }

  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const email = String(body.email || "").trim().toLowerCase();
  const roleCode = String(body.roleCode || "branch_pastor").trim();
  const scopeType = String(body.scopeType || "branch").trim();
  const branchId = body.branchId && UUID_REGEX.test(String(body.branchId)) ? String(body.branchId) : null;

  if (!email || !email.includes("@")) {
    return errorJson(c, 400, "VALIDATION_ERROR", "Valid email address is required.");
  }
  if (!ALL_VALID_ROLES.has(roleCode)) {
    return errorJson(c, 400, "VALIDATION_ERROR", `Unsupported roleCode '${roleCode}'.`);
  }

  const inviteToken = generateSecureInviteToken();
  const tokenHash = hashInviteToken(inviteToken);
  await getPool().query(
    `INSERT INTO tenant_invitations (tenant_id, email, role_code, scope_type, branch_id, invite_token, token_hash, invited_by_uid, expires_at)
     VALUES ($1, $2, $3, $4, $5, $6, $7, $8, NOW() + INTERVAL '7 days')`,
    [access.tenantId, email, roleCode, scopeType, branchId, tokenHash, tokenHash, user.uid]
  );

  return c.json({ ok: true, inviteToken, roleCode, email }, 201);
});

const INVITE_ROLE_LABELS: Record<string, string> = {
  senior_pastor: "Senior Pastor",
  branch_pastor: "Branch Pastor",
  sunday_school_pastor: "Sunday School Pastor",
  finance_officer: "Finance Officer",
  group_leader: "Group Leader",
  co_leader: "Co-Leader",
  service_recorder: "Service Recorder",
  care_coordinator: "Care Coordinator",
  usher_greeter: "Usher / Greeter",
  media_tech: "Media & Tech",
  member: "Member",
};

function formatRoleLabel(roleCode: string): string {
  const normalized = roleCode.trim().toLowerCase();
  if (INVITE_ROLE_LABELS[normalized]) return INVITE_ROLE_LABELS[normalized];
  return normalized
    .split(/[_\s-]+/)
    .filter(Boolean)
    .map((w) => w.charAt(0).toUpperCase() + w.slice(1))
    .join(" ");
}

app.get("/invitations/preview", async (c) => {
  const rl = await checkPersistentRateLimit(`inv-preview:${getClientIp(c)}`, 20, 60_000);
  if (!rl.allowed) return errorJson(c, 429, "RATE_LIMITED", "Too many invitation lookup attempts. Please wait a minute.");
  const token = String(c.req.query("token") || "").trim().toUpperCase();
  if (!token) {
    return errorJson(c, 400, "VALIDATION_ERROR", "Invitation token is required.");
  }

  const tokenHash = hashInviteToken(token);
  const pool = getPool();
  const invRes = await pool.query(
    `SELECT ti.id, ti.tenant_id, ti.email, ti.role_code, ti.scope_type, ti.branch_id,
            ti.status, ti.expires_at, t.name AS tenant_name, b.name AS branch_name
     FROM tenant_invitations ti
     LEFT JOIN tenants t ON t.id = ti.tenant_id
     LEFT JOIN branches b ON b.id = ti.branch_id
     WHERE ti.token_hash = $1 OR UPPER(ti.invite_token) = $2
     LIMIT 1`,
    [tokenHash, token]
  );
  const inv = invRes.rows[0];
  if (!inv) {
    return errorJson(
      c,
      404,
      "NOT_FOUND",
      "Invitation token was not found. Please check the code shared by your church."
    );
  }
  if (String(inv.status) !== "pending") {
    return errorJson(
      c,
      409,
      "INVITE_ALREADY_USED",
      "This invitation has already been accepted. Please sign in with your email and password."
    );
  }
  if (inv.expires_at && new Date(String(inv.expires_at)).getTime() < Date.now()) {
    return errorJson(
      c,
      410,
      "INVITE_EXPIRED",
      "This invitation has expired. Please ask your church administrator to issue a new invitation."
    );
  }

  const roleCode = String(inv.role_code || "branch_pastor");
  return c.json({
    ok: true,
    inviteToken: token,
    churchName: String(inv.tenant_name || "Church Workspace"),
    branchName: inv.branch_name ? String(inv.branch_name) : null,
    branchId: inv.branch_id ? String(inv.branch_id) : null,
    roleCode,
    roleLabel: formatRoleLabel(roleCode),
    email: String(inv.email || ""),
    // Never enumerate neon_auth."user" on unauthenticated endpoints
    accountExists: false,
  });
});

app.post("/invitations/accept", async (c) => {
  const rl = await checkPersistentRateLimit(`inv-accept:${getClientIp(c)}`, 15, 60_000);
  if (!rl.allowed) return errorJson(c, 429, "RATE_LIMITED", "Too many invitation acceptance attempts. Please wait a minute.");
  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const inviteToken = String(body.inviteToken || "").trim().toUpperCase();
  if (!inviteToken) {
    return errorJson(c, 400, "VALIDATION_ERROR", "Invitation token is required.");
  }

  const tokenHash = hashInviteToken(inviteToken);
  const pool = getPool();
  const invRes = await pool.query(
    `SELECT * FROM tenant_invitations WHERE token_hash = $1 OR UPPER(invite_token) = $2 LIMIT 1`,
    [tokenHash, inviteToken]
  );
  const inv = invRes.rows[0];
  if (!inv) {
    return errorJson(
      c,
      404,
      "NOT_FOUND",
      "Invitation token is invalid. Please double-check the code shared by your church."
    );
  }
  if (String(inv.status) !== "pending") {
    return errorJson(
      c,
      409,
      "INVITE_ALREADY_USED",
      "This invitation has already been accepted. Please sign in to access your church workspace."
    );
  }
  if (inv.expires_at && new Date(String(inv.expires_at)).getTime() < Date.now()) {
    return errorJson(
      c,
      410,
      "INVITE_EXPIRED",
      "This invitation has expired. Please ask your church administrator for a new code."
    );
  }

  const invitedEmail = String(inv.email || "").trim().toLowerCase();
  let user: AuthenticatedUser | null = await requireUser(c);
  let issuedToken: string | null = null;

  if (!user) {
    const email = String(body.email || invitedEmail || "").trim().toLowerCase();
    if (!email || !email.includes("@")) {
      return errorJson(c, 400, "VALIDATION_ERROR", "A valid email address is required.");
    }
    if (invitedEmail && email !== invitedEmail) {
      return errorJson(
        c,
        400,
        "VALIDATION_ERROR",
        `This invitation was issued for ${invitedEmail}. Please use that email address to join.`
      );
    }

    const password = String(body.password || "");
    const mode = String(body.mode || "auto").trim().toLowerCase();
    const requestedName = String(body.displayName || "").trim() || email.split("@")[0] || "Leader";

    if (!password) {
      return errorJson(
        c,
        400,
        "VALIDATION_ERROR",
        "Please create a password (at least 8 characters) or enter your existing password to join."
      );
    }

    if (mode === "signin") {
      try {
        const signedIn = await signInWithNeonAuth({ email, password });
        user = signedIn.user;
        issuedToken = signedIn.token;
      } catch {
        return errorJson(
          c,
          401,
          "INVALID_CREDENTIALS",
          `Incorrect password for ${email}. Please check your password and try again.`
        );
      }
    } else {
      const pwCheck = validatePasswordPolicy(password);
      if (!pwCheck.allowed) {
        return errorJson(c, 400, "VALIDATION_ERROR", pwCheck.message);
      }
      try {
        const created = await signUpWithNeonAuth({ email, password, name: requestedName });
        user = created.user;
        issuedToken = created.token;
      } catch (err) {
        const msg = err instanceof Error ? err.message : "Could not create account.";
        if (msg.toLowerCase().includes("already exists") || msg.toLowerCase().includes("already in use")) {
          try {
            const signedIn = await signInWithNeonAuth({ email, password });
            user = signedIn.user;
            issuedToken = signedIn.token;
          } catch {
            return errorJson(
              c,
              409,
              "ACCOUNT_EXISTS",
              `An account already exists for ${email}. Please switch to "Sign in with existing password" and enter your password.`
            );
          }
        } else {
          return errorJson(c, 400, "AUTH_SIGNUP_FAILED", msg);
        }
      }
    }
  }

  // Unconditionally verify that the authenticated user's email matches the invited email
  const authenticatedEmail = String(user.email || "").trim().toLowerCase();
  if (invitedEmail && (!authenticatedEmail || authenticatedEmail !== invitedEmail)) {
    return errorJson(
      c,
      403,
      "INVITE_EMAIL_MISMATCH",
      `This invitation was issued for ${invitedEmail}. Sign in with that account to accept it.`
    );
  }

  const tenantId = String(inv.tenant_id);
  const roleCode = ALL_VALID_ROLES.has(String(inv.role_code || "")) ? String(inv.role_code) : "member";
  const invBranchId = inv.branch_id ? String(inv.branch_id) : null;
  const displayName = String(body.displayName || user.displayName || user.email || "Leader").trim();

  const client = await pool.connect();
  try {
    await client.query("BEGIN");
    // Atomic claim prevents concurrent/duplicate acceptance of the same invitation
    const claimed = await client.query(
      `UPDATE tenant_invitations
       SET status = 'accepted', accepted_by_uid = $2, accepted_at = NOW()
       WHERE id = $1 AND status = 'pending' AND (expires_at IS NULL OR expires_at > NOW())
       RETURNING id`,
      [inv.id, user.uid]
    );
    if (claimed.rows.length === 0) {
      await client.query("ROLLBACK");
      return errorJson(
        c,
        409,
        "INVITE_ALREADY_USED",
        "This invitation has already been accepted or expired."
      );
    }

    const existing = await client.query(
      `SELECT roles, authorized_branch_ids FROM tenant_memberships WHERE tenant_id = $1 AND user_uid = $2 LIMIT 1`,
      [tenantId, user.uid]
    );

    if (existing.rows[0]) {
      const existingRoles = Array.isArray(existing.rows[0].roles)
        ? (existing.rows[0].roles as string[])
        : [];
      const nextRoles = Array.from(new Set([...existingRoles, roleCode]));

      const existingBranches = Array.isArray(existing.rows[0].authorized_branch_ids)
        ? (existing.rows[0].authorized_branch_ids as string[])
        : [];
      const nextBranches = invBranchId
        ? Array.from(new Set([...existingBranches, invBranchId]))
        : existingBranches;

      await client.query(
        `UPDATE tenant_memberships
         SET roles = $1::jsonb,
             authorized_branch_ids = $2::jsonb,
             display_name = COALESCE(NULLIF($3, ''), display_name)
         WHERE tenant_id = $4 AND user_uid = $5`,
        [JSON.stringify(nextRoles), JSON.stringify(nextBranches), displayName, tenantId, user.uid]
      );
    } else {
      const initialBranches = invBranchId ? [invBranchId] : [];
      await client.query(
        `INSERT INTO tenant_memberships (tenant_id, user_uid, email, display_name, roles, authorized_branch_ids, is_tenant_owner)
         VALUES ($1, $2, $3, $4, $5::jsonb, $6::jsonb, false)`,
        [
          tenantId,
          user.uid,
          user.email || inv.email,
          displayName,
          JSON.stringify([roleCode]),
          JSON.stringify(initialBranches),
        ]
      );
    }

    if (roleCode === "branch_pastor" && invBranchId) {
      await client.query(
        `UPDATE branches
         SET branch_pastor_uid = COALESCE(branch_pastor_uid, $1),
             branch_pastor_name = COALESCE(NULLIF(branch_pastor_name, ''), $2)
         WHERE id = $3 AND tenant_id = $4`,
        [user.uid, displayName, invBranchId, tenantId]
      );
    }

    await client.query("COMMIT");
  } catch (err) {
    await client.query("ROLLBACK");
    console.error("[invitations/accept] transaction failed:", err);
    return errorJson(c, 500, "INVITE_ACCEPT_FAILED", "Could not complete invitation acceptance.");
  } finally {
    client.release();
  }

  return c.json({
    ok: true,
    tenantId,
    branchId: invBranchId,
    roleCode,
    user,
    ...(issuedToken ? { token: issuedToken } : {}),
  });
});

app.post("/leadership/preview", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.SENIOR_ONLY, "Only Senior Pastors can preview role transfers.");
  if (roleErr) return roleErr;

  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const roleCode = String(body.roleCode || "branch_pastor").trim();
  const operation = String(body.operation || "grant").trim();
  return c.json({
    affectedRoleCode: roleCode,
    operation,
    summary:
      operation === "revoke"
        ? `Revoking ${roleCode} keeps membership and historical records intact.`
        : `Granting ${roleCode} activates scoped permissions for the selected leader.`,
    safeguardNotice:
      roleCode === "senior_pastor" && operation === "revoke"
        ? "At least one active Senior Pastor must remain on the workspace."
        : null,
  });
});

app.post("/leadership/change", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");

  if (!isSeniorPastorOrOwner(access.authCtx)) {
    return errorJson(c, 403, "FORBIDDEN", "Only Senior Pastors can modify leadership roles.");
  }

  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const targetUid = String(body.targetUid || "").trim();
  const action = String(body.action || "grant").trim().toLowerCase();
  const roleCode = String(body.roleCode || "branch_pastor").trim();
  if (!targetUid) return errorJson(c, 400, "VALIDATION_ERROR", "targetUid is required.");
  if (!ALL_VALID_ROLES.has(roleCode)) {
    return errorJson(c, 400, "VALIDATION_ERROR", `Unsupported roleCode '${roleCode}'.`);
  }

  const pool = getPool();
  const targetRes = await pool.query(
    `SELECT roles, is_tenant_owner FROM tenant_memberships WHERE tenant_id = $1 AND user_uid = $2 LIMIT 1`,
    [access.tenantId, targetUid]
  );
  if (!targetRes.rows[0]) return errorJson(c, 404, "NOT_FOUND", "Target workspace member not found.");

  let roles = Array.isArray(targetRes.rows[0].roles)
    ? [...(targetRes.rows[0].roles as string[])]
    : [];
  let clearOwner = false;

  if (action === "revoke") {
    if (roleCode === "senior_pastor") {
      const seniors = await pool.query(
        `SELECT user_uid FROM tenant_memberships WHERE tenant_id = $1 AND (is_tenant_owner = true OR roles ? 'senior_pastor')`,
        [access.tenantId]
      );
      if (seniors.rows.length <= 1) {
        return errorJson(c, 400, "SAFEGUARD_ERROR", "Cannot remove the last active Senior Pastor.");
      }
      clearOwner = true;
    }
    roles = roles.filter((r) => r !== roleCode);
    if (!roles.length) roles = ["member"];
  } else {
    if (!roles.includes(roleCode)) roles.push(roleCode);
  }

  await pool.query(
    `UPDATE tenant_memberships
     SET roles = $1::jsonb,
         is_tenant_owner = CASE WHEN $4 THEN FALSE ELSE is_tenant_owner END
     WHERE tenant_id = $2 AND user_uid = $3`,
    [JSON.stringify(roles), access.tenantId, targetUid, clearOwner]
  );
  return c.json({ ok: true, targetUid, roles });
});

app.post("/meetings/token", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const liveKit = getLiveKitConfig();
  if (!liveKit) return errorJson(c, 503, "MEETINGS_NOT_CONFIGURED", "Live meetings are unavailable until LiveKit is configured.");
  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const activityId = String(body.activityId || "").trim();
  if (!UUID_REGEX.test(activityId)) return errorJson(c, 400, "VALIDATION_ERROR", "A valid activity ID is required.");
  const activityRes = await getPool().query(
    `SELECT branch_id, mode, status FROM activities WHERE id = $1 AND tenant_id = $2 LIMIT 1`,
    [activityId, access.tenantId]
  );
  const activity = activityRes.rows[0];
  if (!activity) return errorJson(c, 404, "ACTIVITY_NOT_FOUND", "Meeting activity not found.");
  const branchErr = enforceBranchAccess(c, access, activity.branch_id ? String(activity.branch_id) : null);
  if (branchErr) return branchErr;
  if (!["online", "hybrid"].includes(String(activity.mode))) {
    return errorJson(c, 409, "ACTIVITY_NOT_ONLINE", "This activity is not configured for online meetings.");
  }
  if (["cancelled", "not_held"].includes(String(activity.status))) {
    return errorJson(c, 409, "ACTIVITY_UNAVAILABLE", "This activity is cancelled or marked not held.");
  }

  const listenOnly = body.listenOnly === true;
  const roomName = meetingRoomName(access.tenantId, activityId);
  const token = await new SignJWT({
    name: user.displayName,
    video: {
      roomJoin: true,
      room: roomName,
      canPublish: !listenOnly,
      canSubscribe: true,
      canPublishData: true,
    },
  })
    .setProtectedHeader({ alg: "HS256" })
    .setIssuer(liveKit.apiKey)
    .setSubject(user.uid)
    .setIssuedAt()
    .setExpirationTime("1h")
    .sign(new TextEncoder().encode(liveKit.apiSecret));
  return c.json({ serverUrl: liveKit.serverUrl, token, roomName });
});

app.get("/meetings/summary/:activityId", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.BRANCH_MANAGEMENT, "Only church pastors or admins can view meeting attendance summaries.");
  if (roleErr) return roleErr;
  const activityId = c.req.param("activityId");
  if (!UUID_REGEX.test(activityId)) return errorJson(c, 400, "VALIDATION_ERROR", "Activity ID must be a UUID.");
  const pool = getPool();
  const activityRes = await pool.query(
    `SELECT branch_id FROM activities WHERE id = $1 AND tenant_id = $2 LIMIT 1`,
    [activityId, access.tenantId]
  );
  if (!activityRes.rows[0]) return errorJson(c, 404, "ACTIVITY_NOT_FOUND", "Meeting activity not found.");
  const branchErr = enforceBranchAccess(c, access, activityRes.rows[0].branch_id ? String(activityRes.rows[0].branch_id) : null);
  if (branchErr) return branchErr;
  const { rows } = await pool.query(
    `SELECT participant_uid AS "participantUid", participant_name AS "participantName",
            joined_at AS "joinedAt", left_at AS "leftAt"
     FROM meeting_participant_intervals
     WHERE tenant_id = $1 AND activity_id = $2
     ORDER BY joined_at`,
    [access.tenantId, activityId]
  );
  return c.json({ intervals: rows });
});

app.post("/webhooks/livekit", async (c) => {
  const liveKit = getLiveKitConfig();
  if (!liveKit) return errorJson(c, 503, "MEETINGS_NOT_CONFIGURED", "LiveKit webhook is not configured.");
  const rawBody = await c.req.text();
  const authorization = c.req.header("authorization") || "";
  const match = /^Bearer\s+(.+)$/i.exec(authorization);
  if (!match) return errorJson(c, 401, "INVALID_WEBHOOK_SIGNATURE", "LiveKit webhook signature is missing.");

  let payload: Record<string, unknown>;
  try {
    const verified = await jwtVerify(match[1], new TextEncoder().encode(liveKit.apiSecret), {
      algorithms: ["HS256"],
      issuer: liveKit.apiKey,
    });
    const rawHash = createHash("sha256").update(rawBody, "utf8").digest("hex");
    if (verified.payload.sha256 !== rawHash) {
      return errorJson(c, 401, "INVALID_WEBHOOK_SIGNATURE", "LiveKit webhook body signature is invalid.");
    }
    payload = JSON.parse(rawBody) as Record<string, unknown>;
  } catch {
    return errorJson(c, 401, "INVALID_WEBHOOK_SIGNATURE", "LiveKit webhook signature is invalid.");
  }

  const eventName = String(payload.event || "");
  const room = payload.room as Record<string, unknown> | undefined;
  const participant = payload.participant as Record<string, unknown> | undefined;
  const roomMatch = /^gw_([0-9a-f-]{36})_([0-9a-f-]{36})$/i.exec(String(room?.name || ""));
  if (!["participant_joined", "participant_left"].includes(eventName) || !roomMatch || !participant?.identity) {
    return c.json({ ok: true, ignored: true });
  }
  const [, tenantId, activityId] = roomMatch;
  const participantUid = String(participant.identity);
  const eventKey = String(payload.id || createHash("sha256").update(rawBody).digest("hex"));
  const createdAt = Number(payload.createdAt);
  const eventAt = Number.isFinite(createdAt) && createdAt > 0
    ? new Date(createdAt * 1000)
    : new Date();

  const client = await getPool().connect();
  try {
    await client.query("BEGIN");
    const dedupe = await client.query(
      `INSERT INTO livekit_webhook_events (event_key) VALUES ($1) ON CONFLICT DO NOTHING RETURNING event_key`,
      [eventKey]
    );
    if (dedupe.rowCount === 0) {
      await client.query("COMMIT");
      return c.json({ ok: true, duplicate: true });
    }
    if (eventName === "participant_joined") {
      await client.query(
        `INSERT INTO meeting_participant_intervals
           (tenant_id, activity_id, participant_uid, participant_name, joined_at, provider_event_key)
         SELECT a.tenant_id, a.id, $3, $4, $5, $6
         FROM activities a
         WHERE a.id = $2 AND a.tenant_id = $1 AND a.mode IN ('online', 'hybrid')
         ON CONFLICT (tenant_id, activity_id, participant_uid) WHERE left_at IS NULL
         DO UPDATE SET participant_name = EXCLUDED.participant_name`,
        [tenantId, activityId, participantUid, String(participant.name || ""), eventAt, eventKey]
      );
    } else {
      await client.query(
        `UPDATE meeting_participant_intervals
         SET left_at = GREATEST(joined_at, $4)
         WHERE tenant_id = $1 AND activity_id = $2 AND participant_uid = $3 AND left_at IS NULL`,
        [tenantId, activityId, participantUid, eventAt]
      );
    }
    await client.query("COMMIT");
    return c.json({ ok: true });
  } catch (error) {
    await client.query("ROLLBACK");
    throw error;
  } finally {
    client.release();
  }
});

app.post("/meetings/moderate", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.BRANCH_MANAGEMENT, "Only church pastors or admins can moderate meetings.");
  if (roleErr) return roleErr;
  return errorJson(c, 501, "MEETING_MODERATION_UNAVAILABLE", "Remote participant moderation is not enabled yet.");
});

type ReportRequestContext = {
  req: {
    header: (name: string) => string | undefined;
    query: (name: string) => string | undefined;
  };
  json: (body: unknown, status?: number) => Response;
};

interface ReportScope {
  access: TenantAccess;
  branchIds: string[];
  branchId: string | null;
  period: ReportPeriod;
}

async function resolveReportScope(
  c: ReportRequestContext,
  user: AuthenticatedUser,
  reportKey?: string,
  queryOverrides: Record<string, string> = {}
): Promise<{ scope: ReportScope } | { response: Response }> {
  const access = await requireTenantAccess(c, user);
  if (!access) return { response: errorJson(c, 403, "FORBIDDEN", "No access.") };
  const financeReport = reportKey != null &&
    ["REP-09", "REP-10", "REP-11", "REP-12", "REP-13"].includes(reportKey);
  const roleErr = financeReport
    ? enforceRole(c, access, ROLE_GROUPS.FINANCE_VIEW, "Financial reports are restricted to Senior Pastors and Finance Officers.")
    : enforceRole(c, access, ROLE_GROUPS.LEADERSHIP_OVERSIGHT, "You do not have permission to view this report.");
  if (roleErr) return { response: roleErr };

  const branchRes = await getPool().query(`SELECT id FROM branches WHERE tenant_id = $1`, [access.tenantId]);
  const accessibleIds = resolveEffectiveBranchIds(
    access.authCtx,
    branchRes.rows.map((row) => String(row.id))
  );
  const query = (name: string) => queryOverrides[name] ?? c.req.query(name);
  const requestedBranch = query("branchId")?.trim() || null;
  if (requestedBranch && !UUID_REGEX.test(requestedBranch)) {
    return { response: errorJson(c, 400, "VALIDATION_ERROR", "branchId must be a UUID.") };
  }
  if (requestedBranch && !accessibleIds.includes(requestedBranch)) {
    return { response: errorJson(c, 403, "FORBIDDEN_BRANCH", "You do not have access to this branch.") };
  }
  const branchIds = requestedBranch ? [requestedBranch] : accessibleIds;
  const today = new Date();
  const defaultTo = today.toISOString().slice(0, 10);
  today.setUTCDate(today.getUTCDate() - 29);
  const defaultFrom = today.toISOString().slice(0, 10);
  const fromDate = query("fromDate")?.trim() || defaultFrom;
  const toDate = query("toDate")?.trim() || defaultTo;
  const isDate = (value: string) =>
    /^\d{4}-\d{2}-\d{2}$/.test(value) &&
    !Number.isNaN(Date.parse(`${value}T00:00:00.000Z`)) &&
    new Date(`${value}T00:00:00.000Z`).toISOString().slice(0, 10) === value;
  if (!isDate(fromDate) || !isDate(toDate) || fromDate > toDate) {
    return { response: errorJson(c, 400, "INVALID_REPORT_PERIOD", "Use a valid date range in YYYY-MM-DD format.") };
  }
  return { scope: { access, branchIds, branchId: requestedBranch, period: { fromDate, toDate } } };
}

async function buildReportForRequest(
  c: ReportRequestContext,
  user: AuthenticatedUser,
  reportKey: string,
  queryOverrides: Record<string, string> = {}
): Promise<{ scope: ReportScope; report: ChurchReport } | { response: Response }> {
  const result = await resolveReportScope(c, user, reportKey, queryOverrides);
  if ("response" in result) return result;
  try {
    const report = await buildChurchReport(
      getPool(),
      result.scope.access.tenantId,
      result.scope.branchIds,
      reportKey,
      result.scope.period
    );
    return { scope: result.scope, report };
  } catch (error) {
    if (error instanceof UnsupportedReportError) {
      return { response: errorJson(c, 501, "REPORT_NOT_IMPLEMENTED", error.message) };
    }
    throw error;
  }
}

app.get("/reports/meta", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  if (!hasAnyRole(access.authCtx, [...ROLE_GROUPS.LEADERSHIP_OVERSIGHT, ...ROLE_GROUPS.FINANCE_VIEW])) {
    return errorJson(c, 403, "FORBIDDEN_ROLE", "You do not have permission to view report revisions.");
  }
  const branchRes = await getPool().query(`SELECT id FROM branches WHERE tenant_id = $1`, [access.tenantId]);
  const accessibleIds = resolveEffectiveBranchIds(
    access.authCtx,
    branchRes.rows.map((row) => String(row.id))
  );
  const { rows } = await getPool().query(
    `SELECT id, report_key AS "reportKey", branch_id AS "branchId",
            revision_number AS "revisionNumber", revision_reason AS "revisionReason",
            created_at AS "createdAt", 'complete' AS "completenessStatus"
     FROM report_snapshots
     WHERE tenant_id = $1
       AND (branch_id = ANY($2::uuid[]) OR ($3::boolean AND branch_id IS NULL))
     ORDER BY created_at DESC LIMIT 100`,
    [access.tenantId, accessibleIds, isSeniorPastorOrOwner(access.authCtx)]
  );
  return c.json({ savedViews: [], snapshots: rows, exportJobs: [] });
});

app.get("/reports/:reportKey", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const result = await buildReportForRequest(c, user, c.req.param("reportKey"));
  if ("response" in result) return result.response;
  return c.json(result.report);
});

app.post("/reports/export", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const reportKey = String(body.reportKey || "");
  const format = String(body.format || "").toLowerCase();
  if (format !== "csv") {
    return errorJson(c, 501, "EXPORT_FORMAT_UNAVAILABLE", "Only CSV report exports are currently available.");
  }
  const result = await buildReportForRequest(c, user, reportKey);
  if ("response" in result) return result.response;
  const csv = reportToCsv(result.report);
  return c.json({
    status: "complete",
    fileName: `${reportKey.toLowerCase()}-${result.scope.period.fromDate}-${result.scope.period.toDate}.csv`,
    mimeType: "text/csv",
    contentBase64: Buffer.from(csv, "utf8").toString("base64"),
  });
});

app.post("/reports/snapshots", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const reportKey = String(body.reportKey || "");
  const revisionReason = String(body.revisionReason || "").trim();
  if (revisionReason.length < 2 || revisionReason.length > 300) {
    return errorJson(c, 400, "VALIDATION_ERROR", "A revision reason of 2–300 characters is required.");
  }
  const queryOverrides: Record<string, string> = {};
  if (body.branchId) queryOverrides.branchId = String(body.branchId);
  if (body.fromDate) queryOverrides.fromDate = String(body.fromDate);
  if (body.toDate) queryOverrides.toDate = String(body.toDate);
  const result = await buildReportForRequest(c, user, reportKey, queryOverrides);
  if ("response" in result) return result.response;

  const client = await getPool().connect();
  try {
    await client.query("BEGIN");
    const lockKey = `${result.scope.access.tenantId}:${reportKey}:${result.scope.branchId || "all"}`;
    await client.query("SELECT pg_advisory_xact_lock(hashtextextended($1, 0))", [lockKey]);
    const revisionRes = await client.query(
      `SELECT COALESCE(MAX(revision_number), 0)::int + 1 AS revision
       FROM report_snapshots
       WHERE tenant_id = $1 AND report_key = $2
         AND branch_id IS NOT DISTINCT FROM $3::uuid`,
      [result.scope.access.tenantId, reportKey, result.scope.branchId]
    );
    const revisionNumber = Number(revisionRes.rows[0]?.revision || 1);
    const { rows } = await client.query(
      `INSERT INTO report_snapshots
         (tenant_id, report_key, branch_id, revision_number, revision_reason, payload, created_by_uid)
       VALUES ($1, $2, $3, $4, $5, $6::jsonb, $7)
       RETURNING id, created_at AS "createdAt"`,
      [
        result.scope.access.tenantId,
        reportKey,
        result.scope.branchId,
        revisionNumber,
        revisionReason,
        JSON.stringify(result.report),
        user.uid,
      ]
    );
    await client.query("COMMIT");
    return c.json({
      ok: true,
      snapshotId: rows[0].id,
      revisionNumber,
      createdAt: rows[0].createdAt,
      completenessStatus: result.report.completenessStatus,
    }, 201);
  } catch (error) {
    await client.query("ROLLBACK");
    throw error;
  } finally {
    client.release();
  }
});

app.get("/oversight/participation", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.LEADERSHIP_OVERSIGHT, "Only church leadership can view participation oversight.");
  if (roleErr) return roleErr;
  const { rows } = await getPool().query(
    `SELECT id, branch_id AS "branchId", title, activity_type AS "activityType",
            service_date_local AS "serviceDateLocal", status
     FROM activities WHERE tenant_id = $1 ORDER BY service_date_local DESC LIMIT 50`,
    [access.tenantId]
  );
  return c.json({
    scopeMode: "church_wide",
    periodStart: new Date(Date.now() - 30 * 86400_000).toISOString().slice(0, 10),
    periodEnd: new Date().toISOString().slice(0, 10),
    summaryTotals: { totalActivities: rows.length, totalPresent: 0, totalAbsent: 0 },
    disclosureNotes: [],
    hasUnfinalizedActivities: false,
    hasCancelledOrNotHeldExcluded: false,
    activitySummaries: rows.map((r) => ({
      activityId: r.id,
      title: r.title,
      activityType: r.activityType,
      branchId: r.branchId,
      branchName: "Branch",
      organizerName: user.displayName,
      serviceDateLocal: r.serviceDateLocal,
      status: r.status,
      expectedCount: 0,
      presentCount: 0,
      absentCount: 0,
      excusedCount: 0,
      unknownCount: 0,
    })),
    matrixColumns: [],
    memberMatrix: [],
    repeatedConfirmedAbsences: [],
    zeroAttendanceInPeriod: [],
    noAttendanceSinceJoining: [],
    staffResponsibility: [],
    filterBranches: [],
    filterGroups: [],
    filterLeaders: [],
    filterPeople: [],
  });
});

// 6. Groups
app.get("/groups", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");

  const pool = getPool();
  const { rows } = await pool.query(
    `SELECT id, branch_id AS "branchId", name, category, purpose, status
     FROM groups WHERE tenant_id = $1 ORDER BY created_at DESC`,
    [access.tenantId]
  );
  return c.json({ groups: rows });
});

app.post("/groups", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.GROUPS_MANAGE, "You do not have permission to create groups.");
  if (roleErr) return roleErr;
  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const branchId = body.branchId && UUID_REGEX.test(String(body.branchId)) ? String(body.branchId) : null;
  const branchErr = enforceBranchAccess(c, access, branchId);
  if (branchErr) return branchErr;
  const name = String(body.name || "").trim();
  if (name.length < 2) return errorJson(c, 400, "VALIDATION_ERROR", "Group name is required.");

  const pool = getPool();
  const { rows } = await pool.query(
    `INSERT INTO groups (tenant_id, branch_id, name, category, purpose)
     VALUES ($1, $2, $3, $4, $5)
     RETURNING id, branch_id AS "branchId", name, category, purpose, status`,
    [access.tenantId, branchId, name, String(body.category || "fellowship"), body.purpose || null]
  );
  return c.json({ group: rows[0] }, 201);
});

// 7. Activities, Attendance & Service Stats
app.get("/activities", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");

  const pool = getPool();
  const { rows } = await pool.query(
    `SELECT id, branch_id AS "branchId", group_id AS "groupId", title, purpose, venue_or_room AS "venueOrRoom",
            activity_type AS "activityType", mode, service_date_local AS "serviceDateLocal",
            closing_date_local AS "closingDateLocal", local_start_time AS "localStartTime",
            local_closing_time AS "localClosingTime", timezone, recurrence_pattern AS "recurrencePattern",
            schedule_status AS "scheduleStatus", status, requires_service_report AS "requiresServiceReport"
     FROM activities WHERE tenant_id = $1 ORDER BY service_date_local DESC, created_at DESC`,
    [access.tenantId]
  );
  return c.json({ activities: rows });
});

app.post("/activities", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.ACTIVITIES_MANAGE, "You do not have permission to create activities.");
  if (roleErr) return roleErr;

  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const branchId = body.branchId && UUID_REGEX.test(String(body.branchId)) ? String(body.branchId) : null;
  const branchErr = enforceBranchAccess(c, access, branchId);
  if (branchErr) return branchErr;
  const title = String(body.title || "").trim();
  const serviceDate = String(body.serviceDate || new Date().toISOString().slice(0, 10));
  if (title.length < 2) return errorJson(c, 400, "VALIDATION_ERROR", "Activity title is required.");

  const pool = getPool();
  const { rows } = await pool.query(
    `INSERT INTO activities (tenant_id, branch_id, group_id, title, purpose, venue_or_room, activity_type, mode,
                             service_date_local, closing_date_local, local_start_time, local_closing_time, timezone,
                             recurrence_pattern, schedule_status, requires_service_report)
     VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16)
     RETURNING id, title, service_date_local AS "serviceDateLocal"`,
    [
      access.tenantId,
      body.branchId || null,
      body.groupId || null,
      title,
      body.purpose || null,
      body.venueOrRoom || null,
      String(body.activityType || "sunday_service"),
      String(body.mode || "in_person"),
      serviceDate,
      body.closingDate || null,
      body.localStartTime || null,
      body.localClosingTime || null,
      String(body.timezone || "Africa/Accra"),
      String(body.recurrencePattern || "none"),
      String(body.scheduleStatus || "published"),
      body.requiresServiceReport !== false,
    ]
  );
  return c.json({ activity: rows[0] }, 201);
});

app.get("/activities/:id", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const id = c.req.param("id");
  const pool = getPool();
  const [actRes, statsRes] = await Promise.all([
    pool.query(`SELECT * FROM activities WHERE id = $1 AND tenant_id = $2`, [id, access.tenantId]),
    pool.query(`SELECT * FROM service_stats WHERE activity_id = $1 AND tenant_id = $2 ORDER BY service_date_local DESC`, [
      id,
      access.tenantId,
    ]),
  ]);
  if (actRes.rows.length === 0) return errorJson(c, 404, "NOT_FOUND", "Activity not found.");
  return c.json({ activity: actRes.rows[0], serviceStats: statsRes.rows, entries: [] });
});

app.post("/activities/attendance", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.ATTENDANCE_RECORD, "You do not have permission to record attendance.");
  if (roleErr) return roleErr;

  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const activityId = String(body.activityId || "");
  if (!activityId) return errorJson(c, 400, "VALIDATION_ERROR", "activityId is required.");

  const serviceDate = String(body.serviceDateLocal || new Date().toISOString().slice(0, 10));
  const totalAttendance = Number(body.anonymousHeadcount ?? body.totalAttendance ?? 0);
  const above12 = Number(body.attendeesAbove12 ?? 0);
  const below12 = Number(body.attendeesBelow12 ?? 0);
  const newConverts = Number(body.newConvertsCount ?? 0);
  const firstTimers = Number(body.firstTimersCount ?? 0);
  const tithe = Number(body.titheAmount ?? 0);
  const offering = Number(body.offeringAmount ?? 0);

  const pool = getPool();
  const hasStatsValues =
    above12 > 0 ||
    below12 > 0 ||
    totalAttendance > 0 ||
    newConverts > 0 ||
    firstTimers > 0 ||
    tithe > 0 ||
    offering > 0;
  if (hasStatsValues) {
    await pool.query(
      `INSERT INTO service_stats (tenant_id, activity_id, service_date_local, attendees_above_12, attendees_below_12,
                                  total_attendance, new_converts_count, first_timers_count, tithe_amount, offering_amount)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
       ON CONFLICT (tenant_id, activity_id, service_date_local)
       DO UPDATE SET
         attendees_above_12 = EXCLUDED.attendees_above_12,
         attendees_below_12 = EXCLUDED.attendees_below_12,
         total_attendance = EXCLUDED.total_attendance,
         new_converts_count = EXCLUDED.new_converts_count,
         first_timers_count = EXCLUDED.first_timers_count,
         tithe_amount = EXCLUDED.tithe_amount,
         offering_amount = EXCLUDED.offering_amount,
         updated_at = NOW()`,
      [access.tenantId, activityId, serviceDate, above12, below12, totalAttendance, newConverts, firstTimers, tithe, offering]
    );
  }

  const entries = (body.entries as Array<Record<string, unknown>> | undefined) ?? [];
  for (const e of entries) {
    if (!e.personId) continue;
    await pool.query(
      `INSERT INTO attendance_records (tenant_id, activity_id, person_id, status, attendee_type, absence_reason, client_action_id)
       VALUES ($1, $2, $3, $4, $5, $6, $7)`,
      [
        access.tenantId,
        activityId,
        e.personId,
        String(e.status || "present"),
        String(e.attendeeType || "member"),
        e.absenceReason || null,
        e.clientActionId || null,
      ]
    );
  }

  return c.json({ ok: true, savedServiceDate: serviceDate });
});

app.post("/activities/attendance/bulk", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.ATTENDANCE_RECORD, "You do not have permission to import attendance stats.");
  if (roleErr) return roleErr;

  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const rows = Array.isArray(body.rows) ? (body.rows as BulkStatsRowInput[]) : [];
  if (!rows.length) {
    return errorJson(c, 400, "VALIDATION_ERROR", "rows array is required.");
  }

  const defaultBranchId = body.branchId ? String(body.branchId) : null;
  const defaultActivityId = body.activityId ? String(body.activityId) : null;

  const importedCount = await upsertServiceStatsBulk(
    access.tenantId,
    rows,
    defaultBranchId,
    defaultActivityId
  );

  return c.json({ ok: true, importedCount });
});

app.post("/activities/:id/schedule", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.ACTIVITIES_MANAGE, "You do not have permission to update schedules.");
  if (roleErr) return roleErr;
  const activityId = c.req.param("id");
  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const pool = getPool();
  await pool.query(
    `UPDATE activities
     SET title = COALESCE($3, title),
         service_date_local = COALESCE($4, service_date_local),
         local_start_time = COALESCE($5, local_start_time),
         local_closing_time = COALESCE($6, local_closing_time),
         status = COALESCE($7, status)
     WHERE id = $1 AND tenant_id = $2`,
    [
      activityId,
      access.tenantId,
      body.title ? String(body.title) : null,
      body.serviceDateLocal ? String(body.serviceDateLocal) : null,
      body.localStartTime ? String(body.localStartTime) : null,
      body.localClosingTime ? String(body.localClosingTime) : null,
      body.status ? String(body.status) : null,
    ]
  );
  return c.json({ ok: true, id: activityId });
});

app.post("/activities/:id/sunday-report", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.ACTIVITIES_MANAGE, "You do not have permission to submit service reports.");
  if (roleErr) return roleErr;
  const activityId = c.req.param("id");
  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const serviceDate = String(body.serviceDateLocal || new Date().toISOString().slice(0, 10));
  await upsertServiceStatsBulk(
    access.tenantId,
    [
      {
        activityId,
        serviceDateLocal: serviceDate,
        attendeesAbove12: body.attendeesAbove12 ?? 0,
        attendeesBelow12: body.attendeesBelow12 ?? 0,
        totalAttendance: body.totalAttendance ?? body.anonymousHeadcount ?? 0,
        newConvertsCount: body.newConvertsCount ?? 0,
        firstTimersCount: body.firstTimersCount ?? 0,
        titheAmount: body.titheAmount ?? 0,
        offeringAmount: body.offeringAmount ?? 0,
        serviceNotes: body.notes ?? body.serviceNotes ?? null,
      },
    ],
    body.branchId ? String(body.branchId) : null,
    activityId
  );
  if (UUID_REGEX.test(activityId)) {
    await getPool().query(
      `UPDATE activities SET status = 'completed' WHERE id = $1 AND tenant_id = $2`,
      [activityId, access.tenantId]
    );
  }
  return c.json({ ok: true, activityId, serviceDateLocal: serviceDate });
});

app.post("/activities/:id/attendees", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.ATTENDANCE_RECORD, "You do not have permission to add attendees.");
  if (roleErr) return roleErr;
  const activityId = c.req.param("id");
  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const pool = getPool();
  let personId = body.personId && UUID_REGEX.test(String(body.personId)) ? String(body.personId) : null;
  if (!personId && body.fullName) {
    const pRes = await pool.query(
      `INSERT INTO people (tenant_id, full_name, phone_e164, email, membership_stage)
       VALUES ($1, $2, $3, $4, $5) RETURNING id`,
      [
        access.tenantId,
        String(body.fullName).trim(),
        body.phone ? String(body.phone).trim() : null,
        body.email ? String(body.email).trim() : null,
        String(body.attendeeType || "member"),
      ]
    );
    personId = String(pRes.rows[0].id);
  }
  if (UUID_REGEX.test(activityId)) {
    await pool.query(
      `INSERT INTO attendance_records (tenant_id, activity_id, person_id, status, attendee_type)
       VALUES ($1, $2, $3, $4, $5)`,
      [
        access.tenantId,
        activityId,
        personId,
        String(body.status || "present"),
        String(body.attendeeType || "member"),
      ]
    );
  }
  return c.json({ ok: true, personId }, 201);
});

app.post("/activities/outreach", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.ACTIVITIES_MANAGE, "You do not have permission to record outreach activities.");
  if (roleErr) return roleErr;
  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const pool = getPool();
  const serviceDate = String(body.serviceDateLocal || new Date().toISOString().slice(0, 10));
  const { rows } = await pool.query(
    `INSERT INTO activities (tenant_id, branch_id, title, purpose, venue_or_room, activity_type, mode, service_date_local, status)
     VALUES ($1, $2, $3, $4, $5, 'outreach', 'in_person', $6, 'completed')
     RETURNING id`,
    [
      access.tenantId,
      body.branchId && UUID_REGEX.test(String(body.branchId)) ? String(body.branchId) : null,
      String(body.title || "Community Outreach"),
      body.notes ? String(body.notes) : null,
      body.location ? String(body.location) : null,
      serviceDate,
    ]
  );
  const actId = String(rows[0].id);
  await upsertServiceStatsBulk(access.tenantId, [
    {
      activityId: actId,
      serviceDateLocal: serviceDate,
      activityType: "outreach",
      totalAttendance: body.soulsReached ?? body.participantsCount ?? body.totalAttendance ?? 0,
      newConvertsCount: body.newConvertsCount ?? body.decisionsCount ?? 0,
      firstTimersCount: body.firstTimersCount ?? 0,
    },
  ]);
  return c.json({ ok: true, id: actId }, 201);
});

app.get("/groups/:id", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const groupId = c.req.param("id");
  const pool = getPool();
  const [groupRes, membersRes] = await Promise.all([
    pool.query(
      `SELECT id, branch_id AS "branchId", name, category, purpose, status, created_at AS "createdAt"
       FROM groups WHERE id = $1 AND tenant_id = $2 LIMIT 1`,
      [groupId, access.tenantId]
    ),
    pool.query(
      `SELECT gm.id, gm.person_id AS "personId", gm.role, gm.joined_at AS "joinedAt",
              p.full_name AS "fullName", p.phone_e164 AS "phone", p.email
       FROM group_memberships gm
       JOIN people p ON p.id = gm.person_id
       WHERE gm.tenant_id = $1 AND gm.group_id = $2 AND gm.left_at IS NULL
       ORDER BY p.full_name ASC`,
      [access.tenantId, groupId]
    ),
  ]);
  if (!groupRes.rows[0]) return errorJson(c, 404, "NOT_FOUND", "Group not found.");
  const canSeeContactPii = hasAnyRole(access.authCtx, ROLE_GROUPS.PEOPLE_DIRECTORY);
  const safeMembers = canSeeContactPii
    ? membersRes.rows
    : membersRes.rows.map((m) => ({ ...m, phone: null, email: null }));
  return c.json({ group: groupRes.rows[0], members: safeMembers });
});

app.post("/groups/:id/members", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.GROUPS_MANAGE, "You do not have permission to manage group members.");
  if (roleErr) return roleErr;
  const groupId = c.req.param("id");
  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const personId = String(body.personId || "");
  if (!UUID_REGEX.test(personId)) return errorJson(c, 400, "VALIDATION_ERROR", "Valid personId is required.");
  const pool = getPool();
  await pool.query(
    `INSERT INTO group_memberships (tenant_id, group_id, person_id, role)
     VALUES ($1, $2, $3, $4)`,
    [access.tenantId, groupId, personId, String(body.role || "member")]
  );
  return c.json({ ok: true }, 201);
});

// 8. Care, Finance, Notifications, Announcements
app.get("/care", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.CARE_VIEW, "You do not have permission to view pastoral care cases.");
  if (roleErr) return roleErr;
  const pool = getPool();
  const isSenior = isSeniorPastorOrOwner(access.authCtx);
  const { rows } = isSenior
    ? await pool.query(
        `SELECT id, person_id AS "personId", branch_id AS "branchId", person_name AS "personName",
                bucket, status, deadline_at AS "deadlineAt", notes, created_at AS "createdAt"
         FROM care_cases WHERE tenant_id = $1 ORDER BY created_at DESC`,
        [access.tenantId]
      )
    : await pool.query(
        `SELECT id, person_id AS "personId", branch_id AS "branchId", person_name AS "personName",
                bucket, status, deadline_at AS "deadlineAt", notes, created_at AS "createdAt"
         FROM care_cases
         WHERE tenant_id = $1 AND (branch_id IS NULL OR branch_id = ANY($2::uuid[]))
         ORDER BY created_at DESC`,
        [access.tenantId, access.authCtx.authorizedBranchIds]
      );
  return c.json({ cases: rows });
});

app.get("/care/notes", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.CARE_CONFIDENTIAL_NOTES, "Confidential pastoral care notes are restricted to authorized pastors and care staff.");
  if (roleErr) return roleErr;
  const personId = c.req.query("personId")?.trim() || null;
  const pool = getPool();
  const { rows } = await pool.query(
    `SELECT id, person_id AS "personId", care_case_id AS "careCaseId", author_name AS "authorName",
            interaction_type AS "interactionType", body_text AS "bodyText", created_at AS "createdAt"
     FROM care_notes
     WHERE tenant_id = $1 AND ($2::uuid IS NULL OR person_id = $2::uuid)
     ORDER BY created_at DESC LIMIT 100`,
    [access.tenantId, personId && UUID_REGEX.test(personId) ? personId : null]
  );
  return c.json({ notes: rows });
});

app.post("/care/notes", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.CARE_CONFIDENTIAL_NOTES, "Confidential pastoral care notes are restricted to authorized pastors and care staff.");
  if (roleErr) return roleErr;
  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const text = String(body.bodyText || body.notes || "").trim();
  if (!text) return errorJson(c, 400, "VALIDATION_ERROR", "Note text is required.");
  const pool = getPool();
  const { rows } = await pool.query(
    `INSERT INTO care_notes (tenant_id, person_id, care_case_id, author_uid, author_name, interaction_type, body_text)
     VALUES ($1, $2, $3, $4, $5, $6, $7)
     RETURNING id, body_text AS "bodyText", created_at AS "createdAt"`,
    [
      access.tenantId,
      body.personId && UUID_REGEX.test(String(body.personId)) ? String(body.personId) : null,
      body.careCaseId && UUID_REGEX.test(String(body.careCaseId)) ? String(body.careCaseId) : null,
      user.uid,
      user.displayName || user.email,
      String(body.interactionType || "note"),
      text,
    ]
  );
  return c.json({ note: rows[0] }, 201);
});

app.post("/care/calls", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.CARE_VIEW, "You do not have permission to log pastoral care calls.");
  if (roleErr) return roleErr;
  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const pool = getPool();
  const careCaseId = body.careCaseId && UUID_REGEX.test(String(body.careCaseId)) ? String(body.careCaseId) : null;
  await pool.query(
    `INSERT INTO care_notes (tenant_id, person_id, care_case_id, author_uid, author_name, interaction_type, body_text)
     VALUES ($1, $2, $3, $4, $5, 'call', $6)`,
    [
      access.tenantId,
      body.personId && UUID_REGEX.test(String(body.personId)) ? String(body.personId) : null,
      careCaseId,
      user.uid,
      user.displayName || user.email,
      String(body.notes || body.outcome || "Follow-up call logged"),
    ]
  );
  if (careCaseId && body.resolveCase === true) {
    await pool.query(`UPDATE care_cases SET status = 'resolved' WHERE id = $1 AND tenant_id = $2`, [
      careCaseId,
      access.tenantId,
    ]);
  }
  return c.json({ ok: true }, 201);
});

app.post("/care/visits", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.CARE_VIEW, "You do not have permission to log pastoral visits.");
  if (roleErr) return roleErr;
  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const pool = getPool();
  const careCaseId = body.careCaseId && UUID_REGEX.test(String(body.careCaseId)) ? String(body.careCaseId) : null;
  await pool.query(
    `INSERT INTO care_notes (tenant_id, person_id, care_case_id, author_uid, author_name, interaction_type, body_text)
     VALUES ($1, $2, $3, $4, $5, 'visit', $6)`,
    [
      access.tenantId,
      body.personId && UUID_REGEX.test(String(body.personId)) ? String(body.personId) : null,
      careCaseId,
      user.uid,
      user.displayName || user.email,
      String(body.notes || body.outcome || "Pastoral visit logged"),
    ]
  );
  if (careCaseId && body.resolveCase === true) {
    await pool.query(`UPDATE care_cases SET status = 'resolved' WHERE id = $1 AND tenant_id = $2`, [
      careCaseId,
      access.tenantId,
    ]);
  }
  return c.json({ ok: true }, 201);
});

app.post("/care/absence-rules/evaluate", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.BRANCH_MANAGEMENT, "Only church pastors or admins can evaluate absence rules.");
  if (roleErr) return roleErr;

  const pool = getPool();
  const branchRes = await pool.query(`SELECT id FROM branches WHERE tenant_id = $1`, [access.tenantId]);
  const accessibleBranchIds = resolveEffectiveBranchIds(
    access.authCtx,
    branchRes.rows.map((row) => String(row.id))
  );
  const requestedBranchId = c.req.query("branchId")?.trim();
  if (requestedBranchId && !UUID_REGEX.test(requestedBranchId)) {
    return errorJson(c, 400, "VALIDATION_ERROR", "branchId must be a UUID.");
  }
  if (requestedBranchId && !accessibleBranchIds.includes(requestedBranchId)) {
    return errorJson(c, 403, "FORBIDDEN_BRANCH", "You do not have access to this branch.");
  }
  const branchScope = requestedBranchId ? [requestedBranchId] : accessibleBranchIds;
  if (branchScope.length === 0) return c.json({ ok: true, evaluatedCount: 0, createdCases: 0 });

  const client = await pool.connect();
  try {
    await client.query("BEGIN");
    await client.query(
      "SELECT pg_advisory_xact_lock(hashtextextended($1, 0))",
      [`absence-evaluation:${access.tenantId}`]
    );
    const { rows } = await client.query(
      `WITH recent_activities AS (
         SELECT id, branch_id,
                ROW_NUMBER() OVER (PARTITION BY branch_id ORDER BY service_date_local DESC, created_at DESC) AS position
         FROM activities
         WHERE tenant_id = $1
           AND branch_id = ANY($2::uuid[])
           AND activity_type = 'sunday_service'
           AND service_date_local <= TO_CHAR(NOW(), 'YYYY-MM-DD')
           AND status NOT IN ('cancelled', 'not_held')
       ),
       latest_three AS (
         SELECT id, branch_id
         FROM recent_activities
         WHERE position <= 3
       ),
       latest_attendance AS (
         SELECT DISTINCT ON (ar.activity_id, ar.person_id)
                ar.activity_id, ar.person_id, ar.status, la.branch_id
         FROM attendance_records ar
         JOIN latest_three la ON la.id = ar.activity_id
         WHERE ar.tenant_id = $1 AND ar.person_id IS NOT NULL
         ORDER BY ar.activity_id, ar.person_id, ar.recorded_at DESC, ar.id DESC
       ),
       candidates AS (
         SELECT p.id AS person_id, p.full_name, la.branch_id
         FROM latest_attendance la
         JOIN people p ON p.id = la.person_id AND p.tenant_id = $1
         GROUP BY p.id, p.full_name, la.branch_id
         HAVING COUNT(DISTINCT la.activity_id) = 3
            AND COUNT(DISTINCT la.activity_id) FILTER (WHERE la.status = 'absent') = 3
       ),
       inserted AS (
         INSERT INTO care_cases (tenant_id, branch_id, person_id, person_name, bucket, status, notes)
         SELECT $1, candidates.branch_id, candidates.person_id, candidates.full_name,
                'three_service_absences', 'open', 'Created by the three-consecutive-service absence rule.'
         FROM candidates
         WHERE NOT EXISTS (
           SELECT 1 FROM care_cases existing
           WHERE existing.tenant_id = $1
             AND existing.person_id = candidates.person_id
             AND existing.bucket = 'three_service_absences'
             AND existing.status = 'open'
         )
         RETURNING id
       )
       SELECT (SELECT COUNT(*)::int FROM candidates) AS evaluated_count,
              (SELECT COUNT(*)::int FROM inserted) AS created_cases`,
      [access.tenantId, branchScope]
    );
    await client.query("COMMIT");
    return c.json({
      ok: true,
      evaluatedCount: Number(rows[0]?.evaluated_count || 0),
      createdCases: Number(rows[0]?.created_cases || 0),
    });
  } catch (error) {
    await client.query("ROLLBACK");
    throw error;
  } finally {
    client.release();
  }
});

app.get("/care/:id", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.CARE_VIEW, "You do not have permission to view care cases.");
  if (roleErr) return roleErr;
  const caseId = c.req.param("id");
  const pool = getPool();
  const canReadNotes = hasAnyRole(access.authCtx, ROLE_GROUPS.CARE_CONFIDENTIAL_NOTES);
  const [caseRes, notesRes] = await Promise.all([
    pool.query(
      `SELECT id, person_id AS "personId", branch_id AS "branchId", person_name AS "personName",
              bucket, status, deadline_at AS "deadlineAt", notes, created_at AS "createdAt"
       FROM care_cases WHERE id = $1 AND tenant_id = $2 LIMIT 1`,
      [caseId, access.tenantId]
    ),
    canReadNotes
      ? pool.query(
          `SELECT id, author_name AS "authorName", interaction_type AS "interactionType",
                  body_text AS "bodyText", created_at AS "createdAt"
           FROM care_notes WHERE care_case_id = $1 AND tenant_id = $2 ORDER BY created_at DESC`,
          [caseId, access.tenantId]
        )
      : Promise.resolve({ rows: [] as Record<string, unknown>[] }),
  ]);
  if (!caseRes.rows[0]) return errorJson(c, 404, "NOT_FOUND", "Care case not found.");
  const branchErr = enforceBranchAccess(c, access, caseRes.rows[0].branchId ? String(caseRes.rows[0].branchId) : null);
  if (branchErr) return branchErr;
  return c.json({ careCase: caseRes.rows[0], interactions: notesRes.rows });
});

app.get("/finance/overview", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.FINANCE_VIEW, "Financial records are restricted to Senior Pastors and Finance Officers.");
  if (roleErr) return roleErr;

  const selectedBranchId = c.req.query("branchId")?.trim() || null;
  const branchErr = enforceBranchAccess(c, access, selectedBranchId);
  if (branchErr) return branchErr;
  const pool = getPool();
  const [tenantRes, entriesRes, statsRes] = await Promise.all([
    pool.query(`SELECT default_currency FROM tenants WHERE id = $1`, [access.tenantId]),
    pool.query(
      `SELECT id, branch_id AS "branchId", entry_kind AS "entryKind",
              COALESCE(category, 'general') AS category,
              COALESCE(payment_method, 'cash') AS "paymentMethod",
              currency, amount_minor AS "amountMinor",
              (amount_minor::numeric / 100)::text AS "amountMajor",
              COALESCE(is_inter_branch, FALSE) AS "isInterBranch",
              status, transaction_date AS "transactionDate", description, notes, created_at AS "createdAt"
       FROM finance_entries
       WHERE tenant_id = $1
         AND ($2::uuid IS NULL OR branch_id = $2::uuid)
       ORDER BY transaction_date DESC, created_at DESC
       LIMIT 200`,
      [access.tenantId, selectedBranchId && UUID_REGEX.test(selectedBranchId) ? selectedBranchId : null]
    ),
    pool.query(
      `SELECT COALESCE(SUM(ss.offering_amount + ss.tithe_amount), 0)::numeric AS total_service_giving
       FROM service_stats ss
       LEFT JOIN activities a ON a.id = ss.activity_id
       WHERE ss.tenant_id = $1
         AND ($2::uuid IS NULL OR a.branch_id = $2::uuid)`,
      [access.tenantId, selectedBranchId && UUID_REGEX.test(selectedBranchId) ? selectedBranchId : null]
    ),
  ]);

  const defaultCurrency = String(tenantRes.rows[0]?.default_currency || "GHS");
  const serviceGivingMinor = Math.round(Number(statsRes.rows[0]?.total_service_giving || 0) * 100);

  const byCurrency = new Map<
    string,
    {
      currency: string;
      externalIncomePostedMinor: number;
      serviceOfferingsMinor: number;
      externalExpensePostedMinor: number;
      draftPendingIncomeMinor: number;
      eliminatedInterBranchTransferMinor: number;
    }
  >();

  const ensureCurrency = (cur: string) => {
    const code = (cur || defaultCurrency).toUpperCase();
    if (!byCurrency.has(code)) {
      byCurrency.set(code, {
        currency: code,
        externalIncomePostedMinor: 0,
        serviceOfferingsMinor: code === defaultCurrency.toUpperCase() ? serviceGivingMinor : 0,
        externalExpensePostedMinor: 0,
        draftPendingIncomeMinor: 0,
        eliminatedInterBranchTransferMinor: 0,
      });
    }
    return byCurrency.get(code)!;
  };

  if (serviceGivingMinor > 0 || entriesRes.rows.length === 0) {
    ensureCurrency(defaultCurrency);
  }

  let pendingApprovalCount = 0;
  const expenseByDate = new Map<string, number>();
  const expenseByCat = new Map<string, { totalMinor: number; count: number }>();
  let totalPostedExpenseMinor = 0;

  for (const row of entriesRes.rows) {
    const cur = ensureCurrency(String(row.currency || defaultCurrency));
    const amt = Number(row.amountMinor || 0);
    const kind = String(row.entryKind || "income");
    const status = String(row.status || "posted");
    const isInter = Boolean(row.isInterBranch);

    if (status === "pending_approval" || status === "draft") {
      pendingApprovalCount += 1;
      if (kind === "income") cur.draftPendingIncomeMinor += amt;
      continue;
    }
    if (status !== "posted") continue;

    if (kind === "transfer" && isInter) {
      cur.eliminatedInterBranchTransferMinor += amt;
    } else if (kind === "income") {
      cur.externalIncomePostedMinor += amt;
    } else if (kind === "expense") {
      cur.externalExpensePostedMinor += amt;
      totalPostedExpenseMinor += amt;
      const d = String(row.transactionDate || new Date().toISOString().slice(0, 10));
      expenseByDate.set(d, (expenseByDate.get(d) || 0) + amt);
      const cat = String(row.category || "general");
      const prev = expenseByCat.get(cat) || { totalMinor: 0, count: 0 };
      prev.totalMinor += amt;
      prev.count += 1;
      expenseByCat.set(cat, prev);
    }
  }

  const currencyTotals = Array.from(byCurrency.values()).map((cRow) => {
    const totalIncomeMinor = cRow.externalIncomePostedMinor + cRow.serviceOfferingsMinor;
    return {
      ...cRow,
      externalIncomePostedMinor: totalIncomeMinor,
      netBalanceMinor: totalIncomeMinor - cRow.externalExpensePostedMinor,
      expenseRatioPercent:
        totalIncomeMinor > 0
          ? Number(((cRow.externalExpensePostedMinor / totalIncomeMinor) * 100).toFixed(1))
          : null,
    };
  });

  const expensePoints = Array.from(expenseByDate.entries())
    .sort((a, b) => a[0].localeCompare(b[0]))
    .map(([label, minor]) => ({ label, value: Number((minor / 100).toFixed(2)) }));

  const expenseByCategory = Array.from(expenseByCat.entries())
    .map(([category, info]) => ({
      category,
      label: formatCategoryLabel(category),
      totalMinor: info.totalMinor,
      count: info.count,
      sharePercent:
        totalPostedExpenseMinor > 0
          ? Number(((info.totalMinor / totalPostedExpenseMinor) * 100).toFixed(1))
          : 0,
    }))
    .sort((a, b) => b.totalMinor - a.totalMinor);

  const enrichedEntries = entriesRes.rows.map((r) => ({
    ...r,
    categoryLabel: formatCategoryLabel(String(r.category || "general")),
  }));

  return c.json({
    currencyTotals,
    pendingApprovalCount,
    entries: enrichedEntries,
    expenseSeries: {
      currency: defaultCurrency,
      totalMinor: totalPostedExpenseMinor,
      averageMinor: expensePoints.length ? Math.round(totalPostedExpenseMinor / expensePoints.length) : 0,
      deltaPercent: computeDeltaPercent(expensePoints.map((p) => p.value)),
      points: expensePoints,
      byCategory: expenseByCategory,
    },
    funds: DEFAULT_FINANCE_FUNDS,
    accounts: DEFAULT_FINANCE_ACCOUNTS,
    categories: DEFAULT_FINANCE_CATEGORIES,
  });
});

app.post("/finance/entries", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.FINANCE_WRITE, "Only Senior Pastors and Finance Officers can record financial entries.");
  if (roleErr) return roleErr;

  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const entryKindRaw = String(body.entryKind || "expense").toLowerCase().trim();
  const entryKind =
    entryKindRaw === "income" || entryKindRaw === "expense" || entryKindRaw === "transfer"
      ? entryKindRaw
      : "expense";
  const description = String(body.description || "").trim();
  if (!description) {
    return errorJson(c, 400, "VALIDATION_ERROR", "Description is required.");
  }

  let amountMinor = 0;
  if (typeof body.amountMinor === "number" && Number.isFinite(body.amountMinor)) {
    amountMinor = Math.round(body.amountMinor);
  } else {
    const major = Number(String(body.amountMajor ?? "0").replace(/[^0-9.-]/g, ""));
    if (!Number.isFinite(major) || major <= 0) {
      return errorJson(c, 400, "VALIDATION_ERROR", "Amount must be greater than zero.");
    }
    amountMinor = Math.round(major * 100);
  }
  if (amountMinor <= 0) {
    return errorJson(c, 400, "VALIDATION_ERROR", "Amount must be greater than zero.");
  }

  const pool = getPool();
  const idempotencyKey =
    String(c.req.header("x-idempotency-key") || body.clientActionId || "").trim() || null;
  if (idempotencyKey) {
    const dup = await pool.query(
      `SELECT id, entry_kind AS "entryKind", category, payment_method AS "paymentMethod",
              currency, amount_minor AS "amountMinor", (amount_minor::numeric / 100)::text AS "amountMajor",
              status, transaction_date AS "transactionDate", description
       FROM finance_entries
       WHERE tenant_id = $1 AND idempotency_key = $2
       LIMIT 1`,
      [access.tenantId, idempotencyKey]
    );
    if (dup.rows[0]) {
      return c.json({ ok: true, idempotentReplay: true, entry: dup.rows[0] }, 200);
    }
  }

  let branchId = body.branchId && UUID_REGEX.test(String(body.branchId)) ? String(body.branchId) : null;
  if (!branchId) {
    const br = await pool.query(
      `SELECT id FROM branches WHERE tenant_id = $1 ORDER BY is_primary DESC, created_at ASC LIMIT 1`,
      [access.tenantId]
    );
    branchId = br.rows[0]?.id ? String(br.rows[0].id) : null;
  }
  const branchErr = enforceBranchAccess(c, access, branchId);
  if (branchErr) return branchErr;

  const tenantPolicyRes = await pool.query(
    `SELECT require_two_person_finance_approval FROM tenants WHERE id = $1 LIMIT 1`,
    [access.tenantId]
  );
  const requireTwoPerson = Boolean(tenantPolicyRes.rows[0]?.require_two_person_finance_approval ?? true);

  const currency = String(body.currency || "GHS").toUpperCase();
  const category = String(body.category || body.categoryId || (entryKind === "expense" ? "general" : "offering"))
    .toLowerCase()
    .trim();
  const paymentMethod = String(body.paymentMethod || "cash").toLowerCase().trim();
  const transactionDate =
    String(body.transactionDate || "").trim() || new Date().toISOString().slice(0, 10);
  const isInterBranch = Boolean(body.isInterBranchTransfer ?? body.isInterBranch);
  // Enforce server-side two-person approval policy (client cannot bypass to "posted")
  const status = requireTwoPerson || body.requireApproval === true ? "pending_approval" : "posted";
  const notes = body.notes ? String(body.notes).trim() : null;

  const { rows } = await pool.query(
    `INSERT INTO finance_entries (
       tenant_id, branch_id, entry_kind, category, payment_method, currency,
       amount_minor, description, notes, is_inter_branch, created_by_uid, status, transaction_date, idempotency_key
     )
     VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14)
     RETURNING id, entry_kind AS "entryKind", category, payment_method AS "paymentMethod",
               currency, amount_minor AS "amountMinor", (amount_minor::numeric / 100)::text AS "amountMajor",
               status, transaction_date AS "transactionDate", description`,
    [
      access.tenantId,
      branchId,
      entryKind,
      category,
      paymentMethod,
      currency,
      amountMinor,
      description,
      notes,
      isInterBranch,
      user.uid,
      status,
      transactionDate,
      idempotencyKey,
    ]
  );

  return c.json({ ok: true, entry: rows[0] }, 201);
});

app.post("/finance/entries/act", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.FINANCE_WRITE, "Only Senior Pastors and Finance Officers can approve or reject entries.");
  if (roleErr) return roleErr;

  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const entryId = String(body.journalEntryId || body.entryId || "");
  const action = String(body.action || "approve").toLowerCase();
  if (!UUID_REGEX.test(entryId)) return errorJson(c, 400, "VALIDATION_ERROR", "Valid journalEntryId is required.");

  const pool = getPool();
  const [entryRes, tenantPolicyRes] = await Promise.all([
    pool.query(`SELECT id, branch_id, status, created_by_uid FROM finance_entries WHERE id = $1 AND tenant_id = $2 LIMIT 1`, [
      entryId,
      access.tenantId,
    ]),
    pool.query(`SELECT require_two_person_finance_approval FROM tenants WHERE id = $1 LIMIT 1`, [access.tenantId]),
  ]);
  const entry = entryRes.rows[0];
  if (!entry) return errorJson(c, 404, "NOT_FOUND", "Financial entry not found.");
  const branchErr = enforceBranchAccess(c, access, entry.branch_id ? String(entry.branch_id) : null);
  if (branchErr) return branchErr;

  if (entry.status !== "pending_approval" && entry.status !== "draft") {
    return errorJson(c, 409, "INVALID_STATE", `Entry is already '${entry.status}' and cannot be modified.`);
  }

  const requireTwoPerson = Boolean(tenantPolicyRes.rows[0]?.require_two_person_finance_approval ?? true);
  if (action !== "reject" && requireTwoPerson && String(entry.created_by_uid || "") === user.uid) {
    return errorJson(
      c,
      403,
      "SELF_APPROVAL_FORBIDDEN",
      "Two-person finance approval is enabled: the creator of an entry cannot approve their own entry."
    );
  }

  const nextStatus = action === "reject" ? "rejected" : "posted";
  const updated = await pool.query(
    `UPDATE finance_entries
     SET status = $1, approved_by_uid = $2
     WHERE id = $3 AND tenant_id = $4 AND status IN ('pending_approval', 'draft')
     RETURNING id`,
    [nextStatus, user.uid, entryId, access.tenantId]
  );
  if (updated.rows.length === 0) {
    return errorJson(c, 409, "INVALID_STATE", "Entry status changed concurrently.");
  }
  return c.json({ ok: true, status: nextStatus });
});

app.post("/finance/entries/reverse", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.FINANCE_WRITE, "Only Senior Pastors and Finance Officers can reverse financial entries.");
  if (roleErr) return roleErr;

  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const originalId = String(body.originalEntryId || "");
  const reason = String(body.reason || "Audit reversal").trim();
  if (!UUID_REGEX.test(originalId)) return errorJson(c, 400, "VALIDATION_ERROR", "Valid originalEntryId is required.");

  const pool = getPool();
  const orig = await pool.query(`SELECT * FROM finance_entries WHERE id = $1 AND tenant_id = $2 LIMIT 1`, [
    originalId,
    access.tenantId,
  ]);
  if (!orig.rows[0]) return errorJson(c, 404, "NOT_FOUND", "Original entry not found.");
  const o = orig.rows[0];
  const branchErr = enforceBranchAccess(c, access, o.branch_id ? String(o.branch_id) : null);
  if (branchErr) return branchErr;

  if (String(o.status) !== "posted") {
    return errorJson(c, 409, "INVALID_STATE", "Only posted financial entries can be reversed.");
  }
  if (o.reverses_entry_id || Number(o.amount_minor || 0) < 0) {
    return errorJson(c, 409, "INVALID_STATE", "A reversal entry cannot be reversed again.");
  }

  const existingRev = await pool.query(
    `SELECT id FROM finance_entries WHERE tenant_id = $1 AND reverses_entry_id = $2 LIMIT 1`,
    [access.tenantId, originalId]
  );
  if (existingRev.rows[0]) {
    return errorJson(c, 409, "ALREADY_REVERSED", "This financial entry has already been reversed.");
  }

  const rev = await pool.query(
    `INSERT INTO finance_entries (
       tenant_id, branch_id, entry_kind, category, payment_method, currency,
       amount_minor, description, notes, created_by_uid, status, transaction_date, reverses_entry_id
     )
     VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, 'posted', $11, $12)
     RETURNING id`,
    [
      access.tenantId,
      o.branch_id,
      o.entry_kind,
      o.category || "general",
      o.payment_method || "cash",
      o.currency,
      -Math.abs(Number(o.amount_minor || 0)),
      `REVERSAL: ${o.description}`,
      reason,
      user.uid,
      new Date().toISOString().slice(0, 10),
      originalId,
    ]
  );
  return c.json({ ok: true, reversalEntryId: rev.rows[0].id }, 201);
});

app.get("/notifications", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const pool = getPool();
  const { rows } = await pool.query(
    `SELECT id, kind, title, body_preview AS "bodyPreview", deep_link_route AS "deepLinkRoute",
            is_read AS "isRead", created_at AS "createdAt"
     FROM notifications WHERE tenant_id = $1 AND user_uid = $2 ORDER BY created_at DESC LIMIT 50`,
    [access.tenantId, user.uid]
  );
  return c.json({ notifications: rows });
});

app.get("/conversations", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const { rows } = await getPool().query(
    `SELECT conv.id, conv.title, conv.kind,
            latest.body_text AS "lastMessage",
            latest.created_at AS "updatedAt"
     FROM conversation_members cm
     JOIN conversations conv ON conv.id = cm.conversation_id AND conv.tenant_id = cm.tenant_id
     LEFT JOIN LATERAL (
       SELECT body_text, created_at FROM messages
       WHERE tenant_id = conv.tenant_id AND conversation_id = conv.id
       ORDER BY created_at DESC LIMIT 1
     ) latest ON TRUE
     WHERE cm.tenant_id = $1 AND cm.user_uid = $2
     ORDER BY COALESCE(latest.created_at, conv.created_at) DESC
     LIMIT 100`,
    [access.tenantId, user.uid]
  );
  return c.json({ conversations: rows });
});

app.post("/conversations", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const requestedMembers = Array.isArray(body.memberUids)
    ? body.memberUids.map((uid) => String(uid).trim()).filter(Boolean)
    : [];
  const memberUids = Array.from(new Set([user.uid, ...requestedMembers]));
  const title = String(body.title || "").trim();
  if (memberUids.length < 2 || memberUids.length > 50 || title.length < 2 || title.length > 120) {
    return errorJson(c, 400, "VALIDATION_ERROR", "A conversation title and 1–49 other members are required.");
  }
  const pool = getPool();
  const client = await pool.connect();
  try {
    await client.query("BEGIN");
    const memberRes = await client.query(
      `SELECT user_uid FROM tenant_memberships
       WHERE tenant_id = $1 AND user_uid = ANY($2::text[])`,
      [access.tenantId, memberUids]
    );
    if (memberRes.rows.length !== memberUids.length) {
      await client.query("ROLLBACK");
      return errorJson(c, 400, "INVALID_CONVERSATION_MEMBER", "One or more selected users are not members of this church.");
    }
    const kind = memberUids.length === 2 ? "direct" : "group";
    const conversationRes = await client.query(
      `INSERT INTO conversations (tenant_id, kind, title, created_by_uid)
       VALUES ($1, $2, $3, $4) RETURNING id, title, kind`,
      [access.tenantId, kind, title, user.uid]
    );
    const conversation = conversationRes.rows[0];
    await client.query(
      `INSERT INTO conversation_members (tenant_id, conversation_id, user_uid)
       SELECT $1, $2, unnest($3::text[])`,
      [access.tenantId, conversation.id, memberUids]
    );
    await client.query("COMMIT");
    return c.json({ conversation }, 201);
  } catch (error) {
    await client.query("ROLLBACK");
    throw error;
  } finally {
    client.release();
  }
});

app.get("/conversations/:id", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const conversationId = c.req.param("id");
  if (!UUID_REGEX.test(conversationId)) return errorJson(c, 400, "VALIDATION_ERROR", "Conversation ID must be a UUID.");
  const pool = getPool();
  const conversationRes = await pool.query(
    `SELECT conv.id, conv.title, conv.kind
     FROM conversations conv
     JOIN conversation_members cm ON cm.tenant_id = conv.tenant_id AND cm.conversation_id = conv.id
     WHERE conv.tenant_id = $1 AND conv.id = $2 AND cm.user_uid = $3
     LIMIT 1`,
    [access.tenantId, conversationId, user.uid]
  );
  if (!conversationRes.rows[0]) return errorJson(c, 404, "CONVERSATION_NOT_FOUND", "Conversation not found.");
  const messages = await pool.query(
    `SELECT id, sender_uid AS "senderUid", message_type AS "messageType",
            body_text AS "bodyText", created_at AS "createdAt"
     FROM messages
     WHERE tenant_id = $1 AND conversation_id = $2
     ORDER BY created_at ASC
     LIMIT 200`,
    [access.tenantId, conversationId]
  );
  await pool.query(
    `UPDATE conversation_members SET last_read_at = NOW()
     WHERE tenant_id = $1 AND conversation_id = $2 AND user_uid = $3`,
    [access.tenantId, conversationId, user.uid]
  );
  return c.json({ conversation: conversationRes.rows[0], messages: messages.rows });
});

app.post("/messages", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const rl = await checkPersistentRateLimit(`message:${access.tenantId}:${user.uid}`, 60, 60_000);
  if (!rl.allowed) return errorJson(c, 429, "RATE_LIMITED", "Too many messages. Please wait a minute.");
  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const conversationId = String(body.conversationId || "").trim();
  const messageType = String(body.messageType || "text");
  const bodyText = String(body.bodyText || "").trim();
  if (!UUID_REGEX.test(conversationId) || bodyText.length === 0 || bodyText.length > 8_000) {
    return errorJson(c, 400, "VALIDATION_ERROR", "A conversation ID and message text of 1–8,000 characters are required.");
  }
  if (messageType !== "text") {
    return errorJson(c, 501, "MESSAGE_TYPE_UNAVAILABLE", "Only text messages are supported until secure media uploads are configured.");
  }
  const { rows } = await getPool().query(
    `INSERT INTO messages (tenant_id, conversation_id, sender_uid, message_type, body_text)
     SELECT $1, conv.id, $3, 'text', $4
     FROM conversations conv
     JOIN conversation_members cm
       ON cm.tenant_id = conv.tenant_id AND cm.conversation_id = conv.id
     WHERE conv.tenant_id = $1 AND conv.id = $2 AND cm.user_uid = $3
     RETURNING id, sender_uid AS "senderUid", message_type AS "messageType",
               body_text AS "bodyText", created_at AS "createdAt"`,
    [access.tenantId, conversationId, user.uid, bodyText]
  );
  if (!rows[0]) return errorJson(c, 404, "CONVERSATION_NOT_FOUND", "Conversation not found.");
  return c.json({ message: rows[0] }, 201);
});

app.get("/announcements", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const pool = getPool();
  const { rows } = await pool.query(
    `SELECT id, audience_type AS "audienceType", title, body_text AS "bodyText", status, created_at AS "createdAt"
     FROM announcements WHERE tenant_id = $1 ORDER BY created_at DESC LIMIT 50`,
    [access.tenantId]
  );
  return c.json({ announcements: rows });
});

app.post("/announcements/preview", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.ANNOUNCEMENTS_PUBLISH, "You do not have permission to broadcast announcements.");
  if (roleErr) return roleErr;
  const { rows } = await getPool().query(`SELECT COUNT(*)::int AS total FROM people WHERE tenant_id = $1`, [
    access.tenantId,
  ]);
  return c.json({ estimatedRecipients: Number(rows[0]?.total || 0), ok: true });
});

app.post("/announcements", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.ANNOUNCEMENTS_PUBLISH, "You do not have permission to create announcements.");
  if (roleErr) return roleErr;
  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const audienceType = String(body.audienceType || "all_church").trim().toLowerCase();
  if (audienceType === "all_church" && !isSeniorPastorOrOwner(access.authCtx)) {
    return errorJson(c, 403, "FORBIDDEN_BROADCAST_SCOPE", "Only the Senior Pastor can send all-church broadcasts.");
  }
  const title = String(body.title || "").trim();
  const bodyText = String(body.bodyText || body.body || "").trim();
  if (!title || !bodyText) return errorJson(c, 400, "VALIDATION_ERROR", "Title and body are required.");
  const { rows } = await getPool().query(
    `INSERT INTO announcements (tenant_id, audience_type, title, body_text, status)
     VALUES ($1, $2, $3, $4, 'sent')
     RETURNING id, audience_type AS "audienceType", title, body_text AS "bodyText", status, created_at AS "createdAt"`,
    [access.tenantId, audienceType, title, bodyText]
  );
  return c.json({ announcement: rows[0] }, 201);
});

app.post("/announcements/act", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const roleErr = enforceRole(c, access, ROLE_GROUPS.BRANCH_MANAGEMENT, "Only church pastors or admins can moderate announcements.");
  if (roleErr) return roleErr;
  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const id = String(body.announcementId || body.id || "");
  const status = String(body.action || "sent") === "reject" ? "rejected" : "sent";
  if (UUID_REGEX.test(id)) {
    await getPool().query(`UPDATE announcements SET status = $1 WHERE id = $2 AND tenant_id = $3`, [
      status,
      id,
      access.tenantId,
    ]);
  }
  return c.json({ ok: true, status });
});

app.get("/support/tickets", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const { rows } = await getPool().query(
    `SELECT id, subject, description, status, priority, created_at AS "createdAt"
     FROM support_tickets WHERE tenant_id = $1 ORDER BY created_at DESC LIMIT 50`,
    [access.tenantId]
  );
  return c.json({ tickets: rows, grants: [] });
});

app.post("/support/tickets", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const body = (await c.req.json().catch(() => ({}))) as Record<string, unknown>;
  const subject = String(body.subject || "").trim();
  const description = String(body.description || "").trim();
  if (!subject) return errorJson(c, 400, "VALIDATION_ERROR", "Subject is required.");
  const { rows } = await getPool().query(
    `INSERT INTO support_tickets (tenant_id, created_by_uid, subject, description, priority)
     VALUES ($1, $2, $3, $4, $5)
     RETURNING id, subject, description, status, priority, created_at AS "createdAt"`,
    [access.tenantId, user.uid, subject, description, String(body.priority || "normal")]
  );
  return c.json({ ticket: rows[0] }, 201);
});

app.get("/platform/ops", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  if (!isPlatformAdminUser(user)) {
    return errorJson(c, 403, "FORBIDDEN", "Platform operations are restricted to verified platform administrators.");
  }
  const pool = getPool();
  const [tenantsRes, peopleRes, statsRes] = await Promise.all([
    pool.query(`SELECT COUNT(*)::int AS total FROM tenants`),
    pool.query(`SELECT COUNT(*)::int AS total FROM people`),
    pool.query(`SELECT COUNT(*)::int AS total FROM service_stats`),
  ]);
  return c.json({
    tenantsCount: Number(tenantsRes.rows[0]?.total || 0),
    peopleCount: Number(peopleRes.rows[0]?.total || 0),
    serviceStatsCount: Number(statsRes.rows[0]?.total || 0),
    status: "healthy",
  });
});

// 9. Neon Object Storage (S3 presigned URLs)
app.post("/storage/upload-url", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");

  const body = (await c.req.json().catch(() => ({}))) as {
    fileName?: string;
    contentType?: string;
    category?: string;
  };
  const category = String(body.category || "attachments").trim().toLowerCase();
  if (category === "receipts") {
    const roleErr = enforceRole(c, access, ROLE_GROUPS.FINANCE_WRITE, "Only finance staff can upload receipts.");
    if (roleErr) return roleErr;
  } else if (category === "exports" || category === "imports") {
    const roleErr = enforceRole(c, access, ROLE_GROUPS.LEADERSHIP_OVERSIGHT, "Only church leadership can upload exports or imports.");
    if (roleErr) return roleErr;
  } else if (category === "sermon_media") {
    const roleErr = enforceRole(c, access, ["senior_pastor", "branch_pastor", "sermon_publisher", "media_tech"], "You do not have permission to upload sermon media.");
    if (roleErr) return roleErr;
  }

  const validated = validateAndBuildStorageKey({
    tenantId: access.tenantId,
    category,
    fileName: String(body.fileName || ""),
    contentType: String(body.contentType || ""),
  });
  if (!validated.ok) {
    return errorJson(c, 400, "INVALID_UPLOAD", validated.error);
  }

  const uploadUrl = await createPresignedUploadUrl(validated.objectKey, validated.normalizedContentType);
  const downloadUrl = await createPresignedDownloadUrl(validated.objectKey, validated.safeFileName);
  await getPool().query(
    `INSERT INTO storage_objects (tenant_id, object_key, content_type, uploaded_by_uid) VALUES ($1, $2, $3, $4)`,
    [access.tenantId, validated.objectKey, validated.normalizedContentType, user.uid]
  );
  return c.json({ objectKey: validated.objectKey, uploadUrl, downloadUrl });
});

app.post("/modules/:moduleKey", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const moduleKey = c.req.param("moduleKey");
  const allowedModules = new Set([
    "child-checkin",
    "discipleship",
    "welfare",
    "assets",
    "custom-forms",
    "sermon-media",
    "live-broadcast",
  ]);
  if (!allowedModules.has(moduleKey)) return errorJson(c, 404, "MODULE_NOT_FOUND", "Optional module not found.");
  const dbKey = moduleKey.replaceAll("-", "_");
  const moduleRes = await getPool().query(
    `SELECT enabled_modules FROM tenants WHERE id = $1 LIMIT 1`,
    [access.tenantId]
  );
  const enabledModules = moduleRes.rows[0]?.enabled_modules as Record<string, unknown> | undefined;
  if (enabledModules?.[dbKey] !== true) {
    return errorJson(c, 403, "MODULE_DISABLED", "This module is disabled for this church.");
  }
  return errorJson(c, 501, "MODULE_BACKEND_UNAVAILABLE", "This module is not available until its secure data workflow is deployed.");
});

// 11. Neon Realtime (sealed live SQL query)
app.get("/realtime/seal", async (c) => {
  const user = await requireUser(c);
  if (!user) return errorJson(c, 401, "UNAUTHORIZED", "Authentication required.");
  const access = await requireTenantAccess(c, user);
  if (!access) return errorJson(c, 403, "FORBIDDEN", "No access.");
  const result = await sealTenantActivitiesQuery(access.tenantId);
  return c.json(result);
});

export default app;
