-- Prueba gratis de Pro por 30 días, una vez por liga (Victor, 19-12-2026).
alter table public.ligas add column if not exists prueba_pro_en timestamptz;
