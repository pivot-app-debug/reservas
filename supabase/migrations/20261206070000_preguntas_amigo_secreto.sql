-- Preguntas anónimas al amigo secreto (Victor, 2026-12-06): quien regala le
-- pregunta a quien le toca sin revelarse; la respuesta llega desde Novedades.
-- Se borran solas 3 días después de la fiesta para no dejar basura.
create table if not exists public.social_preguntas_amigo (
  id uuid primary key default gen_random_uuid(),
  liga_id uuid,
  id_evento text not null,
  de text not null,
  para text not null,
  pregunta text not null,
  respuesta text,
  creada timestamptz not null default now(),
  respondida timestamptz
);
create index if not exists social_preguntas_amigo_evento on public.social_preguntas_amigo (id_evento, para);
alter table public.social_preguntas_amigo enable row level security;

select cron.schedule(
  'limpiar-preguntas-amigo',
  '41 4 * * *',
  $$delete from public.social_preguntas_amigo p using public.asistencias a
    where a.id_evento = p.id_evento and a.fecha < (now() at time zone 'America/Guayaquil')::date - 3$$
);
