# ☁️ Guía de Configuración: Supabase + Agenda Compartida + WhatsApp Business API

## ✅ Parte 1: Proyecto y Base de Datos en Supabase

Crea un proyecto gratuito en [Supabase](https://supabase.com/dashboard) y anota estos dos valores públicos:

- **Project URL:** `https://YOUR_PROJECT_ID.supabase.co`
- **Publishable / Anon Key:** `YOUR_SUPABASE_PUBLISHABLE_KEY`

Luego, en el **SQL Editor** de tu proyecto, ejecuta el esquema inicial ubicado en [`supabase/migrations/001_initial_schema.sql`](migrations/001_initial_schema.sql). Ese script crea:

- **6 tablas activas con RLS estricta (`to authenticated`):** `clinics`, `clinic_members`, `patients`, `appointments`, `payments`, `whatsapp_logs`
- **Funciones RPC seguras:** `create_clinic_with_owner` y `join_clinic_by_invite_code` (con `EXECUTE` revocado a `public` y `anon`)
- **Bucket privado de Storage:** `payment-receipts` para las capturas de pago con URLs firmadas
- **Realtime:** habilitado para sincronización instantánea entre odontólogos

> **Seguridad:** Nunca pegues la `service_role` key en la app Flutter. Solo `URL` y `Publishable Key` van en el cliente.

### Cómo conectar la app Flutter a tu proyecto Supabase

Puedes pasar las credenciales públicas al compilar/ejecutar con `--dart-define`:

```powershell
flutter run -d chrome --web-port=8080 `
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT_ID.supabase.co `
  --dart-define=SUPABASE_ANON_KEY=YOUR_SUPABASE_PUBLISHABLE_KEY
```

O compilar el APK de Android:

```powershell
flutter build apk --release `
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT_ID.supabase.co `
  --dart-define=SUPABASE_ANON_KEY=YOUR_SUPABASE_PUBLISHABLE_KEY
```

También puedes ingresarlas directamente desde la interfaz de la app en **Ajustes → Sincronización en la nube** (quedan guardadas localmente en `SharedPreferences`).

---

## 🚀 Parte 2: Crear tu cuenta y compartir con otro odontólogo (2 minutos)

1. Abre la app Flutter (en Chrome o Android) y toca el ícono de **nube** arriba a la derecha (o entra en **Ajustes → Sincronización en la nube**).
2. En **Paso 1**, ingresa tu `Project URL` (`https://YOUR_PROJECT_ID.supabase.co`) y tu `Publishable Key` (`YOUR_SUPABASE_PUBLISHABLE_KEY`), y pulsa **Conectar proyecto** (si ya los pasaste por `--dart-define`, aparecerán precargados).
3. En **Paso 2**, crea una cuenta con tu correo electrónico.
4. En **Paso 3**, elige **Crear consultorio compartido**.
   - La app generará un **código de invitación** (ej. `DENT-4K9M`).
5. Pulsa **Subir mis datos locales a la nube** si ya habías cargado pacientes o capturas en modo local.
6. **Para otro odontólogo del consultorio:**
   - En su teléfono o navegador, abre la app, toca el ícono de **nube**, crea su cuenta con *su* correo electrónico y en el Paso 3 elige **Unirme con código** e introduce `DENT-4K9M`.
   - ¡Listo! Ambos compartirán pacientes, agenda sincronizada en tiempo real y comprobantes de pago, cada uno identificado con su propio color y sin choques de horario entre sillones distintos.

---

## 🟢 Parte 3: Activar WhatsApp Business Cloud API (Envíos Automáticos)

1. Crea una app en [https://developers.facebook.com](https://developers.facebook.com) de tipo **Business** y añade el producto **WhatsApp**.
2. En **WhatsApp → API Setup**, copia:
   - **Phone Number ID** (`WHATSAPP_PHONE_NUMBER_ID`)
   - **Permanent Access Token** (`WHATSAPP_ACCESS_TOKEN`) — genera uno permanente desde System Users en Business Manager.
3. En **WhatsApp Manager → Message Templates**, crea una plantilla en español llamada `cita_recordatorio` (categoría *Utility*) con 5 variables:
   ```text
   Hola {{1}}, te escribimos de {{2}} para confirmar tu cita de {{3}} el día {{4}} a las {{5}}. ¿Confirmas tu asistencia respondiendo SÍ o NO?
   ```
4. **Desplegar las 2 Edge Functions (vía Editor web de Supabase o CLI):**
   - Entra a tu proyecto en `https://supabase.com/dashboard/project/YOUR_PROJECT_ID/functions`.
   - Pulsa **Deploy a new function → Via Editor**:
     1. Nombre: **`send-whatsapp-reminders`** → pega todo el contenido de [`supabase/functions/send-whatsapp-reminders/index.ts`](functions/send-whatsapp-reminders/index.ts) y desactiva *Verify JWT* (la función valida internamente `x-cron-secret` o el JWT + membresía al consultorio).
     2. Nombre: **`whatsapp-webhook`** → pega todo el contenido de [`supabase/functions/whatsapp-webhook/index.ts`](functions/whatsapp-webhook/index.ts) y desactiva *Verify JWT* (Meta usa token de verificación y firma HMAC-SHA256).
   - En **Edge Functions → Secrets**, agrega:
     - `WHATSAPP_ACCESS_TOKEN`
     - `WHATSAPP_PHONE_NUMBER_ID`
     - `WHATSAPP_VERIFY_TOKEN` (cualquier clave secreta que también pondrás en Meta)
     - `CRON_SECRET` (otra clave secreta para `pg_cron`)
     - `WHATSAPP_APP_SECRET` (opcional, recomendado para validar firmas de Meta)
5. En **Meta Developers → WhatsApp → Configuration → Webhook**:
   - Callback URL: `https://YOUR_PROJECT_ID.supabase.co/functions/v1/whatsapp-webhook`
   - Verify token: el mismo `WHATSAPP_VERIFY_TOKEN` que configuraste arriba.
   - Suscríbete al campo `messages`.
6. Para que los recordatorios se envíen **solos cada 30 minutos**:
   - En Supabase ve a **Database → Extensions** y activa `pg_cron` y `pg_net`.
   - En **SQL Editor**, ejecuta el bloque comentado al final de [`supabase/migrations/001_initial_schema.sql`](migrations/001_initial_schema.sql) reemplazando `TU_PROYECTO` por `YOUR_PROJECT_ID` y `TU_CRON_SECRET` por tu `CRON_SECRET`.
7. Finalmente, en la app Flutter ve a **Ajustes → WhatsApp Business Cloud API**, activa el interruptor **Enviar recordatorios automáticos**, elige cuántas horas antes (12 h, 24 h o 48 h) y pulsa **Guardar ajustes**.
