import { createRemoteJWKSet, jwtVerify } from "jose";
import { isValidOpaqueSessionToken } from "../security.js";

export interface AuthenticatedUser {
  uid: string;
  email: string;
  displayName: string;
}

let _jwks: ReturnType<typeof createRemoteJWKSet> | null = null;

function getAuthBaseUrl(): string {
  const url = process.env.NEON_AUTH_BASE_URL;
  if (!url) throw new Error("NEON_AUTH_BASE_URL is not configured.");
  return url.replace(/\/$/, "");
}

function getJwks() {
  if (_jwks) return _jwks;
  const jwksUrl = process.env.NEON_AUTH_JWKS_URL || `${getAuthBaseUrl()}/.well-known/jwks.json`;
  _jwks = createRemoteJWKSet(new URL(jwksUrl));
  return _jwks;
}

export async function signUpWithNeonAuth(params: {
  email: string;
  password: string;
  name: string;
}): Promise<{ user: AuthenticatedUser; token: string }> {
  const baseUrl = getAuthBaseUrl();
  const origin = new URL(baseUrl).origin;
  const resp = await fetch(`${baseUrl}/sign-up/email`, {
    method: "POST",
    headers: {
      "content-type": "application/json",
      origin,
    },
    body: JSON.stringify({
      email: params.email.trim().toLowerCase(),
      password: params.password,
      name: params.name.trim(),
    }),
  });

  const data = (await resp.json().catch(() => ({}))) as Record<string, unknown>;
  if (!resp.ok) {
    const msg =
      (data.message as string | undefined) ||
      (data.error as { message?: string } | undefined)?.message ||
      `Sign up failed (${resp.status}).`;
    throw new Error(msg);
  }

  const setCookie = resp.headers.get("set-cookie") || "";
  const rawUser = (data.user as Record<string, unknown> | undefined) ?? {};
  const jwt = await exchangeSessionForJwt(baseUrl, origin, setCookie, data.token as string | undefined);

  return {
    user: {
      uid: String(rawUser.id || ""),
      email: String(rawUser.email || params.email),
      displayName: String(rawUser.name || params.name),
    },
    token: jwt || String(data.token || ""),
  };
}

export async function signInWithNeonAuth(params: {
  email: string;
  password: string;
}): Promise<{ user: AuthenticatedUser; token: string }> {
  const baseUrl = getAuthBaseUrl();
  const origin = new URL(baseUrl).origin;
  const resp = await fetch(`${baseUrl}/sign-in/email`, {
    method: "POST",
    headers: {
      "content-type": "application/json",
      origin,
    },
    body: JSON.stringify({
      email: params.email.trim().toLowerCase(),
      password: params.password,
    }),
  });

  const data = (await resp.json().catch(() => ({}))) as Record<string, unknown>;
  if (!resp.ok) {
    const msg =
      (data.message as string | undefined) ||
      (data.error as { message?: string } | undefined)?.message ||
      `Sign in failed (${resp.status}).`;
    throw new Error(msg);
  }

  const setCookie = resp.headers.get("set-cookie") || "";
  const rawUser = (data.user as Record<string, unknown> | undefined) ?? {};
  const jwt = await exchangeSessionForJwt(baseUrl, origin, setCookie, data.token as string | undefined);

  return {
    user: {
      uid: String(rawUser.id || ""),
      email: String(rawUser.email || params.email),
      displayName: String(rawUser.name || params.email),
    },
    token: jwt || String(data.token || ""),
  };
}

async function exchangeSessionForJwt(
  baseUrl: string,
  origin: string,
  setCookie: string,
  sessionToken?: string
): Promise<string | null> {
  const headers: Record<string, string> = { origin };
  if (setCookie) {
    const cookiePairs = setCookie
      .split(",")
      .map((c) => c.split(";")[0]?.trim())
      .filter(Boolean)
      .join("; ");
    if (cookiePairs) headers.cookie = cookiePairs;
  }
  if (sessionToken && isValidOpaqueSessionToken(sessionToken)) {
    headers.authorization = `Bearer ${sessionToken}`;
  }

  try {
    const tokenResp = await fetch(`${baseUrl}/token`, { method: "GET", headers });
    if (tokenResp.ok) {
      const tokenData = (await tokenResp.json().catch(() => ({}))) as Record<string, unknown>;
      if (typeof tokenData.token === "string" && tokenData.token.length > 0) {
        return tokenData.token;
      }
    }
  } catch {
    // Fall back to session token if JWT plugin endpoint is unavailable
  }
  return null;
}

export async function verifyBearerUser(authHeader: string | undefined): Promise<AuthenticatedUser | null> {
  if (!authHeader) return null;
  const match = /^Bearer\s+(.+)$/i.exec(authHeader.trim());
  if (!match) return null;
  const token = match[1].trim();
  if (!token) return null;

  const baseUrl = getAuthBaseUrl();
  const origin = new URL(baseUrl).origin;

  // 1. Verify 3-part JWT strictly against NEON_AUTH_JWKS_URL (never fall through on forged/expired JWTs)
  if (token.split(".").length === 3) {
    try {
      const issuer = process.env.NEON_AUTH_ISSUER?.trim() || origin;
      const audience = process.env.NEON_AUTH_AUDIENCE?.trim();
      const { payload } = await jwtVerify(token, getJwks(), {
        algorithms: ["RS256", "EdDSA", "ES256"],
        issuer: [issuer, baseUrl],
        ...(audience ? { audience } : {}),
      });
      const uid = String(payload.sub || payload.userId || "");
      if (!uid) return null;
      return {
        uid,
        email: String(payload.email || ""),
        displayName: String(payload.name || payload.email || "User"),
      };
    } catch {
      return null;
    }
  }

  // 2. Verify opaque Better Auth session token (strictly sanitized to prevent cookie header injection)
  if (!isValidOpaqueSessionToken(token)) {
    return null;
  }

  const resp = await fetch(`${baseUrl}/get-session`, {
    method: "GET",
    headers: {
      origin,
      authorization: `Bearer ${token}`,
      cookie: `__Secure-neon-auth.session_token=${token}; better-auth.session_token=${token}`,
    },
  });
  if (!resp.ok) return null;
  const data = (await resp.json().catch(() => null)) as { user?: Record<string, unknown> } | null;
  if (!data?.user?.id) return null;
  return {
    uid: String(data.user.id),
    email: String(data.user.email || ""),
    displayName: String(data.user.name || data.user.email || "User"),
  };
}
