-- Límites del plan gratis (Victor, 19-12-2026): un equipo, un Pivot, 15 personas
-- y solo entrenamientos. Se controlan en la base para que valgan por cualquier camino.
create or replace function public.liga_es_pro(l uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select plan = 'pro' and (plan_hasta is null or plan_hasta > now()) from ligas where id = l), false)
$$;

create or replace function public.limite_plan_gratis() returns trigger
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if new.liga_id is null or public.liga_es_pro(new.liga_id) then return new; end if;
  if tg_table_name = 'config_tiers' then
    select count(*) into n from config_tiers where liga_id = new.liga_id;
    if n >= 1 then raise exception 'PRO: En la versión gratis hay un solo equipo.'; end if;
  elsif tg_table_name = 'admins' then
    select count(*) into n from admins where liga_id = new.liga_id;
    if n >= 1 then raise exception 'PRO: En la versión gratis hay un solo Pivot.'; end if;
  elsif tg_table_name = 'equipo' then
    select count(*) into n from equipo where liga_id = new.liga_id and eliminado_en is null;
    if n >= 15 then raise exception 'PRO: La versión gratis llega hasta 15 personas.'; end if;
  elsif tg_table_name = 'venues' then
    if coalesce(new.tipo_icono, 'Entrenamiento') <> 'Entrenamiento' then
      raise exception 'PRO: En la versión gratis solo se crean entrenamientos.';
    end if;
  end if;
  return new;
end $$;

drop trigger if exists limite_plan_gratis on public.config_tiers;
create trigger limite_plan_gratis before insert on public.config_tiers for each row execute function public.limite_plan_gratis();
drop trigger if exists limite_plan_gratis on public.admins;
create trigger limite_plan_gratis before insert on public.admins for each row execute function public.limite_plan_gratis();
drop trigger if exists limite_plan_gratis on public.equipo;
create trigger limite_plan_gratis before insert on public.equipo for each row execute function public.limite_plan_gratis();
drop trigger if exists limite_plan_gratis on public.venues;
create trigger limite_plan_gratis before insert or update of tipo_icono on public.venues for each row execute function public.limite_plan_gratis();
