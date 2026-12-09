-- =====================================================================
-- MONITORING — in3pida AI: approvazione + blindatura ruoli
-- 1) Ruoli: nessuno può più cambiarsi il ruolo da solo (prima ogni account
--    @in3pida.it poteva farsi Admin). Il ruolo lo cambia solo un Admin.
-- 2) Approvazione: ogni conversazione nuova va approvata una volta da un Admin
--    (pulsante nel monitoring o link nell'email, che richiede comunque il login Admin).
--    Dopo l'approvazione i messaggi della stessa conversazione partono da soli.
--    Se una conversazione archiviata riceve un messaggio nuovo, torna da approvare.
-- Esegui nel SQL Editor del progetto yyauvoqjdzrbmebeafit.
-- =====================================================================
begin;

-- ── 1. RUOLI ─────────────────────────────────────────────────────────
create or replace function public.is_mon_admin_role()
returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select role = 'admin' from public.mon_profiles where id = auth.uid()), false);
$$;

drop policy if exists auth_all_profiles          on public.mon_profiles;
drop policy if exists mon_profiles_select_own    on public.mon_profiles;
drop policy if exists mon_profiles_admin_select  on public.mon_profiles;
drop policy if exists mon_profiles_update_own    on public.mon_profiles;
drop policy if exists mon_profiles_admin_all     on public.mon_profiles;
drop policy if exists prof_sel on public.mon_profiles;
drop policy if exists prof_upd on public.mon_profiles;
drop policy if exists prof_del on public.mon_profiles;

-- lettura: tutto lo staff (serve per nomi e foto)
create policy prof_sel on public.mon_profiles for select to authenticated
  using ((auth.jwt()->>'email') like '%@in3pida.it');
-- modifica: il proprio profilo, oppure un Admin su tutti
create policy prof_upd on public.mon_profiles for update to authenticated
  using (((auth.jwt()->>'email') like '%@in3pida.it') and (id = auth.uid() or public.is_mon_admin_role()))
  with check (((auth.jwt()->>'email') like '%@in3pida.it') and (id = auth.uid() or public.is_mon_admin_role()));
-- cancellazione: solo Admin
create policy prof_del on public.mon_profiles for delete to authenticated
  using (public.is_mon_admin_role());

-- dal browser si possono cambiare solo nome e foto; il ruolo solo con la funzione qui sotto
revoke insert, update on public.mon_profiles from authenticated, anon;
grant update (full_name, avatar_url) on public.mon_profiles to authenticated;

create or replace function public.mon_set_role(p_id uuid, p_role text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.is_mon_admin_role() then raise exception 'non autorizzato'; end if;
  if p_role not in ('admin', 'user', 'sviluppatore') then raise exception 'ruolo non valido'; end if;
  update public.mon_profiles set role = p_role where id = p_id;
end $$;
revoke all on function public.mon_set_role(uuid, text) from public, anon;
grant execute on function public.mon_set_role(uuid, text) to authenticated;

-- ── 2. APPROVAZIONE ──────────────────────────────────────────────────
alter table public.mon_richieste add column if not exists approvata     boolean not null default false;
alter table public.mon_richieste add column if not exists approvata_at  timestamptz;
alter table public.mon_richieste add column if not exists notificata_at timestamptz;

-- chi scrive può impostare solo autore e titolo; stato/approvazione li decide il server
revoke insert on public.mon_richieste from authenticated;
grant insert (autore_email, autore_nome, titolo) on public.mon_richieste to authenticated;

create or replace function public.mon_richiesta_decidi(p_id bigint, p_approva boolean)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.is_mon_admin_role() then raise exception 'non autorizzato'; end if;
  if p_approva then
    update public.mon_richieste set approvata = true, approvata_at = now() where id = p_id and stato <> 'annullata';
  else
    update public.mon_richieste set stato = 'annullata', approvata = false where id = p_id;
  end if;
end $$;
revoke all on function public.mon_richiesta_decidi(bigint, boolean) from public, anon;
grant execute on function public.mon_richiesta_decidi(bigint, boolean) to authenticated;

-- messaggio nuovo: aggiorna la conversazione; se era archiviata torna attiva e da approvare
create or replace function public.mon_richieste_touch() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  update public.mon_richieste
     set updated_at    = now(),
         approvata     = case when archiviata and new.autore <> 'claude' then false else approvata end,
         notificata_at = case when archiviata and new.autore <> 'claude' then null  else notificata_at end,
         archiviata    = false
   where id = new.richiesta_id;
  return new;
end $$;

commit;
