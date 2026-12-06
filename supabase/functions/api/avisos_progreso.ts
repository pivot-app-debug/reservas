// Avisos diarios de Progreso (Victor, 2026-12-06). Los llama un cron de
// pg_cron con el secreto del vault; no los puede pedir nadie desde la app.
//
// 1. A quien lleva 2 semanas sin venir (con entrenamientos en los que sí se
//    tomó asistencia): «No has venido a los últimos entrenamientos…», con
//    acceso a reportar su ausencia. Como mucho, uno cada 3 semanas.
// 2. Al equipo técnico, una vez por semana (lunes): quiénes vienen pero
//    llevan más de 30 días sin evaluación.

import type { DepsSocial } from './social.ts';

const PRESENTE = ['A tiempo', 'Tarde'];

function _fecha(d: Date): string {
  // Fecha de Ecuador (UTC-5) en YYYY-MM-DD.
  return new Date(d.getTime() - 5 * 3600 * 1000).toISOString().substring(0, 10);
}

function _hace(dias: number): string {
  return _fecha(new Date(Date.now() - dias * 86400 * 1000));
}

async function _yaAvisado(db: any, tipo: string, clave: string, desde: string): Promise<boolean> {
  const { data } = await db.from('push_enviados').select('enviado_en').eq('tipo', tipo).eq('id_evento', clave).gte('enviado_en', desde).limit(1);
  return (data ?? []).length > 0;
}

async function _anotar(db: any, tipo: string, clave: string, username: string, liga: string | null) {
  await db.from('push_enviados').insert({ tipo, id_evento: clave, username, enviado_en: new Date().toISOString(), liga_id: liga });
}

export async function avisosDiariosProgreso(params: Record<string, any>, deps: DepsSocial): Promise<Record<string, any>> {
  const db = deps.db;
  const { data: ok } = await db.rpc('cron_secreto_ok', { s: String(params.secreto ?? '') });
  if (ok !== true) return { exito: false, error: 'No autorizado.' };
  if (!deps.push) return { exito: false, error: 'Sin avisos configurados.' };

  const hoy = _fecha(new Date());
  const { data: marcas } = await db.from('log_asistencias').select('id_evento, fecha_entrenamiento, nombre_usuario, liga_id')
    .in('estado', PRESENTE).gte('fecha_entrenamiento', _hace(74));
  const { data: gente } = await db.from('equipo').select('username, nombre_derby, estado_miembro, viaje_hasta, personal_liga, liga_id').is('eliminado_en', null);

  const limite14 = _hace(14);
  const tomados14 = new Map<string, Set<string>>(); // liga -> eventos con asistencia tomada
  const vino14 = new Set<string>(), vinoAntes = new Set<string>(), vino30 = new Set<string>();
  const limite30 = _hace(30);
  for (const m of marcas ?? []) {
    const f = String(m.fecha_entrenamiento ?? '').substring(0, 10);
    if (f >= limite14) {
      const l = String(m.liga_id ?? '');
      if (!tomados14.has(l)) tomados14.set(l, new Set());
      tomados14.get(l)!.add(String(m.id_evento));
      vino14.add(m.nombre_usuario);
    } else {
      vinoAntes.add(m.nombre_usuario);
    }
    if (f >= limite30) vino30.add(m.nombre_usuario);
  }

  // 1. Dos semanas sin venir.
  let ausentes = 0;
  for (const p of gente ?? []) {
    const u = p.username;
    if (p.estado_miembro !== 'Activx' || p.personal_liga === true) continue;
    if (p.viaje_hasta && String(p.viaje_hasta).substring(0, 10) >= hoy) continue;
    if ((tomados14.get(String(p.liga_id ?? ''))?.size ?? 0) < 3) continue; // sin asistencia tomada no se sabe
    if (vino14.has(u) || !vinoAntes.has(u)) continue;
    if (await _yaAvisado(db, 'ausencia2s', u, _hace(21))) continue;
    try {
      await deps.push({
        tipo: 'ausencia',
        include_external_user_ids: [u],
        headings: { es: 'No has venido a los últimos entrenamientos' },
        contents: {
          es: 'Si necesitas ausentarte por un tiempo, ya sea por enfermedad, viaje o porque no puedes venir, avísale a tu liga. Toca para reportar tu ausencia.',
        },
        data: { pantalla: 'ausencia' },
      });
      await _anotar(db, 'ausencia2s', u, u, p.liga_id ?? null);
      ausentes++;
    } catch { /* un aviso que falla no frena el resto */ }
  }

  // 2. Lunes: quienes vienen y llevan más de 30 días sin evaluación, al equipo técnico.
  let ligasAvisadas = 0;
  const lunes = new Date(Date.now() - 5 * 3600 * 1000).getUTCDay() === 1;
  if (lunes || params.forzar === true) {
    const { data: evals } = await db.from('coach_evaluaciones').select('username, creado_en').gte('creado_en', new Date(Date.now() - 30 * 86400 * 1000).toISOString());
    const evaluadxs = new Set((evals ?? []).map((e: any) => e.username));
    const { data: coaches } = await db.from('coaches').select('username, liga_id, sin_avisos').eq('estado', 'aprobado');
    const porLiga = new Map<string, string[]>();
    for (const p of gente ?? []) {
      if (p.estado_miembro !== 'Activx' || p.personal_liga === true) continue;
      if (!vino30.has(p.username) || evaluadxs.has(p.username)) continue;
      const l = String(p.liga_id ?? '');
      if (!porLiga.has(l)) porLiga.set(l, []);
      porLiga.get(l)!.push((p.nombre_derby ?? '').trim() || p.username);
    }
    for (const [liga, nombres] of porLiga) {
      const destinatarixs = (coaches ?? []).filter((c: any) => String(c.liga_id ?? '') === liga && c.sin_avisos !== true).map((c: any) => c.username);
      if (!destinatarixs.length || !nombres.length) continue;
      if (await _yaAvisado(db, 'sinEvaluar30', `liga:${liga}`, _hace(6))) continue;
      const lista = nombres.slice(0, 3).join(', ') + (nombres.length > 3 ? ` y ${nombres.length - 3} más` : '');
      try {
        await deps.push({
          tipo: 'progreso',
          include_external_user_ids: destinatarixs,
          headings: { es: nombres.length === 1 ? '1 persona lleva más de 30 días sin evaluación' : `${nombres.length} personas llevan más de 30 días sin evaluación` },
          contents: { es: `Vienen a entrenar pero no tienen evaluaciones recientes: ${lista}.` },
          data: { pantalla: 'entrenamiento' },
        });
        await _anotar(db, 'sinEvaluar30', `liga:${liga}`, destinatarixs[0], liga || null);
        ligasAvisadas++;
      } catch { /* sigue con las demás ligas */ }
    }
  }
  return { exito: true, ausentes, ligasAvisadas };
}
