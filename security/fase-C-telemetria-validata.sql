-- =====================================================================
-- MONITORING — FASE C: telemetria (eventi/stat/log) accettata SOLO per siti reali
-- Blocca lo spam di righe finte con la chiave pubblica: un evento è accettato solo
-- se il suo site_id esiste davvero in mon_sites. Il plugin dei siti reali continua a
-- funzionare senza modifiche (invia il proprio site_id, che è registrato).
-- Esegui nel SQL Editor. Nessun aggiornamento plugin necessario.
-- =====================================================================
begin;

create or replace function public.mon_site_exists(sid uuid)
returns boolean language sql security definer stable set search_path = public as $$
  select exists (select 1 from public.mon_sites where site_id = sid);
$$;
revoke all on function public.mon_site_exists(uuid) from public;
grant execute on function public.mon_site_exists(uuid) to anon, authenticated;

drop policy if exists anon_ins_events on public.mon_events;
drop policy if exists anon_ins_stats  on public.mon_integration_stats;
drop policy if exists anon_ins_logs   on public.mon_logs;

create policy anon_ins_events on public.mon_events            for insert to anon with check (public.mon_site_exists(site_id));
create policy anon_ins_stats  on public.mon_integration_stats for insert to anon with check (public.mon_site_exists(site_id));
create policy anon_ins_logs   on public.mon_logs              for insert to anon with check (public.mon_site_exists(site_id));

commit;
