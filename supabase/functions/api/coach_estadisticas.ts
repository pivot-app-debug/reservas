// Estadísticas de una persona del equipo técnico (Victor, 2026-12-06): mes a
// mes en el último año, cuántas evaluaciones, feedback, notas y planes hizo,
// a cuántos entrenamientos llegó a tiempo o tarde y cuántos se cancelaron.
// Lo ve la propia persona, el equipo técnico aprobado y los Pivots.

import type { DepsSocial } from './social.ts';

export const ACCIONES_COACH_ESTADISTICAS = new Set(['estadisticasCoach', 'estadisticasCoachDetalle']);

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
  // Evaluaciones: una por persona y día, no una por habilidad (Victor,
  // 18-12-2026: decía 386 cuando eran 28).
  {
    const { data } = await db.from('coach_evaluaciones').select('username, creado_en').eq('coach', objetivo).gte('creado_en', desde);
    const vistos = new Set<string>();
    for (const x of data ?? []) {
      const dia = String((x as any).creado_en).substring(0, 10);
      const clave = `${(x as any).username}|${dia}`;
      if (vistos.has(clave)) continue;
      vistos.add(clave);
      const m = mesDe(dia);
      if (m in ev) ev[m]++;
    }
  }
  await Promise.all([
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

/// El detalle detrás de cada número (Victor, 18-12-2026): evaluaciones (por
/// persona y día, con las habilidades y el nivel), feedback, notas o planes,
/// del año elegido y, si vienen, de los meses elegidos. Mismos permisos que
/// estadisticasCoach.
async function _autorizado(params: Record<string, any>, deps: DepsSocial): Promise<string | null> {
  const db = deps.db;
  const yo = params.token ? await deps.validarToken(String(params.token)) : null;
  const admin = params.adminToken ? await deps.validarAdminToken(String(params.adminToken)) : null;
  const objetivo = String(params.username ?? yo ?? '');
  if (!objetivo || (!yo && !admin)) return null;
  if (objetivo !== yo && !admin) {
    const { data: c } = await db.from('coaches').select('estado').eq('username', yo).maybeSingle();
    if (c?.estado !== 'aprobado') return null;
  }
  return objetivo;
}

export async function estadisticasCoachDetalle(params: Record<string, any>, deps: DepsSocial): Promise<Record<string, any>> {
  const db = deps.db;
  const objetivo = await _autorizado(params, deps);
  if (!objetivo) return { exito: false, error: 'No autorizado.' };
  const anio = Number(params.anio) || new Date().getUTCFullYear();
  let meses: number[] = [];
  try { meses = (typeof params.meses === 'string' ? JSON.parse(params.meses) : params.meses ?? []).map(Number).filter((m: number) => m >= 1 && m <= 12); } catch { meses = []; }
  const desde = `${anio}-01-01`, hasta = `${anio + 1}-01-01`;
  const enMes = (f: string) => !meses.length || meses.includes(Number(String(f).substring(5, 7)));
  const tipo = String(params.tipo ?? 'evaluaciones');
  const nombres = async (us: string[]) => {
    const out = new Map<string, { nombre: string; foto: string }>();
    const unicos = [...new Set(us.filter(Boolean))];
    if (!unicos.length) return out;
    const { data } = await db.from('equipo').select('username, nombre_derby, foto_perfil').in('username', unicos);
    for (const r of data ?? []) out.set(r.username, { nombre: (r.nombre_derby ?? '').trim() || r.username, foto: r.foto_perfil ?? '' });
    for (const u of unicos) if (!out.has(u)) out.set(u, { nombre: u, foto: '' });
    return out;
  };
  let items: any[] = [];
  if (tipo === 'evaluaciones') {
    const { data } = await db.from('coach_evaluaciones').select('username, habilidad_id, nivel, creado_en').eq('coach', objetivo).gte('creado_en', desde).lt('creado_en', hasta);
    const ids = [...new Set((data ?? []).map((x: any) => x.habilidad_id).filter(Boolean))];
    const { data: hs } = ids.length ? await db.from('coach_habilidades').select('id, nombre, categoria').in('id', ids) : { data: [] };
    const hab = new Map((hs ?? []).map((h: any) => [h.id, h]));
    const grupos = new Map<string, any>();
    for (const x of data ?? []) {
      const dia = String((x as any).creado_en).substring(0, 10);
      if (!enMes(dia)) continue;
      const k = `${(x as any).username}|${dia}`;
      if (!grupos.has(k)) grupos.set(k, { usuario: (x as any).username, fecha: dia, habilidades: [] });
      const h = hab.get((x as any).habilidad_id) as any;
      grupos.get(k).habilidades.push({ nombre: h?.nombre ?? 'Habilidad', grupo: h?.categoria ?? '', nivel: (x as any).nivel ?? '' });
    }
    items = [...grupos.values()];
  } else if (tipo === 'feedback') {
    const { data } = await db.from('coach_feedback').select('username, fecha, creado_en, tema, nota, comentario').eq('coach', objetivo).gte('creado_en', desde).lt('creado_en', hasta);
    items = (data ?? []).map((x: any) => ({ usuario: x.username, fecha: String(x.fecha ?? x.creado_en).substring(0, 10), tema: x.tema ?? '', nota: x.nota, texto: x.comentario ?? '' })).filter((x: any) => enMes(x.fecha));
  } else if (tipo === 'notas') {
    const { data } = await db.from('coach_notas').select('username, texto, creado_en').eq('coach', objetivo).gte('creado_en', desde).lt('creado_en', hasta);
    items = (data ?? []).map((x: any) => ({ usuario: x.username, fecha: String(x.creado_en).substring(0, 10), texto: x.texto ?? '' })).filter((x: any) => enMes(x.fecha));
  } else if (tipo === 'planes') {
    const { data } = await db.from('coach_planes').select('fecha, actualizado_en, equipo, bloques, compartido').eq('coach', objetivo).gte('actualizado_en', desde).lt('actualizado_en', hasta);
    items = (data ?? []).map((x: any) => ({
      fecha: String(x.fecha ?? x.actualizado_en).substring(0, 10),
      equipo: x.equipo ?? '',
      bloques: Array.isArray(x.bloques) ? x.bloques.length : 0,
      compartido: x.compartido === true,
    })).filter((x: any) => enMes(x.fecha));
  }
  const ps = await nombres(items.map((x) => x.usuario));
  for (const x of items) if (x.usuario) Object.assign(x, { nombre: ps.get(x.usuario)?.nombre ?? x.usuario, foto: ps.get(x.usuario)?.foto ?? '' });
  items.sort((a, b) => String(b.fecha).localeCompare(String(a.fecha)));
  return { exito: true, tipo, items };
}
