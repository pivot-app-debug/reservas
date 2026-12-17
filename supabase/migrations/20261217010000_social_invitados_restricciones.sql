-- Restricciones alimentarias de lxs invitadxs (+1), escritas desde su enlace
-- (Victor, 2026-12-17). Vacío o null = sin restricciones.
alter table public.social_invitados add column if not exists restricciones text;
