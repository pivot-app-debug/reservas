// Estadísticas de una persona del equipo técnico (Victor, 2026-12-06): mes a
// mes en el último año, cuántas evaluaciones, feedback, notas y planes hizo,
// a cuántos entrenamientos llegó a tiempo o tarde y cuántos se cancelaron.
// Lo ve la propia persona, el equipo técnico aprobado y los Pivots.

import type { DepsSocial } from './social.ts';

export const ACCIONES_COACH_ESTADISTICAS = new Set(['estadisticasCoach']);

function mesDe(f: string): string {
  return String(f ?? '').substring(0, 7);
}

export async function estadisticasCoach(params: Record<string, any>, deps: DepsSocial): Promise<Record<string, any>> {
  const db = deps.db;
  const yo = params.token ? await deps.validarToken(String(params.token)) : null;
  const admin = params.adminToken ? await deps.validarAdminToken(String(params.adminToken)) : null;
  const objetivo = String(params.username ?? yo ?? '');
  if (!objetivo || (!yo && !admin)) return { exito: false, error: 'Inicia sesión.' };
  if (objetivo !== yo && !admin) {
    const { data: c } = await db.from('coaches').select('estado').eq('username', yo).maybeSingle();
    if (c?.estado !== 'aprobado') return { exito: false, error: 'No autorizado.' };
  }

  const hoy = new Date();
  // Con `anio` (Victor, 18-12-2026: en Progreso se filtra por mes o año): los
  // meses de ese año que ya empezaron; sin él, los últimos 12 meses.
  const anio = Number(params.anio) || 0;
  const meses: string[] = [];
  let desde: string;
  if (anio >= 2000 && anio <= hoy.getUTCFullYear()) {
    const hasta = anio === hoy.getUTCFullYear() ? hoy.getUTCMonth() : 11;
    for (let m = 0; m <= hasta; m++) meses.push(`${anio}-${String(m + 1).padStart(2, '0')}`);
    desde = new Date(Date.UTC(anio, 0, 1)).toISOString();
  } else {
    desde = new Date(Date.UTC(hoy.getUTCFullYear(), hoy.getUTCMonth() - 11, 1)).toISOString();
    for (let i = 11; i >= 0; i--) {
      meses.push(new Date(Date.UTC(hoy.getUTCFullYear(), hoy.getUTCMonth() - i, 1)).toISOString().substring(0, 7));
    }
  }
  const base = () => Object.fromEntries(meses.map((m) => [m, 0])) as Record<string, number>;
  const ev = base(), fb = base(), no = base(), pl = base(), aTiempo = base(), tarde = base(), cancelados = base(), sinVenir = base();

  const contar = async (tabla: string, campoFecha: string, destino: Record<string, number>) => {
    const { data } = await db.from(tabla).select(campoFecha).eq('coach', objetivo).gte(campoFecha, desde);
    for (const x of data ?? []) {
      const m = mesDe((x as any)[campoFecha]);
      if (m in destino) destino[m]++;
    }
  };
  await Promise.all([
    contar('coach_evaluaciones', 'creado_en', ev),
    contar('coach_feedback', 'creado_en', fb),
    contar('coach_notas', 'creado_en', no),
    contar('coach_planes', 'actualizado_en', pl),
  ]);

  // Entrenamientos: a tiempo o tarde según la asistencia; cancelados, los de la liga.
  const { data: ents } = await db.from('asistencias').select('fecha, a_horario, tarde, estado')
    .eq('tipo_evento', 'Entrenamiento').gte('fecha', desde.substring(0, 10)).lte('fecha', hoy.toISOString().substring(0, 10));
  const esta = (lista: any) => String(lista ?? '').split(',').map((x) => x.trim().toLowerCase()).includes(objetivo.toLowerCase());
  for (const e of ents ?? []) {
    const m = mesDe((e as any).fecha);
    if (!(m in aTiempo)) continue;
    if (String((e as any).estado ?? '').toLowerCase().includes('cancel')) {
      cancelados[m]++;
      continue;
    }
    if (esta((e as any).a_horario)) aTiempo[m]++;
    else if (esta((e as any).tarde)) tarde[m]++;
    else sinVenir[m]++;
  }

  const porMes = meses.map((m) => ({
    mes: m,
    evaluaciones: ev[m],
    feedback: fb[m],
    notas: no[m],
    planes: pl[m],
    aTiempo: aTiempo[m],
    tarde: tarde[m],
    sinVenir: sinVenir[m],
    cancelados: cancelados[m],
  }));
  const suma = (k: keyof (typeof porMes)[number]) => porMes.reduce((a, x) => a + Number(x[k] ?? 0), 0);
  return {
    exito: true,
    porMes,
    total: {
      evaluaciones: suma('evaluaciones'),
      feedback: suma('feedback'),
      notas: suma('notas'),
      planes: suma('planes'),
      aTiempo: suma('aTiempo'),
      tarde: suma('tarde'),
      sinVenir: suma('sinVenir'),
      cancelados: suma('cancelados'),
    },
  };
}
