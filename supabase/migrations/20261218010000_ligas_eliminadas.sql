-- Eliminar una liga (Victor, 18-12-2026): la liga queda marcada y nadie puede
-- entrar; a los 30 días `purgar_liga` borra todo lo que tenga su liga_id.
alter table public.ligas add column if not exists eliminada_en timestamptz;
alter table public.ligas add column if not exists eliminada_por text;

create or replace function public.purgar_liga(p_liga uuid)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  t record;
  pasada int;
  quedan int := 0;
begin
  if p_liga = '00000000-0000-4000-8000-00000000c0de'::uuid then
    raise exception 'Esta liga no se puede purgar';
  end if;
  if not exists (select 1 from ligas where id = p_liga and eliminada_en is not null) then
    raise exception 'La liga no está eliminada';
  end if;
  -- Varias pasadas: las claves foráneas entre tablas se resuelven solas.
  for pasada in 1..8 loop
    quedan := 0;
    for t in
      select c.table_name from information_schema.columns c
      join information_schema.tables tb on tb.table_schema = c.table_schema and tb.table_name = c.table_name and tb.table_type = 'BASE TABLE'
      where c.table_schema = 'public' and c.column_name = 'liga_id' and c.table_name <> 'ligas'
    loop
      begin
        execute format('delete from public.%I where liga_id = $1', t.table_name) using p_liga;
      exception when foreign_key_violation then
        quedan := quedan + 1;
      end;
    end loop;
    exit when quedan = 0;
  end loop;
  if quedan = 0 then
    delete from ligas where id = p_liga;
  end if;
  return quedan;
end;
$$;

revoke all on function public.purgar_liga(uuid) from public, anon, authenticated;
