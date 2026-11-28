-- Partidos, parte 3: organización de encuentros (Victor, 2026-11-28; solo
-- roller derby, los organizan los Pivots). Un encuentro es un partido 1 vs 1,
-- un triangular o un torneo: equipos, calendario de partidos que se corre solo
-- con los atrasos, oficiales, tareas, equipamiento y caja del evento.
create table if not exists public.encuentros (
  id uuid primary key default gen_random_uuid(),
  liga_id uuid not null default coalesce(liga_actual(), '00000000-0000-4000-8000-00000000c0de'::uuid),
  id_evento text,                          -- evento del calendario
  nombre text not null,
  formato text not null default 'partido' check (formato in ('partido', 'triangular', 'torneo')),
  lugar text,
  inicio timestamptz,
  duracion_min int not null default 120,   -- bloque de cada partido
  descanso_min int not null default 30,
  estado text not null default 'preparando' check (estado in ('preparando', 'en_curso', 'terminado')),
  cajeros text[] not null default '{}',    -- quienes anotan ventas en la caja
  caja_cerrada_en timestamptz,
  caja_cerrada_por text,
  creado_por text,
  creado_en timestamptz not null default now()
);

create table if not exists public.encuentro_equipos (
  id uuid primary key default gen_random_uuid(),
  liga_id uuid not null default coalesce(liga_actual(), '00000000-0000-4000-8000-00000000c0de'::uuid),
  encuentro_id uuid not null references public.encuentros (id) on delete cascade,
  nombre text not null,
  liga text,                               -- liga de origen (equipos de fuera)
  contacto text,
  propio boolean not null default false,   -- equipo de nuestra liga
  equipo text,                             -- categoría de la liga si es propio
  estado text not null default 'invitado' check (estado in ('invitado', 'inscrito', 'pagado')),
  orden int not null default 0
);

create table if not exists public.encuentro_partidos (
  id uuid primary key default gen_random_uuid(),
  liga_id uuid not null default coalesce(liga_actual(), '00000000-0000-4000-8000-00000000c0de'::uuid),
  encuentro_id uuid not null references public.encuentros (id) on delete cascade,
  orden int not null default 0,
  equipo_a uuid references public.encuentro_equipos (id) on delete set null,
  equipo_b uuid references public.encuentro_equipos (id) on delete set null,
  inicio_plan timestamptz,
  inicio_real timestamptz,
  fin_real timestamptz,
  estado text not null default 'pendiente' check (estado in ('pendiente', 'en_juego', 'terminado')),
  puntos_a int,
  puntos_b int,
  id_evento_partido text                   -- partido del equipo (postulación y modo partido)
);

create table if not exists public.encuentro_oficiales (
  id uuid primary key default gen_random_uuid(),
  liga_id uuid not null default coalesce(liga_actual(), '00000000-0000-4000-8000-00000000c0de'::uuid),
  encuentro_id uuid not null references public.encuentros (id) on delete cascade,
  username text,                           -- si es de la liga
  nombre text not null,
  contacto text,
  rol text not null,
  partido_id uuid references public.encuentro_partidos (id) on delete set null,
  estado text not null default 'invitado' check (estado in ('invitado', 'confirmado'))
);

create table if not exists public.encuentro_equipamiento (
  id uuid primary key default gen_random_uuid(),
  liga_id uuid not null default coalesce(liga_actual(), '00000000-0000-4000-8000-00000000c0de'::uuid),
  encuentro_id uuid not null references public.encuentros (id) on delete cascade,
  lista_id uuid,                           -- lista de Inventario (opcional)
  nombre text not null,
  cantidad int not null default 1,
  responsable text,
  listo boolean not null default false
);

create table if not exists public.encuentro_ventas (
  id uuid primary key default gen_random_uuid(),
  liga_id uuid not null default coalesce(liga_actual(), '00000000-0000-4000-8000-00000000c0de'::uuid),
  encuentro_id uuid not null references public.encuentros (id) on delete cascade,
  concepto text not null check (concepto in ('entrada', 'inscripcion', 'buffet', 'merch', 'otro')),
  detalle text,
  monto numeric(12, 2) not null check (monto > 0),
  cuenta_id uuid not null,                 -- efectivo o cuenta de la liga (tesoreria_cuentas)
  registrado_por text,
  creado_en timestamptz not null default now(),
  anulada_en timestamptz,
  anulada_por text
);

-- Tareas del encuentro y etiqueta del evento en Finanzas.
alter table public.tareas add column if not exists encuentro_id uuid;
alter table public.tesoreria_movimientos add column if not exists etiqueta text;

do $$
declare t text;
begin
  foreach t in array array['encuentros', 'encuentro_equipos', 'encuentro_partidos', 'encuentro_oficiales', 'encuentro_equipamiento', 'encuentro_ventas'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists liga_aislada on public.%I', t);
    execute format('create policy liga_aislada on public.%I for all to liga_api using (liga_id = liga_actual()) with check (liga_id = liga_actual())', t);
    execute format('grant select, insert, update, delete on public.%I to liga_api', t);
  end loop;
end $$;
