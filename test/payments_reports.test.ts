import assert from "node:assert/strict";
import { createHmac } from "node:crypto";
import test from "node:test";
import { Pool } from "pg";
import {
  resolveCheckoutPlan,
  verifyPaystackWebhookSignature,
} from "../src/services/payments.js";
import {
  buildChurchReport,
  ChurchReport,
  reportToCsv,
  UnsupportedReportError,
} from "../src/services/reports.js";

test("resolveCheckoutPlan accepts only supported plans and billing cycles", () => {
  assert.deepEqual(resolveCheckoutPlan("standard", "monthly"), {
    planCode: "standard",
    billingCycle: "monthly",
    amountMinor: 25_000,
    currency: "GHS",
  });
  assert.equal(resolveCheckoutPlan("network", "annual")?.amountMinor, 650_000);
  assert.equal(resolveCheckoutPlan("standard", "weekly"), null);
  assert.equal(resolveCheckoutPlan("unknown", "monthly"), null);
});

test("verifyPaystackWebhookSignature accepts a valid HMAC and rejects invalid signatures", () => {
  const rawBody = '{"event":"charge.success","data":{"reference":"checkout-1"}}';
  const secret = "test-webhook-secret";
  const signature = createHmac("sha512", secret).update(rawBody, "utf8").digest("hex");
  const changedSignature = `${signature[0] === "a" ? "b" : "a"}${signature.slice(1)}`;

  assert.equal(verifyPaystackWebhookSignature(rawBody, signature, secret), true);
  assert.equal(verifyPaystackWebhookSignature(rawBody, changedSignature, secret), false);
  assert.equal(verifyPaystackWebhookSignature(rawBody, "not-a-signature", secret), false);
  assert.equal(verifyPaystackWebhookSignature(rawBody, undefined, secret), false);
});

test("reportToCsv quotes values and escapes embedded quotes", () => {
  const report: ChurchReport = {
    reportKey: "REP-01",
    title: "Attendance",
    columns: ["Activity", "Formula"],
    rows: [['Sunday, "Main"', "=1+1"]],
    metrics: [],
    summaryHeadline: "1 reporting row.",
    completenessStatus: "complete",
    incompleteReasons: [],
    periodStart: "2026-01-01",
    periodEnd: "2026-01-31",
  };

  assert.equal(reportToCsv(report), '"Activity","Formula"\r\n"Sunday, ""Main""","\'=1+1"');
});

test("buildChurchReport reports unsupported reports without querying the database", async () => {
  const pool = new Pool({ connectionString: "postgres://localhost/not-used" });
  try {
    await assert.rejects(
      buildChurchReport(pool, "tenant-1", [], "REP-06", {
        fromDate: "2026-01-01",
        toDate: "2026-01-31",
      }),
      (error: unknown) =>
        error instanceof UnsupportedReportError &&
        error.message.includes("does not yet collect")
    );
  } finally {
    await pool.end();
  }
});
