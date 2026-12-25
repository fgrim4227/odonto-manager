-- =============================================================================
-- Agenda Odontológica Inteligente - Esquema Multi-Odontólogo en Supabase
-- =============================================================================
-- Incluye:
--   1. Tablas: clinics, clinic_members, patients, appointments, payments, whatsapp_logs
--   2. Seguridad RLS estricta (solo rol `authenticated` + pertenencia al consultorio)
--   3. Funciones RPC seguras (EXECUTE revocado a PUBLIC/anon)
--   4. Bucket privado de Storage `payment-receipts` para capturas de pago
--   5. Publicación Realtime para sincronización instantánea entre dispositivos
--   6. Índices sobre claves foráneas para buen rendimiento

create extension if not exists pgcrypto;

-- -----------------------------------------------------------------------------
-- 1. FUNCIÓN DE AUDITORÍA updated_at (con search_path fijo)
-- -----------------------------------------------------------------------------
create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- -----------------------------------------------------------------------------
-- 2. TABLAS PRINCIPALES
-- -----------------------------------------------------------------------------
create table if not exists public.clinics (
  id uuid primary key default gen_random_uuid(),
  name text not null default 'Consultorio Odontológico',
  invite_code text unique not null,
  default_country_code text not null default '58',
  reminder_template text not null default 'Hola {paciente}, te escribimos de {consultorio} para confirmar tu cita de *{tratamiento}* el día *{fecha}* a las *{hora}*. ¿Nos confirmas tu asistencia respondiendo SÍ o NO? ¡Gracias!',
  whatsapp_automation_enabled boolean not null default false,
  whatsapp_hours_before integer not null default 24,
  whatsapp_template_name text not null default 'cita_recordatorio',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create trigger clinics_set_updated_at
before update on public.clinics
for each row execute function public.set_updated_at();

create table if not exists public.clinic_members (
  id uuid primary key default gen_random_uuid(),
  clinic_id uuid not null references public.clinics(id) on delete cascade,
  user_id uuid references auth.users(id) on delete set null,
  display_name text not null,
  role text not null default 'dentist' check (role in ('owner', 'dentist', 'assistant')),
  color_value bigint not null default 4279073915, -- 0xFF0D7C7B
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (clinic_id, user_id)
);

create index if not exists clinic_members_clinic_idx on public.clinic_members(clinic_id);
create index if not exists clinic_members_user_idx on public.clinic_members(user_id);

create trigger clinic_members_set_updated_at
before update on public.clinic_members
for each row execute function public.set_updated_at();

create table if not exists public.patients (
  id uuid primary key default gen_random_uuid(),
  clinic_id uuid not null references public.clinics(id) on delete cascade,
  full_name text not null,
  phone text not null default '',
  document_id text not null default '',
  allergies text not null default '',
  notes text not null default '',
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists patients_clinic_idx on public.patients(clinic_id);
create index if not exists patients_created_by_idx on public.patients(created_by);

create trigger patients_set_updated_at
before update on public.patients
for each row execute function public.set_updated_at();

create table if not exists public.appointments (
  id uuid primary key default gen_random_uuid(),
  clinic_id uuid not null references public.clinics(id) on delete cascade,
  patient_id uuid not null references public.patients(id) on delete cascade,
  patient_name text not null,
  patient_phone text not null default '',
  doctor_id uuid references public.clinic_members(id) on delete set null,
  doctor_name text not null default '',
  start_time timestamptz not null,
  duration_minutes integer not null default 45,
  treatment text not null default 'Consulta general',
  estimated_cost numeric(12, 2) not null default 0,
  notes text not null default '',
  status text not null default 'pending' check (
    status in ('pending', 'reminderSent', 'confirmed', 'completed', 'cancelled', 'noShow')
  ),
  reminder_sent_at timestamptz,
  whatsapp_message_id text,
  confirmed_via_whatsapp_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists appointments_clinic_time_idx
  on public.appointments(clinic_id, start_time);
create index if not exists appointments_status_idx
  on public.appointments(status, start_time);
create index if not exists appointments_patient_idx
  on public.appointments(patient_id);
create index if not exists appointments_doctor_idx
  on public.appointments(doctor_id);

create trigger appointments_set_updated_at
before update on public.appointments
for each row execute function public.set_updated_at();

create table if not exists public.payments (
  id uuid primary key default gen_random_uuid(),
  clinic_id uuid not null references public.clinics(id) on delete cascade,
  patient_id uuid not null references public.patients(id) on delete cascade,
  patient_name text not null,
  appointment_id uuid references public.appointments(id) on delete set null,
  doctor_id uuid references public.clinic_members(id) on delete set null,
  doctor_name text not null default '',
  amount_usd numeric(12, 2) not null default 0,
  method text not null default 'pagoMovil' check (
    method in ('pagoMovil', 'cashUsd', 'zelle', 'transfer', 'pos', 'cashBs')
  ),
  reference text not null default '',
  paid_at timestamptz not null default now(),
  notes text not null default '',
  receipt_storage_path text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists payments_clinic_paid_idx
  on public.payments(clinic_id, paid_at desc);
create index if not exists payments_patient_idx
  on public.payments(patient_id);
create index if not exists payments_appointment_idx
  on public.payments(appointment_id);
create index if not exists payments_doctor_idx
  on public.payments(doctor_id);

create trigger payments_set_updated_at
before update on public.payments
for each row execute function public.set_updated_at();

create table if not exists public.whatsapp_logs (
  id uuid primary key default gen_random_uuid(),
  clinic_id uuid references public.clinics(id) on delete cascade,
  appointment_id uuid references public.appointments(id) on delete set null,
  direction text not null check (direction in ('outbound', 'inbound')),
  phone text not null,
  message_id text,
  status text not null default 'ok',
  payload jsonb,
  created_at timestamptz not null default now()
);

create index if not exists whatsapp_logs_clinic_idx
  on public.whatsapp_logs(clinic_id, created_at desc);
create index if not exists whatsapp_logs_appointment_idx
  on public.whatsapp_logs(appointment_id);

-- -----------------------------------------------------------------------------
-- 3. HELPER Y POLÍTICAS RLS (SOLO `authenticated` + MEMBRESÍA AL CONSULTORIO)
-- -----------------------------------------------------------------------------
create or replace function public.get_my_clinic_ids()
returns setof uuid
language sql
stable
security definer
set search_path = public
as $$
  select clinic_id
  from public.clinic_members
  where user_id = (select auth.uid())
    and is_active = true;
$$;

revoke execute on function public.get_my_clinic_ids() from public, anon;
grant execute on function public.get_my_clinic_ids() to authenticated;

alter table public.clinics enable row level security;
alter table public.clinic_members enable row level security;
alter table public.patients enable row level security;
alter table public.appointments enable row level security;
alter table public.payments enable row level security;
alter table public.whatsapp_logs enable row level security;

-- clinics
create policy "Members read own clinics"
  on public.clinics for select
  to authenticated
  using (id in (select public.get_my_clinic_ids()));

create policy "Members update own clinics"
  on public.clinics for update
  to authenticated
  using (id in (select public.get_my_clinic_ids()))
  with check (id in (select public.get_my_clinic_ids()));

-- clinic_members
create policy "Members read teammates"
  on public.clinic_members for select
  to authenticated
  using (clinic_id in (select public.get_my_clinic_ids()));

create policy "Members insert teammates"
  on public.clinic_members for insert
  to authenticated
  with check (clinic_id in (select public.get_my_clinic_ids()));

create policy "Members update teammates"
  on public.clinic_members for update
  to authenticated
  using (clinic_id in (select public.get_my_clinic_ids()))
  with check (clinic_id in (select public.get_my_clinic_ids()));

create policy "Members delete teammates"
  on public.clinic_members for delete
  to authenticated
  using (clinic_id in (select public.get_my_clinic_ids()));

-- patients
create policy "Clinic members full access to patients"
  on public.patients for all
  to authenticated
  using (clinic_id in (select public.get_my_clinic_ids()))
  with check (clinic_id in (select public.get_my_clinic_ids()));

-- appointments
create policy "Clinic members full access to appointments"
  on public.appointments for all
  to authenticated
  using (clinic_id in (select public.get_my_clinic_ids()))
  with check (clinic_id in (select public.get_my_clinic_ids()));

-- payments
create policy "Clinic members full access to payments"
  on public.payments for all
  to authenticated
  using (clinic_id in (select public.get_my_clinic_ids()))
  with check (clinic_id in (select public.get_my_clinic_ids()));

-- whatsapp_logs (solo lectura para miembros; las Edge Functions escriben con service_role)
create policy "Clinic members read whatsapp logs"
  on public.whatsapp_logs for select
  to authenticated
  using (clinic_id in (select public.get_my_clinic_ids()));

-- -----------------------------------------------------------------------------
-- 4. FUNCIONES RPC PARA CREAR Y UNIRSE A UN CONSULTORIO COMPARTIDO
-- -----------------------------------------------------------------------------
create or replace function public.create_clinic_with_owner(
  p_clinic_name text,
  p_doctor_name text
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user_id uuid := (select auth.uid());
  v_clinic_id uuid;
  v_member_id uuid;
  v_invite_code text;
begin
  if v_user_id is null then
    raise exception 'Debes iniciar sesión para crear un consultorio.';
  end if;

  loop
    v_invite_code := 'DENT-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 4));
    exit when not exists (select 1 from public.clinics where invite_code = v_invite_code);
  end loop;

  insert into public.clinics (name, invite_code)
  values (coalesce(nullif(trim(p_clinic_name), ''), 'Consultorio Odontológico'), v_invite_code)
  returning id into v_clinic_id;

  insert into public.clinic_members (clinic_id, user_id, display_name, role, color_value)
  values (
    v_clinic_id,
    v_user_id,
    coalesce(nullif(trim(p_doctor_name), ''), 'Dra. Titular'),
    'owner',
    4279073915 -- 0xFF0D7C7B
  )
  returning id into v_member_id;

  return jsonb_build_object(
    'clinic_id', v_clinic_id,
    'clinic_name', coalesce(nullif(trim(p_clinic_name), ''), 'Consultorio Odontológico'),
    'invite_code', v_invite_code,
    'member_id', v_member_id
  );
end;
$$;

revoke execute on function public.create_clinic_with_owner(text, text) from public, anon;
grant execute on function public.create_clinic_with_owner(text, text) to authenticated;

create or replace function public.join_clinic_by_invite_code(
  p_invite_code text,
  p_doctor_name text
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user_id uuid := (select auth.uid());
  v_clinic record;
  v_member_id uuid;
begin
  if v_user_id is null then
    raise exception 'Debes iniciar sesión para unirte a un consultorio.';
  end if;

  select id, name, invite_code into v_clinic
  from public.clinics
  where upper(invite_code) = upper(trim(p_invite_code))
  limit 1;

  if v_clinic.id is null then
    raise exception 'No existe ningún consultorio con ese código de invitación.';
  end if;

  select id into v_member_id
  from public.clinic_members
  where clinic_id = v_clinic.id and user_id = v_user_id
  limit 1;

  if v_member_id is null then
    insert into public.clinic_members (clinic_id, user_id, display_name, role, color_value)
    values (
      v_clinic.id,
      v_user_id,
      coalesce(nullif(trim(p_doctor_name), ''), 'Odontólogo/a Asociado'),
      'dentist',
      4283385573 -- 0xFF4F46E5 (índigo)
    )
    returning id into v_member_id;
  end if;

  return jsonb_build_object(
    'clinic_id', v_clinic.id,
    'clinic_name', v_clinic.name,
    'invite_code', v_clinic.invite_code,
    'member_id', v_member_id
  );
end;
$$;

revoke execute on function public.join_clinic_by_invite_code(text, text) from public, anon;
grant execute on function public.join_clinic_by_invite_code(text, text) to authenticated;

-- -----------------------------------------------------------------------------
-- 5. BUCKET PRIVADO PARA CAPTURAS DE PAGO (STORAGE)
-- -----------------------------------------------------------------------------
insert into storage.buckets (id, name, public)
values ('payment-receipts', 'payment-receipts', false)
on conflict (id) do nothing;

create policy "Clinic members read receipts"
  on storage.objects for select
  to authenticated
  using (
    bucket_id = 'payment-receipts'
    and (storage.foldername(name))[1]::uuid in (select public.get_my_clinic_ids())
  );

create policy "Clinic members upload receipts"
  on storage.objects for insert
  to authenticated
  with check (
    bucket_id = 'payment-receipts'
    and (storage.foldername(name))[1]::uuid in (select public.get_my_clinic_ids())
  );

create policy "Clinic members update receipts"
  on storage.objects for update
  to authenticated
  using (
    bucket_id = 'payment-receipts'
    and (storage.foldername(name))[1]::uuid in (select public.get_my_clinic_ids())
  )
  with check (
    bucket_id = 'payment-receipts'
    and (storage.foldername(name))[1]::uuid in (select public.get_my_clinic_ids())
  );

create policy "Clinic members delete receipts"
  on storage.objects for delete
  to authenticated
  using (
    bucket_id = 'payment-receipts'
    and (storage.foldername(name))[1]::uuid in (select public.get_my_clinic_ids())
  );

-- -----------------------------------------------------------------------------
-- 6. REALTIME (SINCRONIZACIÓN EN VIVO ENTRE ODONTÓLOGOS)
-- -----------------------------------------------------------------------------
alter publication supabase_realtime add table public.clinics;
alter publication supabase_realtime add table public.clinic_members;
alter publication supabase_realtime add table public.patients;
alter publication supabase_realtime add table public.appointments;
alter publication supabase_realtime add table public.payments;

-- -----------------------------------------------------------------------------
-- 7. CRON AUTOMÁTICO PARA WHATSAPP (OPCIONAL - DESCOMENTAR TRAS DESPLEGAR)
-- -----------------------------------------------------------------------------
-- Activa las extensiones pg_cron y pg_net desde Database > Extensions en Supabase
-- y luego descomenta reemplazando TU_PROYECTO y TU_CRON_SECRET:
--
-- select cron.schedule(
--   'send-dental-whatsapp-reminders',
--   '*/30 * * * *',
--   $$
--   select net.http_post(
--     url := 'https://TU_PROYECTO.supabase.co/functions/v1/send-whatsapp-reminders',
--     headers := jsonb_build_object(
--       'Content-Type', 'application/json',
--       'x-cron-secret', 'TU_CRON_SECRET'
--     ),
--     body := '{}'::jsonb
--   );
--   $$
-- );
