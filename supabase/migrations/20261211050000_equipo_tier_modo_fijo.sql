-- QA-001 (2026-12-11): el servidor guarda tier_modo = 'fijo' para Personal de liga
-- y al fijar el equipo a mano, pero la restricción no lo aceptaba. Solo suma un valor.
alter table public.equipo drop constraint if exists equipo_tier_modo_check;
alter table public.equipo add constraint equipo_tier_modo_check check (tier_modo = any (array['auto'::text, 'quinde'::text, 'mirlxs'::text, 'fijo'::text]));
