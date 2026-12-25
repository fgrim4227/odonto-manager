// =============================================================================
// Supabase Edge Function: send-whatsapp-reminders
// =============================================================================
// Envía recordatorios automáticos usando la API Cloud oficial de WhatsApp Business.
// Soporta dos modos:
//   1. Puntual desde la app Flutter (autenticado con JWT de un miembro del consultorio).
//   2. Automático por cron cada 30 min (autenticado con header `x-cron-secret`).
//
// Variables secretas requeridas (configurar en Supabase > Edge Functions > Secrets):
//   - SUPABASE_URL
//   - SUPABASE_SERVICE_ROLE_KEY
//   - WHATSAPP_ACCESS_TOKEN
//   - WHATSAPP_PHONE_NUMBER_ID
//   - CRON_SECRET

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type, x-cron-secret",
};

function normalizePhone(rawPhone: string, countryCode = "58"): string {
  const trimmed = rawPhone.trim();
  const hasPlus = trimmed.startsWith("+");
  let digits = trimmed.replace(/[^0-9]/g, "");
  const country = countryCode.replace(/[^0-9]/g, "");

  if (!digits) return "";
  if (hasPlus) return digits;
  if (digits.startsWith("0")) {
    digits = digits.slice(1);
    return `${country}${digits}`;
  }
  if (digits.length === 10 && country) {
    return `${country}${digits}`;
  }
  return digits;
}

function formatDateEs(isoDate: string): string {
  return new Intl.DateTimeFormat("es-VE", {
    weekday: "long",
    day: "numeric",
    month: "long",
    timeZone: "America/Caracas",
  }).format(new Date(isoDate));
}

function formatTimeEs(isoDate: string): string {
  return new Intl.DateTimeFormat("es-VE", {
    hour: "numeric",
    minute: "2-digit",
    hour12: true,
    timeZone: "America/Caracas",
  }).format(new Date(isoDate));
}

