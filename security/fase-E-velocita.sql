-- =====================================================================
-- MONITORING — FASE E: velocità. Stessa sicurezza della fase D (solo @in3pida.it),
-- ma il controllo email è calcolato UNA volta per query invece che riga per riga.
-- Esegui nel SQL Editor di Supabase (progetto monitoring yyauvoqjdzrbmebeafit).
-- =====================================================================
begin;

drop policy if exists auth_sel_sites  on public.mon_sites;
drop policy if exists auth_upd_sites  on public.mon_sites;
drop policy if exists auth_sel_events on public.mon_events;
drop policy if exists auth_sel_stats  on public.mon_integration_stats;
drop policy if exists auth_sel_logs   on public.mon_logs;

create policy auth_sel_sites on public.mon_sites for select to authenticated
  using ((select auth.jwt()->>'email') like '%@in3pida.it');
create policy auth_upd_sites on public.mon_sites for update to authenticated
  using ((select auth.jwt()->>'email') like '%@in3pida.it') with check ((select auth.jwt()->>'email') like '%@in3pida.it');
create policy auth_sel_events on public.mon_events for select to authenticated
  using ((select auth.jwt()->>'email') like '%@in3pida.it');
create policy auth_sel_stats on public.mon_integration_stats for select to authenticated
  using ((select auth.jwt()->>'email') like '%@in3pida.it');
create policy auth_sel_logs on public.mon_logs for select to authenticated
  using ((select auth.jwt()->>'email') like '%@in3pida.it');

create index if not exists idx_ev_type_site_time on public.mon_events (event_type, site_id, created_at desc);
create index if not exists idx_is_site_time      on public.mon_integration_stats (site_id, created_at desc);
create index if not exists idx_is_status_time    on public.mon_integration_stats (status, created_at desc);

-- Elenchi form vecchi: il monitoring usa solo l'ultimo per sito.
delete from public.mon_events e
 where e.event_type = 'forms_snapshot'
   and e.id not in (
     select distinct on (site_id) id from public.mon_events
      where event_type = 'forms_snapshot'
      order by site_id, created_at desc);

commit;

analyze public.mon_events;
analyze public.mon_integration_stats;
