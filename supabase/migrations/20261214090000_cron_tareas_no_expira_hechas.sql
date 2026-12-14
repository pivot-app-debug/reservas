-- Hallazgo A2 (13/12/2026): tareas hechas que aparecen «vencidas» y «nadie
-- las tomó». El cron de las 6:00 (`20260912190100_cron_marcar_tareas_vencidas.sql:47-55`)
-- pasaba a `expirada` cualquier tarea con `fecha_vencimiento` atrasada sin
-- mirar `asignaciones_tareas`: una tarea con una asignación `aprobada` (o
-- todavía `iniciada`/`pendiente_revision`) terminaba en el Baúl como
-- «Venció · se puede rescatar», y `getTareasApp()` la volvía a ofrecer porque
-- armaba `asignados` solo con asignaciones activas.
--
-- Fix: el cron no expira una tarea que tenga CUALQUIER asignación viva
-- (activa o terminada): `iniciada`, `pendiente_revision` o `aprobada`. Una
-- tarea con asignación aprobada ya se hizo, así que no se vence ni se vuelve
-- a ofrecer. `rechazada` no entra: al devolver una tarea,
-- `adminValidarTarea('rechazar')` la deja en `iniciada` (index.ts), y
-- esa sí tiene que poder vencer si nadie la termina.
--
-- Solo cambia la regla del cron: NO toca filas de `tareas` ni
-- `asignaciones_tareas` ya existentes, ni puntos ni montos ya pagados. Las
-- tareas que ya quedaron mal marcadas se listan en QA_RESULTADOS.md para que
-- Victor decida qué hacer con ellas a mano.
--
-- Aditiva e idempotente: se desagenda y se vuelve a agendar el mismo job,
-- igual que `20260828_regenerar_ventana_asistencias_rpc_cron.sql:204-215`.
-- Aplicar con `supabase db query --linked -f <archivo>` (no `supabase db
-- push`, roto en este repo -- ver MANIFEST.md).
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'marcar-tareas-vencidas') THEN
    PERFORM cron.unschedule('marcar-tareas-vencidas');
  END IF;
END $$;

SELECT cron.schedule(
  'marcar-tareas-vencidas',
  '0 6 * * *',
  $$
  UPDATE tareas t
  SET estado = 'expirada'
  WHERE t.estado IN ('no_iniciada', 'en_progreso')
    AND t.fecha_vencimiento < (NOW() AT TIME ZONE 'America/Guayaquil')::date
    AND NOT EXISTS (
      SELECT 1
      FROM asignaciones_tareas a
      WHERE a.tarea_id = t.id
        AND a.estado IN ('iniciada', 'pendiente_revision', 'aprobada')
    )
  $$
);
