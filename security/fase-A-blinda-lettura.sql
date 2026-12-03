-- =====================================================================
-- MONITORING — Blindatura accessi, FASE A: chiude la LETTURA pubblica
-- Progetto: yyauvoqjdzrbmebeafit (Dashboard Monitoring)
-- Esegui TUTTO in una volta: Supabase → SQL Editor → New query → incolla → Run
-- Effetto: con la chiave pubblica non si legge/cancella più nulla.
--          I siti (plugin) continuano a inviare la telemetria; la dashboard,
--          fatto il login, legge tutto come utente autenticato.
-- =====================================================================
begin;

-- 1) Attiva RLS e azzera le policy esistenti su tutte le tabelle mon_*
do $$
declare t text;
declare d text;
begin
  foreach t in array array['mon_sites','mon_events','mon_integration_stats','mon_logs','mon_profiles']
  loop
    execute format('alter table public.%I enable row level security;', t);
    for d in select policyname from pg_policies where schemaname='public' and tablename=t
    loop
      execute format('drop policy if exists %I on public.%I;', d, t);
    end loop;
  end loop;
end $$;

-- 2) UTENTE AUTENTICATO (dashboard dopo login): lettura piena + gestione minima
create policy auth_sel_sites    on public.mon_sites             for select to authenticated using (true);
create policy auth_upd_sites    on public.mon_sites             for update to authenticated using (true) with check (true);
create policy auth_sel_events   on public.mon_events            for select to authenticated using (true);
create policy auth_sel_stats    on public.mon_integration_stats for select to authenticated using (true);
create policy auth_sel_logs     on public.mon_logs              for select to authenticated using (true);
create policy auth_all_profiles on public.mon_profiles          for all    to authenticated using (true) with check (true);

-- 3) CHIAVE PUBBLICA (anon = solo telemetria dei siti): SOLO scrittura telemetria.
--    Niente SELECT (nessuno legge i dati con la chiave pubblica), niente DELETE.
create policy anon_ins_sites  on public.mon_sites             for insert to anon with check (true);
create policy anon_upd_sites  on public.mon_sites             for update to anon using (true) with check (true);
create policy anon_ins_events on public.mon_events            for insert to anon with check (true);
create policy anon_ins_stats  on public.mon_integration_stats for insert to anon with check (true);
create policy anon_ins_logs   on public.mon_logs              for insert to anon with check (true);

commit;

-- =====================================================================
-- ROLLBACK (solo se qualcosa non funziona: riapre la lettura anon com'era)
-- begin;
-- create policy anon_sel_sites  on public.mon_sites             for select to anon using (true);
-- create policy anon_sel_events on public.mon_events            for select to anon using (true);
-- create policy anon_sel_stats  on public.mon_integration_stats for select to anon using (true);
-- create policy anon_sel_logs   on public.mon_logs              for select to anon using (true);
-- commit;
-- =====================================================================
