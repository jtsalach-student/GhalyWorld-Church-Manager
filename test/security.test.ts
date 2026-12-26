import assert from "node:assert/strict";
import test from "node:test";
import {
  checkRateLimit,
  generateSecureInviteToken,
  hasAnyRole,
  hasBranchScopeAccess,
  hashInviteToken,
  isPlatformAdminUser,
  isSeniorPastorOrOwner,
  isValidOpaqueSessionToken,
  normalizeMembershipRoles,
  resetRateLimiterForTests,
  resolveAllowedOrigin,
  resolveEffectiveBranchIds,
  ROLE_GROUPS,
  validatePasswordPolicy,
} from "../src/security.js";
import { isValidTenantStorageKey, validateAndBuildStorageKey } from "../src/services/storage.js";

test("resolveAllowedOrigin enforces exact allowlist and blocks arbitrary or wildcard PaaS origins", () => {
  const prodEnv = { NODE_ENV: "production" } as NodeJS.ProcessEnv;
  assert.equal(resolveAllowedOrigin("https://church-manager-e5ec1.web.app", prodEnv), "https://church-manager-e5ec1.web.app");
  assert.equal(resolveAllowedOrigin("https://evil.example.com", prodEnv), null);
  assert.equal(resolveAllowedOrigin("https://attacker-site.vercel.app", prodEnv), null);
  assert.equal(resolveAllowedOrigin("https://attacker-site.web.app", prodEnv), null);
  assert.equal(resolveAllowedOrigin("http://localhost:5050", prodEnv), null);

  const devEnv = { NODE_ENV: "development" } as NodeJS.ProcessEnv;
  assert.equal(resolveAllowedOrigin("http://localhost:5050", devEnv), "http://localhost:5050");

  const customEnv = { NODE_ENV: "production", ALLOWED_ORIGINS: "https://custom.church.org" } as NodeJS.ProcessEnv;
  assert.equal(resolveAllowedOrigin("https://custom.church.org", customEnv), "https://custom.church.org");
});

test("validatePasswordPolicy enforces 8+ char minimum and rejects weak/repetitive/compromised passwords", () => {
  const short = validatePasswordPolicy("Abc123!");
  assert.equal(short.allowed, false);
  assert.equal(short.reasonCode, "TOO_SHORT");

  const common = validatePasswordPolicy("Password123");
  assert.equal(common.allowed, false);
  assert.equal(common.reasonCode, "COMPROMISED");

  const rep = validatePasswordPolicy("ababababab");
  assert.equal(rep.allowed, false);
  assert.equal(rep.reasonCode, "REPETITIVE");

  const ok8 = validatePasswordPolicy("Grace2026!");
  assert.equal(ok8.allowed, true);
  assert.equal(ok8.strength, "fair");

  const strong16 = validatePasswordPolicy("GraceChapelAccra2026!");
  assert.equal(strong16.allowed, true);
  assert.equal(strong16.strength, "strong");
});

test("generateSecureInviteToken produces 128-bit uppercase tokens with canonical SHA-256 hashing", () => {
  const t1 = generateSecureInviteToken();
  const t2 = generateSecureInviteToken();
  assert.match(t1, /^INV-[0-9A-F]{32}$/);
  assert.notEqual(t1, t2);
  assert.equal(hashInviteToken(t1), hashInviteToken(t1.toLowerCase()));
});

test("isValidOpaqueSessionToken prevents cookie header injection", () => {
  assert.equal(isValidOpaqueSessionToken("valid_session.token-1234567890"), true);
  assert.equal(isValidOpaqueSessionToken("abc; admin=true"), false);
  assert.equal(isValidOpaqueSessionToken("token\r\nX-Injected: 1"), false);
  assert.equal(isValidOpaqueSessionToken("short"), false);
});

