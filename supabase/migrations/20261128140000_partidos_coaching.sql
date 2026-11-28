-- Partidos, parte 2: coaching (Victor, 2026-11-28). Antes (estrategia y
-- líneas planeadas), durante (cada jam: quién entra, puntos, lead; faltas por
-- persona) y después (qué funcionó, qué falló, cansancio y rendimiento).
alter table public.partidos add column if not exists estrategia text;
alter table public.partidos add column if not exists lineas jsonb not null default '[]'::jsonb;
alter table public.partidos add column if not exists cierre jsonb not null default '{}'::jsonb;

alter table public.partido_personas add column if not exists cansancio int check (cansancio between 1 and 5);
alter table public.partido_personas add column if not exists rendimiento int check (rendimiento between 1 and 5);
alter table public.partido_personas add column if not exists nota_post text;

create table if not exists public.partido_jams (
  liga_id uuid not null default coalesce(liga_actual(), '00000000-0000-4000-8000-00000000c0de'::uuid),
  id_evento text not null,
  periodo int not null,
  jam int not null,
  jammer text,
  pivot text,
  blockers text[] not null default '{}',
  puntos int not null default 0,          -- de nuestro equipo
  puntos_rival int not null default 0,
  lead text check (lead in ('nuestro', 'rival')),
  nota text,
  actualizado_por text,
  actualizado_en timestamptz not null default now(),
  primary key (liga_id, id_evento, periodo, jam)
);

create table if not exists public.partido_faltas (
  id uuid primary key default gen_random_uuid(),
  liga_id uuid not null default coalesce(liga_actual(), '00000000-0000-4000-8000-00000000c0de'::uuid),
  id_evento text not null,
  periodo int not null,
  jam int not null,
  username text not null,
  codigo text not null,
  creado_por text,
  creado_en timestamptz not null default now(),
  borrada_en timestamptz
);
create index if not exists partido_faltas_evento on public.partido_faltas (liga_id, id_evento);

alter table public.partido_jams enable row level security;
alter table public.partido_faltas enable row level security;
drop policy if exists liga_aislada on public.partido_jams;
create policy liga_aislada on public.partido_jams for all to liga_api using (liga_id = liga_actual()) with check (liga_id = liga_actual());
drop policy if exists liga_aislada on public.partido_faltas;
create policy liga_aislada on public.partido_faltas for all to liga_api using (liga_id = liga_actual()) with check (liga_id = liga_actual());
grant select, insert, update, delete on public.partido_jams to liga_api;
grant select, insert, update, delete on public.partido_faltas to liga_api;
