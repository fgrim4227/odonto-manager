# 🦷 OdontoManager — Agenda Odontológica Inteligente

Aplicación multiplataforma (**Android & Web**) hecha en **Flutter + Dart** para reemplazar la agenda física de un consultorio odontológico, compartir pacientes y horarios entre varios odontólogos en tiempo real mediante **Supabase**, llevar cuentas con capturas de pago y enviar recordatorios/confirmaciones automáticas por **WhatsApp Business Cloud API**.

## ✨ Funcionalidades

- **Agenda multi-odontólogo en español:** calendario semanal/quincenal/mensual, filtros por odontólogo, colores por doctor y detección de **choques de horario por sillón** (dos odontólogos pueden atender en paralelo sin conflicto).
- **Autocompletado de pacientes:** busca pacientes registrados por nombre, teléfono o cédula al agendar una cita; si el paciente es nuevo, se crea automáticamente en el directorio.
- **Expediente de pacientes:** alertas médicas/alergias, historial de citas, historial de pagos y acceso directo a WhatsApp.
- **Cuentas y pagos con comprobantes:** métricas (**Hoy**, **Este mes**, **Por cobrar**), filtros por periodo, método (`Pago Móvil`, `Efectivo ($)`, `Zelle`, `Transferencia`, `Punto de venta`, `Efectivo (Bs)`) y odontólogo, adjuntar captura/foto de comprobante y visor a pantalla completa con zoom.
- **Sincronización en tiempo real (Supabase):** consultorios compartidos con **código de invitación** (ej. `DENT-4K9M`), seguridad **RLS** por consultorio, **Realtime** vía WebSockets y **Storage privado** (`payment-receipts`) con URLs firmadas. Funciona también en **modo local** sin conexión.
- **Recordatorios y confirmaciones por WhatsApp:**
  - *Manual (`wa.me`):* abre el chat con el mensaje ya redactado usando tu plantilla editable.
  - *Automático (WhatsApp Business Cloud API):* *Edge Functions* en Supabase (`send-whatsapp-reminders` y `whatsapp-webhook`) para enviar recordatorios programados y marcar la cita como `Confirmada` o `Cancelada` cuando el paciente responde **SÍ / NO**.

## 🛠️ Stack Tecnológico

| Capa | Tecnología |
| --- | --- |
| App móvil & web | Flutter + Dart (Material 3, sin `dart:io`) |
| Backend & Realtime | Supabase (PostgreSQL + Auth + RLS + Storage + Realtime) |
| Automatización WhatsApp | Supabase Edge Functions (Deno) + `pg_cron` + `pg_net` + Meta Cloud API |

## 📂 Estructura Principal

```text
lib/
  config/       # Configuración pública de Supabase
  controllers/  # ClinicController (ChangeNotifier + sincronización Realtime)
  data/         # ClinicRepository (Local, Supabase, InMemory)
  models/       # Patient, Appointment, Payment, ClinicMember, ClinicSettings
  screens/      # Agenda, Pacientes, Expediente, Cuentas, Ajustes, CloudSync
  services/     # WhatsAppService y CloudSyncService
  theme/        # Paleta clínica Material 3
  widgets/      # Formularios, autocompletado, visor de capturas
supabase/
  migrations/   # Esquema SQL con RLS, RPCs, Storage y Realtime
  functions/    # send-whatsapp-reminders y whatsapp-webhook
  README_SETUP.md
```

## 🚀 Comandos Útiles

```powershell
# Instalar dependencias
flutter pub get

# Ejecutar en Google Chrome (desarrollo rápido)
flutter run -d chrome --web-port=8080

# Verificar código y ejecutar pruebas
flutter analyze
flutter test

# Compilar APK de Android para instalar en teléfono
flutter build apk --release
# Salida: build/app/outputs/flutter-apk/app-release.apk
```

Para configurar Supabase y Meta WhatsApp Business Cloud API paso a paso, consulta [`supabase/README_SETUP.md`](supabase/README_SETUP.md).
