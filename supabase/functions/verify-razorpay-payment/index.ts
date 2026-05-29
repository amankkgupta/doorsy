import { createClient } from "https://esm.sh/@supabase/supabase-js@2.45.4";

export const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

async function hmacSha256(message: string, secret: string) {
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );

  const signature = await crypto.subtle.sign(
    "HMAC",
    key,
    new TextEncoder().encode(message),
  );

  return Array.from(new Uint8Array(signature))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

type VerifyPayload = {
  order_id?: string;
  payment_id?: string;
  signature?: string;
  app_order_id?: string;
  payment_link_id?: string;
  payment_link_reference_id?: string;
  payment_link_status?: string;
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

  try {
    const {
      order_id,
      payment_id,
      signature,
      app_order_id,
      payment_link_id,
      payment_link_reference_id,
      payment_link_status,
    } =
      (await req.json()) as VerifyPayload;

    const isPaymentLinkVerification =
      Boolean(payment_link_id && payment_link_reference_id && payment_link_status);

    if (!payment_id || !signature || (!order_id && !isPaymentLinkVerification)) {
      return new Response(
        JSON.stringify({ error: "Missing required fields." }),
        {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      );
    }

    const keyId = Deno.env.get("RAZORPAY_KEY_ID") ?? "";
    const keySecret = Deno.env.get("RAZORPAY_KEY_SECRET") ?? "";

    if (!keyId || !keySecret) {
      return new Response(
        JSON.stringify({ error: "Razorpay keys are not configured." }),
        {
          status: 500,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      );
    }

    const signaturePayload = isPaymentLinkVerification
      ? `${payment_link_id}|${payment_link_reference_id}|${payment_link_status}|${payment_id}`
      : `${order_id}|${payment_id}`;

    const expectedSignature = await hmacSha256(signaturePayload, keySecret);

    if (expectedSignature != signature) {
      return new Response(
        JSON.stringify({ order_status: "failed", error: "Invalid signature" }),
        {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      );
    }

    const paymentResponse = await fetch(
      `https://api.razorpay.com/v1/payments/${payment_id}`,
      {
        headers: {
          Authorization: `Basic ${btoa(`${keyId}:${keySecret}`)}`,
          "Content-Type": "application/json",
        },
      },
    );

    const paymentData = await paymentResponse.json();

    if (!paymentResponse.ok) {
      return new Response(JSON.stringify(paymentData), {
        status: paymentResponse.status,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const paid =
      paymentData.status === "captured" ||
      paymentData.status === "authorized";
    const resolvedAppOrderId =
      app_order_id ?? payment_link_reference_id ?? asString(paymentData.notes?.app_order_id);

    if (paid && resolvedAppOrderId.trim().length > 0) {
      await updateAppPaymentRecord(resolvedAppOrderId, payment_id);
    }

    return new Response(
      JSON.stringify({
        order_status: paid ? "paid" : paymentData.status ?? "failed",
        payment_id,
        razorpay_order_id: order_id,
        app_order_id: resolvedAppOrderId,
      }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      },
    );
  } catch (error) {
    console.log(error);
    return new Response(
      JSON.stringify({ error: (error as Error).message ?? "Unexpected error." }),
      {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      },
    );
  }
});

async function updateAppPaymentRecord(appOrderId: string, paymentId: string) {
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !serviceRoleKey) {
    console.log("Supabase env not configured; skipping app payment update.");
    return;
  }

  const supabase = createClient(
    supabaseUrl,
    serviceRoleKey,
  ) as SupabaseClientLike;

  await supabase
    .from("orders")
    .update({ transaction_id: paymentId })
    .eq("order_id", appOrderId);

  await supabase
    .from("requirements")
    .update({ is_fixed: true })
    .eq("order_id", appOrderId);
}

function asString(value: unknown) {
  return typeof value === "string" ? value : "";
}
