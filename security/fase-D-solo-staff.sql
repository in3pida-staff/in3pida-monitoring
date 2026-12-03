-- =====================================================================
-- MONITORING — FASE D: accesso ai dati SOLO allo staff in3pida (@in3pida.it)
-- Anche se un account esterno riuscisse a loggarsi, non vedrebbe/toccherebbe nulla.
-- (Gli account esterni esistenti sono già stati bloccati lato Auth.)
-- Esegui nel SQL Editor.
-- =====================================================================
begin;

drop policy if exists auth_sel_sites    on public.mon_sites;
drop policy if exists auth_upd_sites    on public.mon_sites;
drop policy if exists auth_sel_events   on public.mon_events;
drop policy if exists auth_sel_stats    on public.mon_integration_stats;
drop policy if exists auth_sel_logs     on public.mon_logs;
drop policy if exists auth_all_profiles on public.mon_profiles;

create policy auth_sel_sites on public.mon_sites for select to authenticated
  using ((auth.jwt()->>'email') like '%@in3pida.it');
create policy auth_upd_sites on public.mon_sites for update to authenticated
  using ((auth.jwt()->>'email') like '%@in3pida.it') with check ((auth.jwt()->>'email') like '%@in3pida.it');
create policy auth_sel_events on public.mon_events for select to authenticated
  using ((auth.jwt()->>'email') like '%@in3pida.it');
create policy auth_sel_stats on public.mon_integration_stats for select to authenticated
  using ((auth.jwt()->>'email') like '%@in3pida.it');
create policy auth_sel_logs on public.mon_logs for select to authenticated
  using ((auth.jwt()->>'email') like '%@in3pida.it');
create policy auth_all_profiles on public.mon_profiles for all to authenticated
  using ((auth.jwt()->>'email') like '%@in3pida.it') with check ((auth.jwt()->>'email') like '%@in3pida.it');

commit;
