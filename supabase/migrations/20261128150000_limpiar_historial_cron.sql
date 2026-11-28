-- Historial de tareas automáticas (Victor, 2026-11-28): ocupaba 60 MB de 83.
-- Se borra lo de más de 7 días y queda una limpieza diaria (04:23 UTC).
delete from cron.job_run_details where end_time < now() - interval '7 days';
select cron.schedule('limpiar-historial-cron', '23 4 * * *', $$delete from cron.job_run_details where end_time < now() - interval '7 days'$$);
