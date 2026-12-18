-- Tipos de plato en la comida de eventos sociales (Victor, 17-12-2026):
-- entradas y snacks y postres se calculan como la mitad del plato principal.
alter table public.social_comida_categorias add column if not exists tipo_plato text check (tipo_plato is null or tipo_plato in ('entrada','principal','acompanamiento','postre'));
