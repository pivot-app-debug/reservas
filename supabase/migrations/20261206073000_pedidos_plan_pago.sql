-- Pedidos de plan de pago desde Asistiré (Victor, 2026-12-06).
create table if not exists public.pedidos_plan_pago (
  id bigint generated always as identity primary key,
  liga_id uuid not null default coalesce(liga_actual(), '00000000-0000-4000-8000-00000000c0de') references public.ligas(id),
  username text not null,
  nombre text,
  monto numeric not null,
  meses int not null,
  nota text,
  estado text not null default 'pendiente',
  creado timestamptz not null default now(),
  cerrado timestamptz
);
alter table public.pedidos_plan_pago enable row level security;
create policy liga_aislada on public.pedidos_plan_pago for all to liga_api using (liga_id = liga_actual()) with check (liga_id = liga_actual());
grant select, insert, update, delete on public.pedidos_plan_pago to liga_api, service_role;
