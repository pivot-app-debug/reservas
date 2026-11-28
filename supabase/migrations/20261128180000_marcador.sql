-- Parte 5: marcador oficial propio (Victor, 2026-11-28; solo roller derby).
-- Registro de eventos: cada acción (empezar jam, sumar puntos, falta, sentarse
-- en la caja…) se guarda una sola vez y el estado del partido se reconstruye
-- desde el registro. Deshacer = un evento que anula a otro. Un partido por fila.
create table if not exists public.marcador_partidos (
  id uuid primary key default gen_random_uuid(),
  liga_id uuid not null default coalesce(liga_actual(), '00000000-0000-4000-8000-00000000c0de'::uuid),
  encuentro_partido_id uuid references public.encuentro_partidos (id) on delete set null,
  nombre text not null,
  equipos jsonb not null default '[]'::jsonb,   -- [{nombre, color, roster:[{numero, nombre, username}]}] x2
  config jsonb not null default '{}'::jsonb,    -- duración de periodo, jam, line-up, tiempo muerto…
  estado text not null default 'preparando' check (estado in ('preparando', 'en_curso', 'terminado')),
  creado_por text,
  creado_en timestamptz not null default now(),
  terminado_en timestamptz
);

create table if not exists public.marcador_eventos (
  id bigint generated always as identity primary key,
  liga_id uuid not null default coalesce(liga_actual(), '00000000-0000-4000-8000-00000000c0de'::uuid),
  partido_id uuid not null references public.marcador_partidos (id) on delete cascade,
  uid text not null,                            -- id del teléfono que lo creó (no se repite)
  tipo text not null,
  datos jsonb not null default '{}'::jsonb,
  t timestamptz not null,                       -- hora del hecho (corregida con la hora del servidor)
  dispositivo text,
  autor text,
  creado_en timestamptz not null default now(),
  unique (partido_id, uid)
);
create index if not exists marcador_eventos_partido on public.marcador_eventos (partido_id, id);

do $$
declare t text;
begin
  foreach t in array array['marcador_partidos', 'marcador_eventos'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists liga_aislada on public.%I', t);
    execute format('create policy liga_aislada on public.%I for all to liga_api using (liga_id = liga_actual()) with check (liga_id = liga_actual())', t);
    execute format('grant select, insert, update, delete on public.%I to liga_api', t);
  end loop;
end $$;
