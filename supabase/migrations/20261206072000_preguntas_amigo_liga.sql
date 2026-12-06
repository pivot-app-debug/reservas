-- La API habla con la base como liga_api: la tabla de preguntas anónimas
-- queda aislada por liga como las demás, y el cron de avisos puede validar
-- su secreto con ese rol (Victor, 2026-12-06).
alter table public.social_preguntas_amigo alter column liga_id set default liga_actual();
drop policy if exists liga_aislada on public.social_preguntas_amigo;
create policy liga_aislada on public.social_preguntas_amigo for all to liga_api using (liga_id = liga_actual()) with check (liga_id = liga_actual());
grant select, insert, update, delete on public.social_preguntas_amigo to liga_api;
grant execute on function public.cron_secreto_ok(text) to liga_api;
