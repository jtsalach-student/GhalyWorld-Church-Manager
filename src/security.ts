import { createHash, randomBytes } from "node:crypto";

export const PASSWORD_MIN_LENGTH = 8;
export const PASSWORD_MAX_LENGTH = 128;

const COMMON_COMPROMISED_PASSWORDS = new Set([
  "password",
  "password1",
  "password12",
  "password123",
  "password1234",
  "password1234567",
  "password12345678",
  "12345678",
  "123456789",
  "1234567890",
  "123456789012345",
  "1234567890123456",
  "qwerty123",
  "qwertyui",
  "qwertyuiop",
  "qwertyuiopasdfg",
  "letmein1",
  "letmein123",
  "letmeinplease123",
  "welcome1",
  "welcome123",
  "welcome12345678",
  "admin123",
  "admin1234",
  "admin1234567890",
  "church123",
  "churchmanager",
  "churchmanager123",
  "ghalyworld",
  "ghalyworldchurch",
  "iloveyou",
  "iloveyousomuch1",
  "aaaaaaaa",
  "00000000",
]);

export interface PasswordCheckResult {
  allowed: boolean;
  strength: "weak" | "fair" | "strong";
  reasonCode: "OK" | "TOO_SHORT" | "TOO_LONG" | "REPETITIVE" | "COMPROMISED";
  message: string;
}

export function validatePasswordPolicy(password: string): PasswordCheckResult {
  if (typeof password !== "string" || password.length < PASSWORD_MIN_LENGTH) {
    return {
      allowed: false,
      strength: "weak",
      reasonCode: "TOO_SHORT",
      message: `Password must be at least ${PASSWORD_MIN_LENGTH} characters.`,
    };
  }
  if (password.length > PASSWORD_MAX_LENGTH) {
    return {
      allowed: false,
      strength: "weak",
      reasonCode: "TOO_LONG",
      message: `Password must not exceed ${PASSWORD_MAX_LENGTH} characters.`,
    };
  }
  const normalized = password.toLowerCase().replace(/\s+/g, "");
  if (COMMON_COMPROMISED_PASSWORDS.has(normalized)) {
    return {
      allowed: false,
      strength: "weak",
      reasonCode: "COMPROMISED",
      message: "This password is too common. Choose a stronger, unique password.",
    };
  }
  if (new Set(password).size < 4) {
    return {
      allowed: false,
      strength: "weak",
      reasonCode: "REPETITIVE",
      message: "Use more varied characters so your password is not easily guessed.",
    };
  }
  const strength = password.length >= 16 ? "strong" : "fair";
  return {
    allowed: true,
    strength,
    reasonCode: "OK",
    message: strength === "strong" ? "Strong password (16+ characters)." : `Acceptable password (${PASSWORD_MIN_LENGTH}+ characters).`,
  };
}

// Strict CORS origin resolution — never reflects arbitrary origins
const STATIC_ALLOWED_ORIGINS = new Set<string>([
  "https://ghalyworld-church-manager.vercel.app",
  "https://church-manager-e5ec1.web.app",
  "https://church-manager-e5ec1.firebaseapp.com",
  "https://ghalyworld.com",
  "https://www.ghalyworld.com",
  "https://app.ghalyworld.com",
]);

export function resolveAllowedOrigin(origin: string | undefined, env: NodeJS.ProcessEnv = process.env): string | null {
  if (!origin) return null;
  const trimmed = origin.trim();
  if (!trimmed) return null;

  if (STATIC_ALLOWED_ORIGINS.has(trimmed)) {
    return trimmed;
  }

  const configured = (env.ALLOWED_ORIGINS || "")
    .split(",")
    .map((s) => s.trim())
    .filter(Boolean);
  if (configured.includes(trimmed)) {
    return trimmed;
  }

  const isProd = env.NODE_ENV === "production";
  const allowLocalhost = !isProd || env.ALLOW_LOCALHOST_CORS === "true";
  if (allowLocalhost && /^https?:\/\/(localhost|127\.0\.0\.1|10\.0\.2\.2)(:\d+)?$/i.test(trimmed)) {
    return trimmed;
  }

  return null;
}

