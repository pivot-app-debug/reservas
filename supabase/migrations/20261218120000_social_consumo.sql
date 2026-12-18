-- ¿Come y bebe en la fiesta? (Victor, 18-12-2026). Sin fila = come y bebe.
-- Las cuentas de comida usan solo a quienes comen y las de bebida solo a
-- quienes beben. Clave: username o 'inv:<id>' para un +1.
create table if not exists social_consumo (
  id_evento text not null,
  clave text not null,
  liga_id uuid not null default coalesce(liga_actual(), '00000000-0000-4000-8000-00000000c0de'::uuid),
  come boolean not null default true,
  bebe boolean not null default true,
  actualizado_en timestamptz not null default now(),
  primary key (id_evento, clave)
);
alter table social_consumo enable row level security;
create policy liga_aislada on social_consumo for all to liga_api using (liga_id = liga_actual()) with check (liga_id = liga_actual());
