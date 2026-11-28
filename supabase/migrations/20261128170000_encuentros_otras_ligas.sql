-- Partidos, parte 4: otras ligas (Victor, 2026-11-28). Un encuentro invita a
-- ligas que usan Pivot (aceptan o rechazan desde su app) y las que no usan
-- Pivot se inscriben con un enlace público.
alter table public.encuentros add column if not exists codigo_inscripcion text unique;
alter table public.encuentros add column if not exists inscripcion_abierta boolean not null default false;
alter table public.encuentros add column if not exists cuota_inscripcion numeric(12, 2);
alter table public.encuentros add column if not exists inscripcion_hasta timestamptz;

alter table public.encuentro_equipos add column if not exists liga_pivot uuid;      -- otra liga de Pivot
alter table public.encuentro_equipos add column if not exists por_enlace boolean not null default false;
alter table public.encuentro_equipos add column if not exists personas int;
alter table public.encuentro_equipos add column if not exists nota text;

create table if not exists public.encuentro_invitaciones (
  id uuid primary key default gen_random_uuid(),
  liga_id uuid not null default coalesce(liga_actual(), '00000000-0000-4000-8000-00000000c0de'::uuid),  -- liga que organiza
  encuentro_id uuid not null references public.encuentros (id) on delete cascade,
  liga_invitada uuid not null,
  equipo_id uuid references public.encuentro_equipos (id) on delete set null,
  mensaje text,
  estado text not null default 'pendiente' check (estado in ('pendiente', 'aceptada', 'rechazada')),
  creado_en timestamptz not null default now(),
  respondido_en timestamptz,
  respondido_por text,
  unique (encuentro_id, liga_invitada)
);
create index if not exists encuentro_invitaciones_invitada on public.encuentro_invitaciones (liga_invitada, estado);
alter table public.encuentro_invitaciones enable row level security;
drop policy if exists liga_aislada on public.encuentro_invitaciones;
create policy liga_aislada on public.encuentro_invitaciones for all to liga_api using (liga_id = liga_actual()) with check (liga_id = liga_actual());
grant select, insert, update, delete on public.encuentro_invitaciones to liga_api;
