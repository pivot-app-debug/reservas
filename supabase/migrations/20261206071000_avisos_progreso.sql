-- Avisos diarios de Progreso (Victor, 2026-12-06): 2 semanas sin venir y,
-- los lunes, 30 días sin evaluación (acción avisosDiariosProgreso de
-- avisos_progreso.ts). La acción compara el secreto que manda el cron con el
-- del vault (cron_secret) con esta función, que solo puede usar service_role.
create or replace function public.cron_secreto_ok(s text) returns boolean
language sql security definer set search_path = public, vault as $$
  select coalesce(s <> '' and s = (select decrypted_secret from vault.decrypted_secrets where name = 'cron_secret' limit 1), false)
$$;
revoke all on function public.cron_secreto_ok(text) from public, anon, authenticated;
grant execute on function public.cron_secreto_ok(text) to service_role;

-- Mismo llamado que notificaciones-diarias (mismas cabeceras), con otra acción
-- y el secreto en el cuerpo. 9:23 de Ecuador.
select cron.schedule(
  'avisos-progreso',
  '23 14 * * *',
  replace(
    (select command from cron.job where jobname = 'notificaciones-diarias'),
    '''{"action":"cronDiario"}''::jsonb',
    'jsonb_build_object(''action'', ''avisosDiariosProgreso'', ''secreto'', (SELECT decrypted_secret FROM vault.decrypted_secrets WHERE name = ''cron_secret'' LIMIT 1))'
  )
);