async function sendMetaTemplate(params: {
  phone: string;
  templateName: string;
  patientName: string;
  clinicName: string;
  treatment: string;
  dateText: string;
  timeText: string;
}) {
  const token = Deno.env.get("WHATSAPP_ACCESS_TOKEN")?.trim();
  const phoneNumberId = Deno.env.get("WHATSAPP_PHONE_NUMBER_ID")?.trim();
  if (!token || !phoneNumberId) {
    throw new Error(
      "Faltan los secretos WHATSAPP_ACCESS_TOKEN o WHATSAPP_PHONE_NUMBER_ID en Supabase.",
    );
  }

  const isHelloWorld = params.templateName.trim() === "hello_world";
  const templateBody = isHelloWorld
    ? {
        name: "hello_world",
        language: { code: "en_US" },
      }
    : {
        name: params.templateName.trim(),
        language: { code: "es" },
        components: [
          {
            type: "body",
            parameters: [
              { type: "text", text: params.patientName },
              { type: "text", text: params.clinicName },
              { type: "text", text: params.treatment },
              { type: "text", text: params.dateText },
              { type: "text", text: params.timeText },
            ],
          },
        ],
      };

  const url = `https://graph.facebook.com/v21.0/${phoneNumberId}/messages`;
  const response = await fetch(url, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${token}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      messaging_product: "whatsapp",
      to: params.phone,
      type: "template",
      template: templateBody,
    }),
  });

  const payload = await response.json();
  if (!response.ok) {
    const errCode = payload?.error?.code;
    const errMessage = String(
      payload?.error?.message ?? `Meta Graph API error (${response.status})`,
    );
    if (errCode === 190 || errMessage.toLowerCase().includes("authentication")) {
      throw new Error(
        `Token de WhatsApp vencido o inválido (Meta error ${errCode ?? response.status}). ` +
          `Genera un token nuevo en Meta Developers y actualízalo en Supabase Secrets -> WHATSAPP_ACCESS_TOKEN.`,
      );
    }
    throw new Error(
      errCode ? `Meta error ${errCode}: ${errMessage}` : errMessage,
    );
  }
  const messageId = payload?.messages?.[0]?.id as string | undefined;
  return { messageId, payload };
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const cronSecret = Deno.env.get("CRON_SECRET");
    const admin = createClient(supabaseUrl, serviceRoleKey);

    const reqCronSecret = req.headers.get("x-cron-secret");
    const isCron = Boolean(cronSecret && reqCronSecret === cronSecret);

    const body = req.method === "POST" ? await req.json().catch(() => ({})) : {};
    const appointmentId = body?.appointment_id as string | undefined;
    const clinicId = body?.clinic_id as string | undefined;

    // Si NO es cron, validamos el JWT del usuario.
    let callerUserId: string | null = null;
    if (!isCron) {
      const authHeader = req.headers.get("authorization") ?? "";
      const jwt = authHeader.replace(/^Bearer\s+/i, "");
      if (!jwt) {
        return new Response(
          JSON.stringify({ success: false, message: "No autorizado." }),
          { status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" } },
        );
      }
      const { data: userData, error: userErr } = await admin.auth.getUser(jwt);
      if (userErr || !userData?.user) {
        return new Response(
          JSON.stringify({ success: false, message: "Sesión inválida." }),
          { status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" } },
        );
      }
      callerUserId = userData.user.id;
    }

    // MODO 1: Envío puntual para una cita desde el botón "Enviar API".
    if (appointmentId) {
      const { data: appt, error } = await admin
        .from("appointments")
        .select(
          "id, clinic_id, patient_name, patient_phone, start_time, treatment, status, clinics(name, default_country_code, whatsapp_template_name)",
        )
        .eq("id", appointmentId)
        .single();

      if (error || !appt) {
        return new Response(
          JSON.stringify({ success: false, message: "Cita no encontrada." }),
          { status: 404, headers: { ...corsHeaders, "Content-Type": "application/json" } },
        );
      }

      if (!isCron) {
        const { data: member } = await admin
          .from("clinic_members")
          .select("id")
          .eq("clinic_id", appt.clinic_id)
          .eq("user_id", callerUserId!)
          .eq("is_active", true)
          .maybeSingle();
        if (!member || (clinicId && clinicId !== appt.clinic_id)) {
          return new Response(
            JSON.stringify({
              success: false,
              message: "No perteneces al consultorio de esta cita.",
            }),
            { status: 403, headers: { ...corsHeaders, "Content-Type": "application/json" } },
          );
        }
      }

      const clinic = (appt as Record<string, unknown>).clinics as Record<string, string>;
      const toPhone = normalizePhone(
        appt.patient_phone,
        clinic?.default_country_code ?? "58",
      );
      if (!toPhone) {
        return new Response(
          JSON.stringify({
            success: false,
            message: "El paciente no tiene un número telefónico válido.",
          }),
          { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } },
        );
      }

      try {
        const { messageId, payload } = await sendMetaTemplate({
          phone: toPhone,
          templateName: clinic?.whatsapp_template_name ?? "cita_recordatorio",
          patientName: appt.patient_name.split(" ")[0] || appt.patient_name,
          clinicName: clinic?.name ?? "Consultorio Odontológico",
          treatment: appt.treatment,
          dateText: formatDateEs(appt.start_time),
          timeText: formatTimeEs(appt.start_time),
        });

        await admin
          .from("appointments")
          .update({
            status: appt.status === "pending" ? "reminderSent" : appt.status,
            reminder_sent_at: new Date().toISOString(),
            whatsapp_message_id: messageId ?? null,
          })
          .eq("id", appt.id);

        await admin.from("whatsapp_logs").insert({
          clinic_id: appt.clinic_id,
          appointment_id: appt.id,
          direction: "outbound",
          phone: toPhone,
          message_id: messageId ?? null,
          status: "sent",
          payload,
        });

        return new Response(
          JSON.stringify({
            success: true,
            message: `Recordatorio enviado por WhatsApp API a ${appt.patient_name}.`,
            message_id: messageId ?? null,
          }),
          { headers: { ...corsHeaders, "Content-Type": "application/json" } },
        );
      } catch (err) {
        const msg = err instanceof Error ? err.message : String(err);
        await admin.from("whatsapp_logs").insert({
          clinic_id: appt.clinic_id,
          appointment_id: appt.id,
          direction: "outbound",
          phone: toPhone,
          status: "error",
          payload: { error: msg },
        });
        return new Response(
          JSON.stringify({ success: false, message: msg }),
          { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } },
        );
      }
    }

    // MODO 2: Envío masivo automático invocado por pg_cron.
    const { data: clinics } = await admin
      .from("clinics")
      .select("id, name, default_country_code, whatsapp_hours_before, whatsapp_template_name")
      .eq("whatsapp_automation_enabled", true);

    let sentCount = 0;
    let failedCount = 0;

    for (const clinic of clinics ?? []) {
      const now = Date.now();
      const windowEnd = now + (clinic.whatsapp_hours_before ?? 24) * 60 * 60 * 1000;

      const { data: due } = await admin
        .from("appointments")
        .select("id, patient_name, patient_phone, start_time, treatment")
        .eq("clinic_id", clinic.id)
        .eq("status", "pending")
        .gte("start_time", new Date(now).toISOString())
        .lte("start_time", new Date(windowEnd).toISOString());

      for (const appt of due ?? []) {
        const toPhone = normalizePhone(
          appt.patient_phone,
          clinic.default_country_code ?? "58",
        );
        if (!toPhone) continue;

        try {
          const { messageId, payload } = await sendMetaTemplate({
            phone: toPhone,
            templateName: clinic.whatsapp_template_name ?? "cita_recordatorio",
            patientName: appt.patient_name.split(" ")[0] || appt.patient_name,
            clinicName: clinic.name,
            treatment: appt.treatment,
            dateText: formatDateEs(appt.start_time),
            timeText: formatTimeEs(appt.start_time),
          });

          await admin
            .from("appointments")
            .update({
              status: "reminderSent",
              reminder_sent_at: new Date().toISOString(),
              whatsapp_message_id: messageId ?? null,
            })
            .eq("id", appt.id);

          await admin.from("whatsapp_logs").insert({
            clinic_id: clinic.id,
            appointment_id: appt.id,
            direction: "outbound",
            phone: toPhone,
            message_id: messageId ?? null,
            status: "sent",
            payload,
          });
          sentCount += 1;
        } catch (err) {
          failedCount += 1;
          await admin.from("whatsapp_logs").insert({
            clinic_id: clinic.id,
            appointment_id: appt.id,
            direction: "outbound",
            phone: toPhone,
            status: "error",
            payload: { error: String(err) },
          });
        }
      }
    }

    return new Response(
      JSON.stringify({
        success: true,
        sent: sentCount,
        failed: failedCount,
        message: `Proceso automático completado: ${sentCount} enviados, ${failedCount} errores.`,
      }),
      { headers: { ...corsHeaders, "Content-Type": "application/json" } },
    );
  } catch (err) {
    return new Response(
      JSON.stringify({ success: false, message: String(err) }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } },
    );
  }
});
