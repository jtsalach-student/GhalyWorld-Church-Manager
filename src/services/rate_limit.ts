import { getPool } from "../db/pool.js";

export async function checkPersistentRateLimit(
  key: string,
  maxRequests: number,
  windowMs: number,
  nowMs = Date.now()
): Promise<{ allowed: boolean; retryAfterSeconds: number }> {
  const client = await getPool().connect();
  try {
    await client.query("BEGIN");
    await client.query("SELECT pg_advisory_xact_lock(hashtextextended($1, 0))", [key]);
    const bucketRes = await client.query(
      `SELECT timestamps_ms FROM api_rate_limit_buckets WHERE rate_key = $1 FOR UPDATE`,
      [key]
    );
    const cutoff = nowMs - windowMs;
    const timestamps = (bucketRes.rows[0]?.timestamps_ms as (number | string)[] | undefined ?? [])
      .map(Number)
      .filter((timestamp) => timestamp > cutoff);

    if (timestamps.length >= maxRequests) {
      const retryAfterSeconds = Math.max(
        1,
        Math.ceil(((timestamps[0] ?? nowMs) + windowMs - nowMs) / 1000)
      );
      await client.query(
        `INSERT INTO api_rate_limit_buckets (rate_key, timestamps_ms, updated_at)
         VALUES ($1, $2::bigint[], NOW())
         ON CONFLICT (rate_key)
         DO UPDATE SET timestamps_ms = EXCLUDED.timestamps_ms, updated_at = NOW()`,
        [key, timestamps]
      );
      await client.query("COMMIT");
      return { allowed: false, retryAfterSeconds };
    }

    timestamps.push(nowMs);
    await client.query(
      `INSERT INTO api_rate_limit_buckets (rate_key, timestamps_ms, updated_at)
       VALUES ($1, $2::bigint[], NOW())
       ON CONFLICT (rate_key)
       DO UPDATE SET timestamps_ms = EXCLUDED.timestamps_ms, updated_at = NOW()`,
      [key, timestamps]
    );
    if (Math.random() < 0.01) {
      await client.query(
        `DELETE FROM api_rate_limit_buckets WHERE updated_at < NOW() - INTERVAL '2 days'`
      );
    }
    await client.query("COMMIT");
    return { allowed: true, retryAfterSeconds: 0 };
  } catch (error) {
    await client.query("ROLLBACK");
    throw error;
  } finally {
    client.release();
  }
}
