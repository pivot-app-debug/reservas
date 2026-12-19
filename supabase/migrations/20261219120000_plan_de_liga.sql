-- Plan de cada liga (Victor, 19-12-2026): gratis o pro. plan_hasta null = sin vencimiento.
alter table public.ligas add column if not exists plan text not null default 'gratis';
alter table public.ligas add column if not exists plan_hasta timestamptz;
do $$ begin
  alter table public.ligas add constraint ligas_plan_valido check (plan in ('gratis','pro'));
exception when duplicate_object then null; end $$;
-- Las ligas que ya existen (Quindes y la de prueba) quedan en Pro de por vida.
update public.ligas set plan = 'pro', plan_hasta = null where creada_en < '2026-12-20';
