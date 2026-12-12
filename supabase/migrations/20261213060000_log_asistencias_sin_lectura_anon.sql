-- Seguridad (Victor, 12/12): log_asistencias ya no se lee con la clave pública.
-- Solo la leía la web vieja (sin uso). El servidor usa liga_api con liga_aislada.
-- Aplicada a mano por Victor en el editor SQL de Supabase.
drop policy if exists anon_lee_log_asistencias on public.log_asistencias;
