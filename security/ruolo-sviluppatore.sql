-- =====================================================================
-- MONITORING — Ruolo "sviluppatore"
-- Stessi permessi di un utente normale + accesso alla pagina in3pida AI.
-- La pagina in3pida AI (tabelle mon_richieste*) è riservata ad admin e sviluppatori.
-- Esegui nel SQL Editor del progetto yyauvoqjdzrbmebeafit.
-- =====================================================================
begin;

alter table public.mon_profiles drop constraint if exists mon_profiles_role_check;
alter table public.mon_profiles add constraint mon_profiles_role_check
  check (role in ('admin', 'user', 'sviluppatore'));

create or replace function public.is_mon_dev()
returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select role in ('admin', 'sviluppatore') from public.mon_profiles where id = auth.uid()), false);
$$;

drop policy if exists ric_sel on public.mon_richieste;
drop policy if exists ric_ins on public.mon_richieste;
drop policy if exists ric_upd on public.mon_richieste;
drop policy if exists msg_sel on public.mon_richieste_msg;
drop policy if exists msg_ins on public.mon_richieste_msg;

create policy ric_sel on public.mon_richieste for select to authenticated
  using (public.is_mon_dev());
create policy ric_upd on public.mon_richieste for update to authenticated
  using (public.is_mon_dev()) with check (public.is_mon_dev());
create policy ric_ins on public.mon_richieste for insert to authenticated
  with check (public.is_mon_dev()
              and autore_email = (auth.jwt()->>'email')
              and stato = 'nuova');
create policy msg_sel on public.mon_richieste_msg for select to authenticated
  using (public.is_mon_dev());
create policy msg_ins on public.mon_richieste_msg for insert to authenticated
  with check (public.is_mon_dev()
              and autore = (auth.jwt()->>'email'));

commit;
