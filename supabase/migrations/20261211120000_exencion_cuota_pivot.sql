-- Victor, 2026-12-11 (arreglo a de cobros). Aditiva.
-- La exención de cuota que pone un Pivot (fila Paga cuota de la ficha) se
-- guarda aparte de la que da un estado (lesión, enfermedad...), así al volver
-- a Activx solo se quita la del estado y se conserva la del Pivot.
alter table public.equipo add column if not exists exenta_cuota_pivot boolean not null default false;

-- Quien hoy está exentx sin estar en un estado que exime (Activx, Ausente o
-- De viaje: esos estados nunca ponen la exención) y no es personal de liga,
-- la tiene porque la puso un Pivot. Solo llena la columna nueva.
update public.equipo
   set exenta_cuota_pivot = true
 where exenta_cuota = true
   and coalesce(personal_liga, false) = false
   and coalesce(estado_miembro, 'Activx') in ('Activx', 'Ausente', 'De viaje')
   and exenta_cuota_pivot = false;
