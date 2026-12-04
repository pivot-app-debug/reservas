-- Varias ligas por cuenta (Victor, 2026-12-04; ver claude/diseno-varias-ligas.md).
-- Una cuenta (correo) puede tener una ficha en hasta 3 ligas. Cada ficha
-- conserva su propio @usuario (la llave de `equipo` no cambia). Un mismo
-- correo puede ser Pivot en varias ligas: la llave de `admins` pasa a
-- (liga_id, email).

-- Respaldo previo de lo que cambia.
create schema if not exists respaldo;
revoke all on schema respaldo from public;
create table if not exists respaldo.admins_20261204 as table public.admins;
create table if not exists respaldo.equipo_correos_20261204 as
  select liga_id, username, email from public.equipo;

-- Cuentas: una por correo, comunes a todas las ligas. Solo el servidor
-- (service role) las lee y escribe.
create table if not exists public.cuentas (
  id uuid primary key default gen_random_uuid(),
  email text not null,
  creada_en timestamptz not null default now()
);
create unique index if not exists cuentas_email_idx on public.cuentas (lower(email));
alter table public.cuentas enable row level security;
revoke all on public.cuentas from anon, authenticated;

insert into public.cuentas (email)
select distinct lower(trim(email)) from (
  select email from public.equipo where coalesce(trim(email), '') like '%@%'
  union
  select email from public.admins where coalesce(trim(email), '') like '%@%'
) c
on conflict do nothing;

alter table public.equipo add column if not exists cuenta_id uuid references public.cuentas(id) on delete set null;
update public.equipo e set cuenta_id = c.id
  from public.cuentas c
  where e.cuenta_id is null and lower(trim(e.email)) = lower(c.email);
create index if not exists equipo_cuenta_idx on public.equipo (cuenta_id);

-- Pivot en varias ligas.
alter table public.admins drop constraint if exists admins_pkey;
alter table public.admins add constraint admins_pkey primary key (liga_id, email);
