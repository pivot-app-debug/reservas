-- Tus ingresos (Victor, 18-12-2026): el equipo técnico pide que se le pague lo
-- que se le debe; un Pivot de Finanzas lo paga (elige la cuenta) o lo rechaza;
-- la persona confirma si le llegó (7 días; si no responde, queda confirmado y
-- recién ahí se descuenta de la cuenta). Estados: pendiente, pagado,
-- confirmado, no_llego, rechazado.
create table if not exists pagos_coach_solicitudes (
  id uuid primary key default gen_random_uuid(),
  liga_id uuid not null default coalesce(liga_actual(), '00000000-0000-4000-8000-00000000c0de'::uuid),
  username text not null,
  monto numeric not null,
  estado text not null default 'pendiente',
  notas jsonb not null default '[]'::jsonb,
  cuenta_id text,
  pagado_por text,
  pagado_en timestamptz,
  resuelto_en timestamptz,
  ultimo_aviso timestamptz,
  creado_en timestamptz not null default now()
);
alter table pagos_coach_solicitudes enable row level security;
create policy liga_aislada on pagos_coach_solicitudes for all to liga_api using (liga_id = liga_actual()) with check (liga_id = liga_actual());
