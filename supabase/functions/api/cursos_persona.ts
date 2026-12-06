// Cursos de una persona para Mi progreso (Victor, 2026-12-06): en qué cursos
// estuvo, si aprobó la evaluación final y a qué equipo pasó.

import type { DepsSocial } from './social.ts';

export const ACCIONES_CURSOS_PERSONA = new Set(['cursosDePersona']);

export async function cursosDePersona(params: Record<string, any>, deps: DepsSocial): Promise<Record<string, any>> {
  const yo = params.token ? await deps.validarToken(String(params.token)) : null;
  let username = yo;
  // Un Pivot puede ver los cursos de otra persona desde su progreso.
  if (params.username && params.username !== yo) {
    const admin = params.adminToken ? await deps.validarAdminToken(String(params.adminToken)) : null;
    if (!admin) return { exito: false, error: 'No autorizado.' };
    username = String(params.username);
  }
  if (!username) return { exito: false, error: 'Inicia sesión.' };
  const { data: ins, error } = await deps.db.from('curso_inscripciones')
    .select('curso_id, estado, resultado, equipo_final, created_at').eq('username', username).order('created_at', { ascending: false });
  if (error) return { exito: false, error: error.message };
  const ids = [...new Set((ins ?? []).map((x: any) => x.curso_id))];
  const { data: cursos } = ids.length ? await deps.db.from('cursos').select('id, nombre, fechas').in('id', ids) : { data: [] };
  const por = new Map((cursos ?? []).map((c: any) => [c.id, c]));
  const lista = (ins ?? [])
    .filter((x: any) => x.estado !== 'cancelada' && x.estado !== 'rechazada')
    .map((x: any) => {
      const c: any = por.get(x.curso_id) ?? {};
      const fechas = Array.isArray(c.fechas) ? c.fechas.map((f: any) => String(f?.fecha ?? f ?? '')).filter(Boolean).sort() : [];
      return {
        id: x.curso_id,
        nombre: c.nombre ?? 'Curso',
        estado: x.estado,
        resultado: x.resultado ?? null,
        equipo: x.equipo_final ?? null,
        desde: fechas[0] ?? null,
        hasta: fechas[fechas.length - 1] ?? null,
        terminado: x.resultado != null || (fechas.length > 0 && fechas[fechas.length - 1].substring(0, 10) < new Date().toISOString().substring(0, 10)),
      };
    });
  return { exito: true, cursos: lista };
}
