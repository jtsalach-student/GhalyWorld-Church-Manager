import { createRealtime, pgParam, rawSql } from "@neon/realtime/server";

let _realtime: ReturnType<typeof createRealtime> | null = null;

function resolveDbName(): string {
  const url = process.env.DATABASE_URL;
  if (!url) return "neondb";
  try {
    const db = new URL(url).pathname.replace(/^\//, "");
    return db || "neondb";
  } catch {
    return "neondb";
  }
}

export function getRealtimeServer() {
  if (_realtime) return _realtime;
  const secret = process.env.NEON_REALTIME_SECRET;
  if (!secret) {
    throw new Error("NEON_REALTIME_SECRET is required.");
  }
  _realtime = createRealtime({ secret, db: resolveDbName() });
  return _realtime;
}

export async function sealTenantActivitiesQuery(tenantId: string) {
  const secret = process.env.NEON_REALTIME_SECRET;
  if (!secret) {
    return {
      ok: false,
      realtimeUrl: process.env.NEON_REALTIME_URL || null,
      warning: "NEON_REALTIME_SECRET is not set in this runtime.",
    };
  }
  const realtime = getRealtimeServer();
  const query = rawSql<{ id: string; title: string; service_date_local: string; status: string }>(
    `SELECT id, title, service_date_local, status FROM activities WHERE tenant_id = ${pgParam.text("uuid", tenantId)} ORDER BY service_date_local DESC LIMIT 25`
  );
  const sealed = await realtime.seal({ query });
  return {
    ok: true,
    realtimeUrl: process.env.NEON_REALTIME_URL || null,
    sealed,
  };
}
