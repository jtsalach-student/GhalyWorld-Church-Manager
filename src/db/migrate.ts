import { config } from "dotenv";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { createDirectPool } from "./pool.js";

config({ path: ".env.local" });
config();

async function main() {
  const sql = readFileSync(resolve(process.cwd(), "src/db/schema.sql"), "utf8");
  const pool = createDirectPool();
  try {
    await pool.query(sql);
    const { rows } = await pool.query(
      `SELECT tablename FROM pg_tables WHERE schemaname = 'public' ORDER BY tablename`
    );
    console.log("Applied schema to Lakebase Postgres. Public tables:", rows.map((r) => r.tablename).join(", "));
  } finally {
    await pool.end();
  }
}

main().catch((err) => {
  console.error("Migration failed:", err);
  process.exit(1);
});
