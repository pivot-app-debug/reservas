-- Habilidades por equipo (Victor, 18-12-2026): cada grupo de habilidades dice
-- para qué equipos es (vacío = todos). Básicas pasa a Mirlxs y Elementos
-- (avanzada) a Quindes; en la liga de prueba, a sus dos equipos.
alter table coach_niveles add column if not exists equipos text[] not null default '{}';
update coach_niveles set equipos = '{Mirlxs}' where liga_id = '00000000-0000-4000-8000-00000000c0de' and clave = 'basica' and equipos = '{}';
update coach_niveles set equipos = '{Quindes}' where liga_id = '00000000-0000-4000-8000-00000000c0de' and clave = 'avanzada' and equipos = '{}';
update coach_niveles set equipos = '{"Equipo Clase"}' where liga_id = '0a000000-0000-4000-8000-0000000000aa' and clave = 'basica' and equipos = '{}';
update coach_niveles set equipos = '{"Equipo Mes"}' where liga_id = '0a000000-0000-4000-8000-0000000000aa' and clave = 'avanzada' and equipos = '{}';
