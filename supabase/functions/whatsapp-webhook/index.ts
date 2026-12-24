// =============================================================================
// Supabase Edge Function: whatsapp-webhook
// =============================================================================
// Recibe las respuestas de los pacientes desde Meta WhatsApp Business Cloud API.
// - Si el paciente responde "SÍ", "SI", "CONFIRMO", etc. -> marca la cita como `confirmed`
//   y guarda `confirmed_via_whatsapp_at`.
// - Si responde "NO", "CANCELAR", "CANCELO" -> marca la cita como `cancelled`.
// - Responde cordialmente confirmando que su respuesta fue registrada.
//
// Secretos requeridos:
//   - SUPABASE_URL
//   - SUPABASE_SERVICE_ROLE_KEY
//   - WHATSAPP_VERIFY_TOKEN (cualquier clave secreta que también pongas en Meta)
//   - WHATSAPP_ACCESS_TOKEN
//   - WHATSAPP_PHONE_NUMBER_ID
//   - WHATSAPP_APP_SECRET (opcional, recomendado para verificar firma HMAC-SHA256)

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

function normalizeForMatch(text: string): string {
  return text
    .trim()
    .toLowerCase()
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "");
}

function classifyReply(text: string): "confirm" | "cancel" | null {
  const clean = normalizeForMatch(text);
  const confirmWords = ["si", "confirmo", "confirmado", "confirmada", "ok", "voy", "asistire", "claro", "1"];
  const cancelWords = ["no", "cancelo", "cancelar", "cancelada", "no puedo", "reprogramar", "2"];

  if (confirmWords.some((w) => clean === w || clean.startsWith(`${w} `))) {
    return "confirm";
  }
  if (cancelWords.some((w) => clean === w || clean.startsWith(`${w} `))) {
    return "cancel";
  }
  return null;
}

async function verifySignature(
  rawBody: string,
  signatureHeader: string | null,
  appSecret: string | undefined,
): Promise<boolean> {
  if (!appSecret) return true;
  if (!signatureHeader || !signatureHeader.startsWith("sha256=")) return false;

  const expectedHex = signatureHeader.slice("sha256=".length);
  const encoder = new TextEncoder();
  const key = await crypto.subtle.importKey(
    "raw",
    encoder.encode(appSecret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const sigBuffer = await crypto.subtle.sign("HMAC", key, encoder.encode(rawBody));
  const actualHex = Array.from(new Uint8Array(sigBuffer))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");

  return actualHex === expectedHex;
}

async function sendTextReply(toPhone: string, text: string) {
  const token = Deno.env.get("WHATSAPP_ACCESS_TOKEN");
  const phoneNumberId = Deno.env.get("WHATSAPP_PHONE_NUMBER_ID");
  if (!token || !phoneNumberId) return;

  await fetch(`https://graph.facebook.com/v21.0/${phoneNumberId}/messages`, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${token}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      messaging_product: "whatsapp",
      to: toPhone,
      type: "text",
      text: { body: text },
    }),
  });
}

Deno.serve(async (req) => {
  // Verificación inicial requerida por Meta al registrar el Webhook (GET).
  if (req.method === "GET") {
    const url = new URL(req.url);
    const mode = url.searchParams.get("hub.mode");
    const token = url.searchParams.get("hub.verify_token");
    const challenge = url.searchParams.get("hub.challenge");
    const expectedToken = Deno.env.get("WHATSAPP_VERIFY_TOKEN");

    if (mode === "subscribe" && token && token === expectedToken) {
      return new Response(challenge ?? "", { status: 200 });
    }
    return new Response("Forbidden", { status: 403 });
  }

  if (req.method !== "POST") {
    return new Response("Method Not Allowed", { status: 405 });
  }

  try {
    const rawBody = await req.text();
    const signature = req.headers.get("x-hub-signature-256");
    const valid = await verifySignature(
      rawBody,
      signature,
      Deno.env.get("WHATSAPP_APP_SECRET"),
    );
    if (!valid) {
      return new Response("Invalid signature", { status: 401 });
    }

    const payload = JSON.parse(rawBody);
    const admin = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    );

    const entries = payload?.entry ?? [];
    for (const entry of entries) {
      for (const change of entry?.changes ?? []) {
        const messages = change?.value?.messages ?? [];
        for (const msg of messages) {
          const fromPhone = String(msg?.from ?? "");
          const textBody = String(
            msg?.text?.body ?? msg?.button?.text ?? "",
          );
          const intent = classifyReply(textBody);
          const tail = fromPhone.slice(-10);

          if (!tail) continue;

          // Buscamos la próxima cita activa del paciente cuyo teléfono termine igual.
          const { data: candidates } = await admin
            .from("appointments")
            .select("id, clinic_id, patient_name, patient_phone, start_time, status")
            .in("status", ["pending", "reminderSent"])
            .gte("start_time", new Date(Date.now() - 2 * 60 * 60 * 1000).toISOString())
            .order("start_time", { ascending: true })
            .limit(25);

          const matched = (candidates ?? []).find((a) =>
            String(a.patient_phone ?? "").replace(/[^0-9]/g, "").endsWith(tail),
          );

          await admin.from("whatsapp_logs").insert({
            clinic_id: matched?.clinic_id ?? null,
            appointment_id: matched?.id ?? null,
            direction: "inbound",
            phone: fromPhone,
            message_id: msg?.id ?? null,
            status: intent ?? "unmatched",
            payload: msg,
          });

          if (!matched || !intent) continue;

          if (intent === "confirm") {
            await admin
              .from("appointments")
              .update({
                status: "confirmed",
                confirmed_via_whatsapp_at: new Date().toISOString(),
              })
              .eq("id", matched.id);
            await sendTextReply(
              fromPhone,
              `¡Gracias ${matched.patient_name.split(" ")[0]}! Tu cita ha quedado *confirmada*. ¡Te esperamos!`,
            );
          } else {
            await admin
              .from("appointments")
              .update({ status: "cancelled" })
              .eq("id", matched.id);
            await sendTextReply(
              fromPhone,
              `Entendido ${matched.patient_name.split(" ")[0]}, marcamos tu cita como *cancelada*. Escríbenos cuando desees reagendar.`,
            );
          }
        }
      }
    }

    return new Response("EVENT_RECEIVED", { status: 200 });
  } catch (err) {
    return new Response(`Error: ${String(err)}`, { status: 500 });
  }
});
