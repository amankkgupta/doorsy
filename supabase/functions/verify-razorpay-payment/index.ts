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
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const { order_id, payment_id, signature, app_order_id } =
      (await req.json()) as VerifyPayload;

    if (!order_id || !payment_id || !signature) {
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

    const expectedSignature = await hmacSha256(
      `${order_id}|${payment_id}`,
      keySecret,
    );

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

    return new Response(
      JSON.stringify({
        order_status: paid ? "paid" : paymentData.status ?? "failed",
        payment_id,
        razorpay_order_id: order_id,
        app_order_id,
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

