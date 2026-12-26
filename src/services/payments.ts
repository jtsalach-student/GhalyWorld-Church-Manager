import { createHmac, timingSafeEqual } from "node:crypto";

export interface CheckoutPlan {
  planCode: "standard" | "network";
  billingCycle: "monthly" | "annual";
  amountMinor: number;
  currency: "GHS";
}

const PLAN_PRICES: Record<string, Record<string, number>> = {
  standard: { monthly: 25_000, annual: 250_000 },
  network: { monthly: 65_000, annual: 650_000 },
};

export function resolveCheckoutPlan(planCode: unknown, billingCycle: unknown): CheckoutPlan | null {
  if (typeof planCode !== "string" || typeof billingCycle !== "string") return null;
  const amountMinor = PLAN_PRICES[planCode]?.[billingCycle];
  if (!amountMinor) return null;
  return {
    planCode: planCode as CheckoutPlan["planCode"],
    billingCycle: billingCycle as CheckoutPlan["billingCycle"],
    amountMinor,
    currency: "GHS",
  };
}

export function getPaystackSecret(env: NodeJS.ProcessEnv = process.env): string {
  const secret = env.PAYSTACK_SECRET_KEY?.trim();
  if (!secret) throw new Error("PAYSTACK_SECRET_KEY is not configured.");
  return secret;
}

export async function initializePaystackTransaction(params: {
  email: string;
  reference: string;
  plan: CheckoutPlan;
  env?: NodeJS.ProcessEnv;
  fetcher?: typeof fetch;
}): Promise<{ authorizationUrl: string; reference: string }> {
  const env = params.env ?? process.env;
  const secret = getPaystackSecret(env);
  const callbackUrl = env.PAYSTACK_CALLBACK_URL?.trim();
  if (!callbackUrl) throw new Error("PAYSTACK_CALLBACK_URL is not configured.");

  const response = await (params.fetcher ?? fetch)("https://api.paystack.co/transaction/initialize", {
    method: "POST",
    headers: {
      authorization: `Bearer ${secret}`,
      "content-type": "application/json",
    },
    body: JSON.stringify({
      email: params.email,
      reference: params.reference,
      amount: params.plan.amountMinor,
      currency: params.plan.currency,
      callback_url: callbackUrl,
      metadata: {
        planCode: params.plan.planCode,
        billingCycle: params.plan.billingCycle,
      },
    }),
    signal: AbortSignal.timeout(10_000),
  });
  const result = await response.json().catch(() => null) as {
    status?: boolean;
    message?: string;
    data?: { authorization_url?: string; reference?: string };
  } | null;
  if (!response.ok || result?.status !== true ||
      typeof result.data?.authorization_url !== "string" ||
      result.data.reference !== params.reference) {
    throw new Error("Paystack could not initialize this checkout.");
  }
  return {
    authorizationUrl: result.data.authorization_url,
    reference: params.reference,
  };
}

export async function verifyPaystackTransaction(params: {
  reference: string;
  env?: NodeJS.ProcessEnv;
  fetcher?: typeof fetch;
}): Promise<{
  status: string;
  reference: string;
  amount: number;
  currency: string;
  email: string;
}> {
  const secret = getPaystackSecret(params.env ?? process.env);
  const response = await (params.fetcher ?? fetch)(
    `https://api.paystack.co/transaction/verify/${encodeURIComponent(params.reference)}`,
    {
      headers: { authorization: `Bearer ${secret}` },
      signal: AbortSignal.timeout(10_000),
    }
  );
  const result = await response.json().catch(() => null) as {
    status?: boolean;
    data?: {
      status?: string;
      reference?: string;
      amount?: number;
      currency?: string;
      customer?: { email?: string };
    };
  } | null;
  if (!response.ok || result?.status !== true || !result.data) {
    throw new Error("Paystack could not verify this transaction.");
  }
  return {
    status: String(result.data.status || ""),
    reference: String(result.data.reference || ""),
    amount: Number(result.data.amount),
    currency: String(result.data.currency || ""),
    email: String(result.data.customer?.email || "").trim().toLowerCase(),
  };
}

export function verifyPaystackWebhookSignature(
  rawBody: string,
  signature: string | undefined,
  secret: string
): boolean {
  if (!signature || !/^[a-f0-9]{128}$/i.test(signature)) return false;
  const expected = createHmac("sha512", secret).update(rawBody, "utf8").digest();
  const received = Buffer.from(signature, "hex");
  return received.length === expected.length && timingSafeEqual(received, expected);
}
