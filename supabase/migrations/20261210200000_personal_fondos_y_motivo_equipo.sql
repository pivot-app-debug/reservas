-- Victor, 2026-12-10. Aditiva: no borra ni cambia datos.
-- 1) Quien pidió no recibir fondos de viaje: periodos [{desde, hasta}] para no tocar fondos anteriores.
alter table public.equipo add column if not exists sin_fondos_viaje jsonb not null default '[]'::jsonb;
-- 2) Por qué cambió de equipo (lo escribe el recálculo mensual).
alter table public.historial_tier add column if not exists motivo text;
alter table public.cambios_equipo add column if not exists motivo text;
