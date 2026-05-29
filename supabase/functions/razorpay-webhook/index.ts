import { createClient } from "https://esm.sh/@supabase/supabase-js@2.45.4";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type, x-razorpay-signature",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

type RazorpayWebhookPayload = {
  event?: string;
  payload?: {
    payment?: { entity?: Record<string, unknown> };
    payment_link?: { entity?: Record<string, unknown> };
  };
};

type SupabaseClientLike = {
  from: (table: string) => {
    update: (values: Record<string, unknown>) => {
      eq: (column: string, value: string) => Promise<unknown>;
    };
  };
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed" }, 405);
  }

  const secret = Deno.env.get("RAZORPAY_WEBHOOK_SECRET");
  if (!secret) {
    return jsonResponse({ error: "Webhook secret not configured" }, 500);
  }

  const signature = req.headers.get("x-razorpay-signature") ?? "";
  const rawBody = await req.text();

  const isValid = await verifySignature(rawBody, signature, secret);
  if (!isValid) {
    return jsonResponse({ error: "Invalid signature" }, 401);
  }

  let payload: RazorpayWebhookPayload;
  try {
    payload = JSON.parse(rawBody) as RazorpayWebhookPayload;
  } catch (error) {
    console.log("Webhook JSON parse failed", error);
    return jsonResponse({ error: "Invalid JSON" }, 400);
  }

  const event = payload.event ?? "";
  if (event.trim().length == 0) {
    return jsonResponse({ error: "Missing event" }, 400);
  }

  const paymentEntity = payload.payload?.payment?.entity ?? {};
  const paymentLinkEntity = payload.payload?.payment_link?.entity ?? {};

  const transactionId = asString(paymentEntity["id"]);
  const referenceId = asString(paymentLinkEntity["reference_id"]);
  const notesFromPayment = asRecord(paymentEntity["notes"]);
  const notesFromPaymentLink = asRecord(paymentLinkEntity["notes"]);
  const appOrderId =
    referenceId ||
    asString(notesFromPayment["app_order_id"]) ||
    asString(notesFromPaymentLink["app_order_id"]);

  if (transactionId.trim().length == 0 || appOrderId.trim().length == 0) {
    return jsonResponse({
      status: "ignored",
      reason: "Missing transaction_id or app_order_id",
    });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !serviceRoleKey) {
    return jsonResponse({ error: "Supabase env not configured" }, 500);
  }

  const supabase = createClient(supabaseUrl, serviceRoleKey) as SupabaseClientLike;

  await supabase
    .from("orders")
    .update({ transaction_id: transactionId })
    .eq("order_id", appOrderId);

  await supabase
    .from("requirements")
    .update({ is_fixed: true })
    .eq("order_id", appOrderId);

  return jsonResponse({ status: "ok" });
});

async function verifySignature(
  body: string,
  signature: string,
  secret: string,
): Promise<boolean> {
  const encoder = new TextEncoder();
  const key = await crypto.subtle.importKey(
    "raw",
    encoder.encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const digest = await crypto.subtle.sign(
    "HMAC",
    key,
    encoder.encode(body),
  );
  const expected = toHex(new Uint8Array(digest));
  return expected === signature;
}

function toHex(bytes: Uint8Array) {
  return Array.from(bytes)
    .map((byte) => byte.toString(16).padStart(2, "0"))
    .join("");
}

function asString(value: unknown) {
  return typeof value === "string" ? value : "";
}

function asRecord(value: unknown) {
  return value && typeof value === "object" ? (value as Record<string, unknown>) : {};
}

function jsonResponse(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      ...corsHeaders,
      "Content-Type": "application/json",
    },
  });
}
