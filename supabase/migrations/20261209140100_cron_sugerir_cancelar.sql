-- Cron de sugerencia de cancelación (Victor, 2026-12-09): cada 15 minutos
-- llama a la Edge Function `api` (`action:'cronSugerirCancelar'`) para avisar
-- a los Pivots cuando un entrenamiento de hoy empieza en menos de 2 horas y
-- hay menos personas anotadas que el mínimo de la liga.
--
-- Mismo mecanismo que el resto de los crons que pegan contra `api`: headers
-- `apikey`/`Authorization` con la anon key y `x-cron-secret` leído de Vault
-- (ver 20260912150000_fix_cron_gateway_auth_api.sql).
--
-- cron.schedule() con un jobname existente actualiza el job, no lo duplica.
SELECT cron.schedule(
  'sugerir-cancelar',
  '*/15 * * * *',
  $$
  SELECT net.http_post(
    url := 'https://uusbnreitoobqssizbfq.supabase.co/functions/v1/api',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'apikey', 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InV1c2JucmVpdG9vYnFzc2l6YmZxIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODYwNDg2NDgsImV4cCI6MjEwMTYyNDY0OH0.1LkHIpmhaA8pY_BKFGMiKK4VHoNzQcVAX05DC1BV4Wk',
      'Authorization', 'Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InV1c2JucmVpdG9vYnFzc2l6YmZxIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODYwNDg2NDgsImV4cCI6MjEwMTYyNDY0OH0.1LkHIpmhaA8pY_BKFGMiKK4VHoNzQcVAX05DC1BV4Wk',
      'x-cron-secret', (SELECT decrypted_secret FROM vault.decrypted_secrets WHERE name = 'cron_secret' LIMIT 1)
    ),
    body := '{"action":"cronSugerirCancelar"}'::jsonb
  )
  $$
);