// Opaque session token validation (prevents header/cookie injection)
export function isValidOpaqueSessionToken(token: string): boolean {
  return /^[A-Za-z0-9._~-]{16,512}$/.test(token);
}

// Cryptographically secure invitation tokens (128-bit uppercase hex, safe for case-insensitive entry) + SHA-256 hashing
export function generateSecureInviteToken(): string {
  return `INV-${randomBytes(16).toString("hex").toUpperCase()}`;
}

export function hashInviteToken(token: string): string {
  return createHash("sha256").update(token.trim().toUpperCase(), "utf8").digest("hex");
}

// Platform Admin verification
export function isPlatformAdminUser(
  user: { uid: string; email: string },
  env: NodeJS.ProcessEnv = process.env
): boolean {
  const allowedUids = (env.PLATFORM_ADMIN_UIDS || "")
    .split(",")
    .map((s) => s.trim())
    .filter(Boolean);
  if (allowedUids.includes(user.uid)) return true;

  const allowedEmails = (env.PLATFORM_ADMIN_EMAILS || "")
    .split(",")
    .map((s) => s.trim().toLowerCase())
    .filter(Boolean);
  if (user.email && allowedEmails.includes(user.email.trim().toLowerCase())) return true;

  return false;
}

// RBAC & Branch Authorization Helpers (fail closed)
export const ALL_VALID_ROLES = new Set<string>([
  "senior_pastor",
  "branch_pastor",
  "church_admin",
  "finance_officer",
  "care_coordinator",
  "care_worker",
  "group_leader",
  "co_leader",
  "service_recorder",
  "attendance_volunteer",
  "usher_greeter",
  "sunday_school_pastor",
  "sermon_publisher",
  "media_tech",
  "member",
]);

export interface MembershipAuthContext {
  userUid: string;
  email: string;
  isTenantOwner: boolean;
  roles: string[];
  authorizedBranchIds: string[];
}

export function normalizeMembershipRoles(rawRoles: unknown, isTenantOwner: boolean): string[] {
  const list = Array.isArray(rawRoles)
    ? rawRoles.map((r) => String(r || "").trim()).filter((r) => r.length > 0)
    : [];
  const unique = Array.from(new Set(list));
  if (isTenantOwner && !unique.includes("senior_pastor")) {
    unique.unshift("senior_pastor");
  }
  // Fail closed to least-privilege "member" when roles are missing/empty
  return unique.length > 0 ? unique : ["member"];
}

export function normalizeAuthorizedBranchIds(raw: unknown): string[] {
  if (!Array.isArray(raw)) return [];
  return Array.from(new Set(raw.map((b) => String(b || "").trim()).filter(Boolean)));
}

export function isSeniorPastorOrOwner(ctx: MembershipAuthContext): boolean {
  return ctx.isTenantOwner || ctx.roles.includes("senior_pastor");
}

export function hasAnyRole(ctx: MembershipAuthContext, allowedRoles: readonly string[]): boolean {
  if (ctx.isTenantOwner) return true;
  return ctx.roles.some((r) => allowedRoles.includes(r));
}

export function hasBranchScopeAccess(ctx: MembershipAuthContext, branchId: string | null | undefined): boolean {
  if (!branchId) return true;
  if (isSeniorPastorOrOwner(ctx)) return true;
  // Fail closed: non-senior roles with empty authorizedBranchIds have NO branch access
  return ctx.authorizedBranchIds.includes(branchId);
}

export function resolveEffectiveBranchIds(ctx: MembershipAuthContext, allTenantBranchIds: string[]): string[] {
  if (isSeniorPastorOrOwner(ctx)) return allTenantBranchIds;
  return allTenantBranchIds.filter((id) => ctx.authorizedBranchIds.includes(id));
}

