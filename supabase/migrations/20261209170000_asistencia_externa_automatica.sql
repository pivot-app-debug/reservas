-- Asistencia externa automática entre ligas (Victor, 2026-12-09).
--
-- Cuando una persona con ficha en varias ligas de Pivot entrena en el evento
-- de una liga, el servidor le escribe sola una asistencia externa en cada una
-- de sus otras ligas (ver `_asistenciaExternaEnOtrasLigas()` en
-- supabase/functions/api/index.ts). Esa fila es la misma que carga a mano un
-- Pivot con `adminRegistrarAsistenciaExterna()`: `origen = 'Externa'`,
-- estado 'A tiempo', sin fila en `asistencias` y con `id_evento`
-- determinístico `ext_<id del evento>` (el manual usa `ext_<uuid>`).
--
-- El código verifica antes de insertar; este índice es el cierre de la
-- carrera (2 Pivots marcando al mismo tiempo). Es aditivo y el código
-- funciona igual si no está aplicado: la verificación previa evita los
-- duplicados en el caso normal. Las externas manuales ya existentes no
-- chocan (cada una tiene su propio uuid).
create unique index if not exists log_asistencias_externa_unica
  on public.log_asistencias (liga_id, id_evento, nombre_usuario)
  where origen = 'Externa';
