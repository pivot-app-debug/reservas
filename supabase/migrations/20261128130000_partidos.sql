-- Partidos del equipo, parte 1 (Victor, 2026-11-28): un evento «Partido» del
-- calendario con rival, equipo que juega y fecha límite para postularse; el
-- equipo técnico arma el roster con posiciones y lo anuncia.
create table if not exists public.partidos (
  liga_id uuid not null default coalesce(liga_actual(), '00000000-0000-4000-8000-00000000c0de'::uuid),
  id_evento text not null,
  rival text not null default '',
  equipo text,                          -- equipo de la liga que juega (null = todos)
  limite timestamptz,                   -- hasta cuándo se puede postular
  cupo int not null default 14,
  estado text not null default 'abierto' check (estado in ('abierto', 'cerrado', 'anunciado')),
  anunciado_en timestamptz,
  asistencia_en timestamptz,            -- cuándo se anotó la asistencia del roster
  creado_por text,
  creado_en timestamptz not null default now(),
  primary key (liga_id, id_evento)
);

create table if not exists public.partido_personas (
  liga_id uuid not null default coalesce(liga_actual(), '00000000-0000-4000-8000-00000000c0de'::uuid),
  id_evento text not null,
  username text not null,
  respuesta text check (respuesta in ('postulo', 'quizas', 'no')),
  nota text,
  en_roster boolean not null default false,
  posiciones text[] not null default '{}',
  suplente boolean not null default false,
  actualizado_en timestamptz not null default now(),
  primary key (liga_id, id_evento, username)
);

alter table public.partidos enable row level security;
alter table public.partido_personas enable row level security;
drop policy if exists liga_aislada on public.partidos;
create policy liga_aislada on public.partidos for all to liga_api using (liga_id = liga_actual()) with check (liga_id = liga_actual());
drop policy if exists liga_aislada on public.partido_personas;
create policy liga_aislada on public.partido_personas for all to liga_api using (liga_id = liga_actual()) with check (liga_id = liga_actual());
grant select, insert, update, delete on public.partidos to liga_api;
grant select, insert, update, delete on public.partido_personas to liga_api;
