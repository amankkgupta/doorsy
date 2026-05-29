const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

type CreateOrderPayload = {
  customer_id?: string;
  customer_name?: string;
  customer_phone?: string;
  amount?: number;
  return_url?: string;
  app_order_id?: string;
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const body = (await req.json()) as CreateOrderPayload;
    const {
      customer_id,
      customer_name,
      customer_phone,
      amount,
      return_url,
      app_order_id,
    } = body;
    const orderId = `${crypto.randomUUID()}`;

    if (![customer_id, customer_name, customer_phone, amount].every(Boolean)) {
      return jsonResponse({ error: "Missing required fields" }, 400);
    }

    const keyId = Deno.env.get("RAZORPAY_KEY_ID");
    const keySecret = Deno.env.get("RAZORPAY_KEY_SECRET");

    if (!keyId || !keySecret) {
      return jsonResponse({ error: "Razorpay keys not configured" }, 500);
    }

    const authHeader = `Basic ${btoa(`${keyId}:${keySecret}`)}`;
    const amountPaise = Math.round(Number(amount) * 100);

    const orderResponse = await fetch("https://api.razorpay.com/v1/orders", {
      method: "POST",
      headers: {
        Authorization: authHeader,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        amount: amountPaise,
        currency: "INR",
        receipt: `${orderId}`,
        notes: {
          customer_id,
          customer_name,
          customer_phone,
          if (app_order_id) app_order_id,
        },
      }),
    });

    const orderData = await orderResponse.json();

    if (!orderResponse.ok) {
      return jsonResponse(orderData, orderResponse.status);
    }

    let paymentLinkUrl: string | undefined;
    if (return_url && return_url.trim().length > 0) {
      const paymentLinkResponse = await fetch(
        "https://api.razorpay.com/v1/payment_links",
        {
          method: "POST",
          headers: {
            Authorization: authHeader,
            "Content-Type": "application/json",
          },
          body: JSON.stringify({
            amount: amountPaise,
            currency: "INR",
            description: "Service payment",
            customer: {
              name: customer_name,
              contact: customer_phone,
            },
            notify: { sms: true, email: false },
            reference_id: app_order_id?.trim().isNotEmpty == true
              ? app_order_id
              : orderData.id,
            notes: {
              customer_id,
              customer_name,
              customer_phone,
              if (app_order_id) app_order_id,
            },
            callback_url: return_url,
            callback_method: "get",
          }),
        },
      );

      const paymentLinkData = await paymentLinkResponse.json();
      if (!paymentLinkResponse.ok) {
        return jsonResponse(paymentLinkData, paymentLinkResponse.status);
      }

      paymentLinkUrl = (paymentLinkData.short_url ?? "").toString();
    }

    return jsonResponse({
      order_id: orderData.id,
      key: keyId,
      amount: orderData.amount,
      currency: orderData.currency,
      name: "Doorsy",
      description: "Service payment",
      payment_link: paymentLinkUrl,
      checkout_url: paymentLinkUrl,
      app_order_id,
    });
  } catch (error) {
    console.log(error);
    return jsonResponse(
      { error: error instanceof Error ? error.message : "Unexpected error" },
      500,
    );
  }
});

function jsonResponse(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      ...corsHeaders,
      "Content-Type": "application/json",
    },
  });
}
