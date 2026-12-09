-- Cancelación con motivo y sugerencia de cancelar (Victor, 2026-12-09).
--
-- `motivo_cancelacion`: por qué se canceló el evento. Se muestra en el detalle
-- y en el aviso al equipo. Valores: clima | asistencia | entrenadores |
-- fuerza_mayor (validados en la Edge Function).
--
-- `sugerido_cancelar_en`: cuándo se avisó a los Pivots de que había poca gente
-- 2 horas antes. Evita que el cron de cada 15 minutos avise de nuevo.
--
-- Solo columnas nuevas: no se borra ni se cambia nada de lo que ya existe.
alter table if exists asistencias add column if not exists motivo_cancelacion text;
alter table if exists asistencias add column if not exists sugerido_cancelar_en timestamptz;

create index if not exists asistencias_sugerido_cancelar
  on asistencias (sugerido_cancelar_en);
