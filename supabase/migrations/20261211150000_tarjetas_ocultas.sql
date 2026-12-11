-- Victor, 2026-12-11: las tarjetas informativas ocultas se guardan en la
-- ficha (antes solo en el teléfono y volvían a aparecer). Aditiva.
alter table public.equipo add column if not exists tarjetas_ocultas jsonb not null default '[]'::jsonb;
