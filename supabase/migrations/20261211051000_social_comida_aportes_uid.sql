-- QA-023 (2026-12-11): un aporte reintentado (sin señal o timeout) no se anota dos veces.
alter table public.social_comida_aportes add column if not exists uid text;
create unique index if not exists social_comida_aportes_uid_unico on public.social_comida_aportes (uid) where uid is not null;