export const ROLE_GROUPS = {
  SENIOR_ONLY: ["senior_pastor"] as const,
  CHURCH_SETTINGS: ["senior_pastor", "church_admin"] as const,
  BRANCH_MANAGEMENT: ["senior_pastor", "branch_pastor", "church_admin"] as const,
  LEADERSHIP_OVERSIGHT: ["senior_pastor", "branch_pastor", "church_admin"] as const,
  FINANCE_VIEW: ["senior_pastor", "finance_officer"] as const,
  FINANCE_WRITE: ["senior_pastor", "finance_officer"] as const,
  CARE_VIEW: [
    "senior_pastor",
    "branch_pastor",
    "church_admin",
    "care_coordinator",
    "care_worker",
    "group_leader",
    "co_leader",
    "sunday_school_pastor",
  ] as const,
  CARE_CONFIDENTIAL_NOTES: [
    "senior_pastor",
    "branch_pastor",
    "care_coordinator",
    "care_worker",
    "sunday_school_pastor",
  ] as const,
  PEOPLE_DIRECTORY: [
    "senior_pastor",
    "branch_pastor",
    "church_admin",
    "care_coordinator",
    "care_worker",
    "group_leader",
    "co_leader",
    "service_recorder",
    "attendance_volunteer",
    "usher_greeter",
    "sunday_school_pastor",
  ] as const,
  PEOPLE_WRITE: [
    "senior_pastor",
    "branch_pastor",
    "church_admin",
    "care_coordinator",
    "care_worker",
    "group_leader",
    "co_leader",
    "service_recorder",
    "attendance_volunteer",
    "usher_greeter",
    "sunday_school_pastor",
  ] as const,
  GROUPS_MANAGE: [
    "senior_pastor",
    "branch_pastor",
    "church_admin",
    "group_leader",
    "co_leader",
    "sunday_school_pastor",
  ] as const,
  ACTIVITIES_MANAGE: [
    "senior_pastor",
    "branch_pastor",
    "church_admin",
    "group_leader",
    "co_leader",
    "service_recorder",
    "sunday_school_pastor",
  ] as const,
  ATTENDANCE_RECORD: [
    "senior_pastor",
    "branch_pastor",
    "church_admin",
    "group_leader",
    "co_leader",
    "service_recorder",
    "attendance_volunteer",
    "usher_greeter",
    "sunday_school_pastor",
  ] as const,
  ANNOUNCEMENTS_PUBLISH: [
    "senior_pastor",
    "branch_pastor",
    "church_admin",
    "group_leader",
    "sunday_school_pastor",
  ] as const,
};

// Lightweight sliding-window in-memory rate limiter per isolate
const rateBuckets = new Map<string, number[]>();

export function checkRateLimit(key: string, maxRequests: number, windowMs: number, nowMs = Date.now()): {
  allowed: boolean;
  retryAfterSeconds: number;
} {
  const cutoff = nowMs - windowMs;
  const existing = (rateBuckets.get(key) || []).filter((ts) => ts > cutoff);
  if (existing.length >= maxRequests) {
    const oldest = existing[0] ?? nowMs;
    const retryAfterSeconds = Math.max(1, Math.ceil((oldest + windowMs - nowMs) / 1000));
    rateBuckets.set(key, existing);
    return { allowed: false, retryAfterSeconds };
  }
  existing.push(nowMs);
  rateBuckets.set(key, existing);
  if (rateBuckets.size > 5000) {
    for (const [k, timestamps] of rateBuckets.entries()) {
      if (timestamps.every((t) => t <= cutoff)) rateBuckets.delete(k);
    }
  }
  return { allowed: true, retryAfterSeconds: 0 };
}

export function resetRateLimiterForTests(): void {
  rateBuckets.clear();
}
