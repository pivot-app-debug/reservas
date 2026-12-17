-- QA-100 / pregunta #38 (Victor, 15-12-2026): quitar las cuatro lecturas con
-- la clave pública el día de la beta. La app nueva lee estas tablas por la
-- acción `lecturaDirecta` (con sesión y por liga). Ojo: la web vieja y los
-- APK anteriores a 1.0.5xx las leían directo y dejarán de ver esos datos.
-- APLICAR EL LUNES 21-12-2026, no antes.
drop policy if exists anon_lee_asistencias on public.asistencias;
drop policy if exists "anon puede leer reglas_asistencia" on public.reglas_asistencia;
drop policy if exists select_anon on public.temporadas_descanso;
drop policy if exists anon_lee_venues on public.venues;
revoke select on public.asistencias, public.reglas_asistencia, public.temporadas_descanso, public.venues from anon;
