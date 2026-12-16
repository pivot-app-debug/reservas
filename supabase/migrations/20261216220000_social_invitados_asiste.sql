-- Asistencia manual de lxs invitadxs (+1) (Victor, 2026-12-16).
-- null = sigue la asistencia de quien lx invitó; true/false = decisión manual.
alter table public.social_invitados add column if not exists asiste boolean;
