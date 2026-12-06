// Pedido de plan de pago (Victor, 2026-12-06). Quien debe pagar y marca
// Asistiré puede pedir un plan además de una excepción: dice cuánto puede
// pagar y cada cuánto. Le llega a Pivots, que arman el plan en Finanzas.
// Plan de pago: pagar varios meses o clases juntos con un precio propio.
// Excepción de cuota: no pagar o pagar menos cada mes.

import type { DepsSocial } from './social.ts';

export const ACCIONES_PLAN = new Set(['pedirPlanPago', 'pedidosPlanPago', 'cerrarPedidoPlan']);

export async function accionPlan(action: string, params: Record<string, any>, deps: DepsSocial): Promise<Record<string, any>> {
  switch (action) {
    case 'pedirPlanPago': return await pedirPlanPago(params, deps);
    case 'pedidosPlanPago': return await pedidosPlanPago(params, deps);
    case 'cerrarPedidoPlan': return await cerrarPedidoPlan(params, deps);
  }
  return { exito: false, error: 'Acción desconocida: ' + action };
}

async function pedirPlanPago(params: Record<string, any>, deps: DepsSocial): Promise<Record<string, any>> {
  const db = deps.db;
  const username = params.token ? await deps.validarToken(String(params.token)) : null;
  if (!username) return { exito: false, error: 'Inicia sesión para pedir un plan.' };
  const monto = Number(params.monto ?? 0);
  const meses = Math.round(Number(params.meses ?? 0));
  const nota = String(params.nota ?? '').trim().substring(0, 400);
  if (!(monto > 0) || meses < 1 || meses > 12) return { exito: false, error: 'Escribe cuánto puedes pagar y por cuántos meses.' };
  const { data: abierto } = await db.from('pedidos_plan_pago').select('id').eq('username', username).eq('estado', 'pendiente').limit(1);
  if ((abierto ?? []).length) return { exito: false, error: 'Ya tienes un pedido de plan esperando respuesta.' };
  const { data: yo } = await db.from('equipo').select('nombre_derby').eq('username', username).maybeSingle();
  const nombre = String(yo?.nombre_derby ?? username);
  const { error } = await db.from('pedidos_plan_pago').insert({ username, nombre, monto, meses, nota });
  if (error) return { exito: false, error: 'No se pudo enviar: ' + error.message };
  if (deps.push && deps.pivots) {
    try {
      const pivots = await deps.pivots();
      let destino = pivots;
      if (deps.areasDe) {
        const conFinanzas = [];
        for (const p of pivots) if ((await deps.areasDe(p.email)).includes('finanzas')) conFinanzas.push(p);
        if (conFinanzas.length) destino = conFinanzas;
      }
      const ids = destino.map((p) => p.username).filter((u) => u && u !== username);
      if (ids.length) {
        await deps.push({
          tipo: 'avisos_admin',
          include_external_user_ids: ids,
          headings: { es: 'Piden un plan de pago' },
          contents: { es: `${nombre} puede pagar ${monto} por ${meses} ${meses === 1 ? 'mes' : 'meses'}. Arma su plan en Finanzas.` },
          data: { pantalla: 'planes' },
        });
      }
    } catch { /* el aviso no frena el pedido */ }
  }
  return { exito: true, mensaje: 'Listo. Pivots revisan tu pedido y te arman un plan.' };
}

async function pedidosPlanPago(params: Record<string, any>, deps: DepsSocial): Promise<Record<string, any>> {
  const admin = params.adminToken ? await deps.validarAdminToken(String(params.adminToken)) : null;
  if (!admin) return { exito: false, error: 'No autorizado.' };
  const { data, error } = await deps.db.from('pedidos_plan_pago').select('id, username, nombre, monto, meses, nota, creado')
    .eq('estado', 'pendiente').order('creado', { ascending: true });
  if (error) return { exito: false, error: error.message };
  return { exito: true, pedidos: data ?? [] };
}

async function cerrarPedidoPlan(params: Record<string, any>, deps: DepsSocial): Promise<Record<string, any>> {
  const admin = params.adminToken ? await deps.validarAdminToken(String(params.adminToken)) : null;
  if (!admin) return { exito: false, error: 'No autorizado.' };
  const { data: p } = await deps.db.from('pedidos_plan_pago').select('username').eq('id', params.id).maybeSingle();
  const { error } = await deps.db.from('pedidos_plan_pago').update({ estado: 'listo', cerrado: new Date().toISOString() }).eq('id', params.id);
  if (error) return { exito: false, error: error.message };
  if (p?.username && deps.push && params.avisar !== false) {
    try {
      await deps.push({
        tipo: 'pagos',
        include_external_user_ids: [p.username],
        headings: { es: 'Tu plan de pago está listo' },
        contents: { es: 'Ya puedes verlo al reservar tus clases o tu mes.' },
      });
    } catch { /* sin aviso */ }
  }
  return { exito: true };
}