test("RBAC & branch authorization fail closed for missing roles and unauthorized branches", () => {
  assert.deepEqual(normalizeMembershipRoles(null, false), ["member"]);
  assert.deepEqual(normalizeMembershipRoles([], false), ["member"]);
  assert.deepEqual(normalizeMembershipRoles([], true), ["senior_pastor"]);

  const memberCtx = {
    userUid: "u-member",
    email: "member@church.org",
    isTenantOwner: false,
    roles: ["member"],
    authorizedBranchIds: [],
  };
  assert.equal(isSeniorPastorOrOwner(memberCtx), false);
  assert.equal(hasAnyRole(memberCtx, ROLE_GROUPS.FINANCE_VIEW), false);
  assert.equal(hasAnyRole(memberCtx, ROLE_GROUPS.CARE_CONFIDENTIAL_NOTES), false);
  assert.equal(hasAnyRole(memberCtx, ROLE_GROUPS.CHURCH_SETTINGS), false);
  assert.equal(hasBranchScopeAccess(memberCtx, "branch-a"), false);
  assert.deepEqual(resolveEffectiveBranchIds(memberCtx, ["branch-a", "branch-b"]), []);

  const branchPastorCtx = {
    userUid: "u-bp",
    email: "bp@church.org",
    isTenantOwner: false,
    roles: ["branch_pastor"],
    authorizedBranchIds: ["branch-a"],
  };
  assert.equal(hasBranchScopeAccess(branchPastorCtx, "branch-a"), true);
  assert.equal(hasBranchScopeAccess(branchPastorCtx, "branch-b"), false);
  assert.equal(hasAnyRole(branchPastorCtx, ROLE_GROUPS.FINANCE_VIEW), false);
  assert.equal(hasAnyRole(branchPastorCtx, ROLE_GROUPS.CARE_CONFIDENTIAL_NOTES), true);
  assert.deepEqual(resolveEffectiveBranchIds(branchPastorCtx, ["branch-a", "branch-b"]), ["branch-a"]);
});

test("isPlatformAdminUser fails closed unless explicitly configured", () => {
  const user = { uid: "u-1", email: "user@church.org" };
  assert.equal(isPlatformAdminUser(user, {} as NodeJS.ProcessEnv), false);
  assert.equal(isPlatformAdminUser(user, { PLATFORM_ADMIN_UIDS: "u-1" } as NodeJS.ProcessEnv), true);
  assert.equal(isPlatformAdminUser(user, { PLATFORM_ADMIN_EMAILS: "USER@CHURCH.ORG" } as NodeJS.ProcessEnv), true);
});

test("storage validation blocks XSS MIME types, disallowed extensions, and path traversal", () => {
  const html = validateAndBuildStorageKey({
    tenantId: "t-1",
    category: "attachments",
    fileName: "payload.html",
    contentType: "text/html",
  });
  assert.equal(html.ok, false);

  const svg = validateAndBuildStorageKey({
    tenantId: "t-1",
    category: "attachments",
    fileName: "logo.svg",
    contentType: "image/svg+xml",
  });
  assert.equal(svg.ok, false);

  const traversal = validateAndBuildStorageKey({
    tenantId: "t-1",
    category: "receipts",
    fileName: "../secret.pdf",
    contentType: "application/pdf",
  });
  assert.equal(traversal.ok, false);

  const valid = validateAndBuildStorageKey({
    tenantId: "t-1",
    category: "receipts",
    fileName: "offering-receipt.pdf",
    contentType: "application/pdf",
  });
  assert.equal(valid.ok, true);
  if (valid.ok) {
    assert.equal(isValidTenantStorageKey("t-1", "receipts", valid.objectKey), true);
    assert.equal(isValidTenantStorageKey("t-1", "attachments", valid.objectKey), false);
    assert.equal(isValidTenantStorageKey("t-2", "receipts", valid.objectKey), false);
  }
});

test("rate limiter caps bursts", () => {
  resetRateLimiterForTests();
  assert.equal(checkRateLimit("k1", 2, 60_000, 1000).allowed, true);
  assert.equal(checkRateLimit("k1", 2, 60_000, 2000).allowed, true);
  const third = checkRateLimit("k1", 2, 60_000, 3000);
  assert.equal(third.allowed, false);
  assert.ok(third.retryAfterSeconds > 0);
});
