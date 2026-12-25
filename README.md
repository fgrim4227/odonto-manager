# 🦷 OdontoManager — Smart Dental Clinic Agenda

<div align="center">

Cross-platform (**Android & Web**) dental clinic management app built with **Flutter**, **Supabase Realtime**, and **WhatsApp Business Cloud API**.

[![Language: English](https://img.shields.io/badge/Language-English-blue.svg)](#english)
[![Idioma: Español](https://img.shields.io/badge/Idioma-Espa%C3%B1ol-red.svg)](#espanol)

[ 🇺🇸 Read in English ](#english) &nbsp;|&nbsp; [ 🇪🇸 Leer en Español ](#espanol)

</div>

---

<a id="english"></a>

## 🇺🇸 English

**OdontoManager** is a cross-platform (**Android & Web**) application built with **Flutter + Dart** designed to replace a dental clinic's paper agenda. It lets multiple dentists share patients and schedules in real time through **Supabase**, track payments with receipt photos, and send appointment reminders and confirmations via **WhatsApp Business Cloud API**.

### ✨ Features

- **Multi-doctor schedule (in Spanish UI):** weekly, biweekly, and monthly calendar views, per-doctor filtering, color coding per dentist, and **chair-aware schedule conflict detection** (two dentists can treat patients in parallel without false conflicts).
- **Patient autocomplete:** search registered patients by name, phone number, or ID while booking an appointment; new patients are automatically added to the directory.
- **Patient records:** medical alerts/allergies, appointment history, payment history, and one-tap WhatsApp messaging.
- **Payments & receipt tracking:** metrics (**Today**, **This Month**, **Receivables**), filters by period, payment method (`Pago Móvil`, `Cash ($)`, `Zelle`, `Transfer`, `POS`, `Cash (Bs)`), and doctor, receipt image attachment, and full-screen zoom viewer.
- **Real-time cloud sync (Supabase):** shared clinics via **invite code** (e.g. `DENT-4K9M`), strict **Row Level Security (RLS)** per clinic, **Realtime** updates over WebSockets, and a **private Storage bucket** (`payment-receipts`) with signed URLs. Also supports **offline local mode**.
- **WhatsApp reminders & confirmations:**
  - *Manual (`wa.me`):* opens a WhatsApp chat pre-filled with your editable reminder template.
  - *Automated (WhatsApp Business Cloud API):* **Supabase Edge Functions** (`send-whatsapp-reminders` and `whatsapp-webhook`) send scheduled reminders and mark appointments as `Confirmed` or `Cancelled` when patients reply **SÍ / NO**.

### 🛠️ Tech Stack

| Layer | Technology |
| --- | --- |
| Mobile & Web App | Flutter + Dart (Material 3, no `dart:io` dependency) |
| Backend & Realtime | Supabase (PostgreSQL + Auth + RLS + Storage + Realtime) |
| WhatsApp Automation | Supabase Edge Functions (Deno) + `pg_cron` + `pg_net` + Meta Cloud API |

### 📂 Project Structure

```text
lib/
  config/       # Public Supabase configuration (dart-define & in-app storage)
  controllers/  # ClinicController (ChangeNotifier + Realtime sync)
  data/         # ClinicRepository (Local, Supabase, InMemory)
  models/       # Patient, Appointment, Payment, ClinicMember, ClinicSettings
  screens/      # Agenda, Patients, Detail, Finances, Settings, CloudSync
  services/     # WhatsAppService and CloudSyncService
  theme/        # Clinical Material 3 palette (light & dark modes)
  widgets/      # Forms, autocomplete, receipt viewer, 12h time picker
supabase/
  migrations/   # SQL schema with RLS, RPCs, Storage, and Realtime
  functions/    # send-whatsapp-reminders and whatsapp-webhook
  README_SETUP.md
```

### 🚀 Getting Started

```powershell
# Install dependencies
flutter pub get

# Run locally in offline mode (Google Chrome)
flutter run -d chrome --web-port=8080

# Or run connected to your Supabase project via --dart-define
flutter run -d chrome --web-port=8080 `
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT_ID.supabase.co `
  --dart-define=SUPABASE_ANON_KEY=YOUR_SUPABASE_PUBLISHABLE_KEY

# Static analysis and test suite
flutter analyze
flutter test

# Build Android release APK
flutter build apk --release `
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT_ID.supabase.co `
  --dart-define=SUPABASE_ANON_KEY=YOUR_SUPABASE_PUBLISHABLE_KEY
# Output: build/app/outputs/flutter-apk/app-release.apk
```

You can also configure your Supabase `Project URL` and `Publishable Key` directly inside the app under **Ajustes → Sincronización en la nube**. For full Supabase and Meta WhatsApp Business Cloud API setup steps, see [`supabase/README_SETUP.md`](supabase/README_SETUP.md).

> **Note:** Supabase `URL` and `Publishable Key` are public client values protected by PostgreSQL RLS. Never embed `service_role` keys or WhatsApp access tokens in the Flutter client.

---

<a id="espanol"></a>

## 🇪🇸 Español

Aplicación multiplataforma (**Android & Web**) hecha en **Flutter + Dart** para reemplazar la agenda física de un consultorio odontológico, compartir pacientes y horarios entre varios odontólogos en tiempo real mediante **Supabase**, llevar cuentas con capturas de pago y enviar recordatorios/confirmaciones automáticas por **WhatsApp Business Cloud API**.

### ✨ Funcionalidades

- **Agenda multi-odontólogo en español:** calendario semanal/quincenal/mensual, filtros por odontólogo, colores por doctor y detección de **choques de horario por sillón** (dos odontólogos pueden atender en paralelo sin conflicto).
- **Autocompletado de pacientes:** busca pacientes registrados por nombre, teléfono o cédula al agendar una cita; si el paciente es nuevo, se crea automáticamente en el directorio.
- **Expediente de pacientes:** alertas médicas/alergias, historial de citas, historial de pagos y acceso directo a WhatsApp.
- **Cuentas y pagos con comprobantes:** métricas (**Hoy**, **Este mes**, **Por cobrar**), filtros por periodo, método (`Pago Móvil`, `Efectivo ($)`, `Zelle`, `Transferencia`, `Punto de venta`, `Efectivo (Bs)`) y odontólogo, adjuntar captura/foto de comprobante y visor a pantalla completa con zoom.
- **Sincronización en tiempo real (Supabase):** consultorios compartidos con **código de invitación** (ej. `DENT-4K9M`), seguridad **RLS** por consultorio, **Realtime** vía WebSockets y **Storage privado** (`payment-receipts`) con URLs firmadas. Funciona también en **modo local** sin conexión.
- **Recordatorios y confirmaciones por WhatsApp:**
  - *Manual (`wa.me`):* abre el chat con el mensaje ya redactado usando tu plantilla editable.
  - *Automático (WhatsApp Business Cloud API):* *Edge Functions* en Supabase (`send-whatsapp-reminders` y `whatsapp-webhook`) para enviar recordatorios programados y marcar la cita como `Confirmada` o `Cancelada` cuando el paciente responde **SÍ / NO**.

### 🛠️ Stack Tecnológico

| Capa | Tecnología |
| --- | --- |
| App móvil & web | Flutter + Dart (Material 3, sin `dart:io`) |
| Backend & Realtime | Supabase (PostgreSQL + Auth + RLS + Storage + Realtime) |
| Automatización WhatsApp | Supabase Edge Functions (Deno) + `pg_cron` + `pg_net` + Meta Cloud API |

### 📂 Estructura Principal

```text
lib/
  config/       # Configuración pública de Supabase (dart-define y almacenamiento local)
  controllers/  # ClinicController (ChangeNotifier + sincronización Realtime)
  data/         # ClinicRepository (Local, Supabase, InMemory)
  models/       # Patient, Appointment, Payment, ClinicMember, ClinicSettings
  screens/      # Agenda, Pacientes, Expediente, Cuentas, Ajustes, CloudSync
  services/     # WhatsAppService y CloudSyncService
  theme/        # Paleta clínica Material 3 (modo claro y oscuro)
  widgets/      # Formularios, autocompletado, visor de capturas, selector de hora 12h
supabase/
  migrations/   # Esquema SQL con RLS, RPCs, Storage y Realtime
  functions/    # send-whatsapp-reminders y whatsapp-webhook
  README_SETUP.md
```

### 🚀 Comandos Útiles

```powershell
# Instalar dependencias
flutter pub get

# Ejecutar en Google Chrome en modo local (desarrollo rápido)
flutter run -d chrome --web-port=8080

# O conectado a tu proyecto Supabase mediante --dart-define
flutter run -d chrome --web-port=8080 `
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT_ID.supabase.co `
  --dart-define=SUPABASE_ANON_KEY=YOUR_SUPABASE_PUBLISHABLE_KEY

# Verificar código y ejecutar pruebas
flutter analyze
flutter test

# Compilar APK de Android para instalar en teléfono
flutter build apk --release `
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT_ID.supabase.co `
  --dart-define=SUPABASE_ANON_KEY=YOUR_SUPABASE_PUBLISHABLE_KEY
# Salida: build/app/outputs/flutter-apk/app-release.apk
```

También puedes ingresar `Project URL` y `Publishable Key` directamente desde la app en **Ajustes → Sincronización en la nube**. Para configurar Supabase y Meta WhatsApp Business Cloud API paso a paso, consulta [`supabase/README_SETUP.md`](supabase/README_SETUP.md).
