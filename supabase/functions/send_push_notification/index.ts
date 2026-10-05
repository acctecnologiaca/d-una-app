import { createClient } from "https://esm.sh/@supabase/supabase-js@2.38.4";

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
};

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const supabaseServiceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const fcmServerKey = Deno.env.get("FCM_SERVER_KEY");

    const body = await req.json();
    
    // Soportar tanto llamada directa como Webhook de Supabase (record)
    const record = body.record || body;
    const userId = record.user_id;
    const title = record.title || "Nueva Notificación";
    const message = record.message || "";
    const notificationId = record.id;
    const type = record.type || "other";
    const data = record.data || {};

    if (!userId) {
      return new Response(
        JSON.stringify({ error: "Missing user_id parameter" }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const supabase = createClient(supabaseUrl, supabaseServiceKey);

    // 1. Obtener tokens FCM asociados al usuario
    const { data: tokens, error: tokensError } = await supabase
      .from("user_fcm_tokens")
      .select("id, token, platform")
      .eq("user_id", userId);

    if (tokensError) {
      throw new Error(`Database error fetching tokens: ${tokensError.message}`);
    }

    if (!tokens || tokens.length === 0) {
      return new Response(
        JSON.stringify({ message: "No active FCM tokens found for user", sentCount: 0 }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // 2. Si no hay clave de servidor configurada aún, retornar informativo
    if (!fcmServerKey) {
      console.warn("[send_push_notification] FCM_SERVER_KEY not set in Supabase Secrets.");
      return new Response(
        JSON.stringify({
          warning: "FCM_SERVER_KEY not configured in secrets",
          tokensCount: tokens.length,
          sentCount: 0,
        }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    let successCount = 0;
    const staleTokenIds: string[] = [];

    // 3. Despachar mensaje a cada dispositivo
    for (const t of tokens) {
      try {
        const fcmPayload = {
          to: t.token,
          notification: {
            title: title,
            body: message,
            sound: "default",
            android_channel_id: "high_importance_channel",
          },
          data: {
            notification_id: notificationId || "",
            type: type,
            route: data.route || "/notifications",
            ...data,
          },
          priority: "high",
        };

        const res = await fetch("https://fcm.googleapis.com/fcm/send", {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            Authorization: `key=${fcmServerKey}`,
          },
          body: JSON.stringify(fcmPayload),
        });

        const resJson = await res.json();

        if (resJson.success === 1) {
          successCount++;
        } else if (
          resJson.results?.[0]?.error === "NotRegistered" ||
          resJson.results?.[0]?.error === "InvalidRegistration"
        ) {
          // Marcar token obsoleto para depuración
          staleTokenIds.push(t.id);
        }
      } catch (e) {
        console.error(`Error sending push to token ${t.id}:`, e);
      }
    }

    // 4. Limpieza automática de tokens obsoletos
    if (staleTokenIds.length > 0) {
      await supabase.from("user_fcm_tokens").delete().in("id", staleTokenIds);
      console.log(`Cleaned up ${staleTokenIds.length} stale FCM tokens.`);
    }

    return new Response(
      JSON.stringify({
        success: true,
        sentCount: successCount,
        totalTokens: tokens.length,
        cleanedTokens: staleTokenIds.length,
      }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (err: any) {
    console.error("[send_push_notification] Error:", err);
    return new Response(
      JSON.stringify({ error: err.message }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }
});
