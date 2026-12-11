-- =====================================================================
-- MONITORING — "Chiedi a in3pida AI" (tutto lo staff) + richieste di sviluppo dello staff
-- 1) mon_domande: chiunque @in3pida.it fa una domanda ("si può fare X?").
--    Claude risponde (service key) con esito 'si' (si fa già, ecco come) o 'no' (oggi non si può).
-- 2) Se la risposta è 'no', chi ha chiesto può trasformarla in una richiesta di sviluppo:
--    la crea la funzione mon_domanda_a_sviluppo (origine 'staff'), che finisce in in3pida AI
--    nella sezione "Richieste di sviluppo dello staff" e va approvata come le altre.
-- Esegui nel SQL Editor del progetto yyauvoqjdzrbmebeafit.
-- =====================================================================
begin;

create table if not exists public.mon_domande (
  id           bigint generated always as identity primary key,
  created_at   timestamptz not null default now(),
  autore_email text not null default (auth.jwt()->>'email'),
  autore_nome  text,
  testo        text not null check (length(testo) between 5 and 4000),
  esito        text check (esito in ('si', 'no')),
  risposta     text,
  risposta_at  timestamptz,
  richiesta_id bigint references public.mon_richieste(id) on delete set null
);
create index if not exists mon_domande_autore on public.mon_domande(autore_email, created_at desc);

alter table public.mon_domande enable row level security;
revoke all on public.mon_domande from anon, authenticated;
grant select on public.mon_domande to authenticated;
-- dal browser si scrivono solo autore e testo; risposta/esito li scrive Claude con la service key
grant insert (autore_email, autore_nome, testo) on public.mon_domande to authenticated;

drop policy if exists dom_sel on public.mon_domande;
drop policy if exists dom_ins on public.mon_domande;
-- lettura: le proprie domande; sviluppatori e admin le vedono tutte
create policy dom_sel on public.mon_domande for select to authenticated
  using (((auth.jwt()->>'email') like '%@in3pida.it')
         and (autore_email = (auth.jwt()->>'email') or public.is_mon_dev()));
create policy dom_ins on public.mon_domande for insert to authenticated
  with check (((auth.jwt()->>'email') like '%@in3pida.it')
              and autore_email = (auth.jwt()->>'email'));

-- richieste: da dove arrivano (dev = in3pida AI, staff = da una domanda)
alter table public.mon_richieste add column if not exists origine text not null default 'dev';
alter table public.mon_richieste drop constraint if exists mon_richieste_origine_check;
alter table public.mon_richieste add constraint mon_richieste_origine_check check (origine in ('dev', 'staff'));

-- chi ha chiesto vede lo stato della propria richiesta di sviluppo (solo lettura)
drop policy if exists ric_sel_own on public.mon_richieste;
create policy ric_sel_own on public.mon_richieste for select to authenticated
  using (((auth.jwt()->>'email') like '%@in3pida.it') and autore_email = (auth.jwt()->>'email'));

-- trasforma una domanda con risposta 'no' in richiesta di sviluppo (una sola volta, solo chi l'ha fatta)
create or replace function public.mon_domanda_a_sviluppo(p_id bigint)
returns bigint language plpgsql security definer set search_path = public as $$
declare d public.mon_domande; rid bigint;
begin
  select * into d from public.mon_domande where id = p_id for update;
  if d.id is null or d.autore_email <> (auth.jwt()->>'email') then raise exception 'non autorizzato'; end if;
  if d.esito is distinct from 'no' then raise exception 'la domanda non ha bisogno di una modifica'; end if;
  if d.richiesta_id is not null then return d.richiesta_id; end if;
  insert into public.mon_richieste (autore_email, autore_nome, titolo, origine)
    values (d.autore_email, d.autore_nome, left(split_part(d.testo, E'\n', 1), 120), 'staff')
    returning id into rid;
  insert into public.mon_richieste_msg (richiesta_id, autore, autore_nome, testo)
    values (rid, d.autore_email, d.autore_nome, d.testo || E'\n\n(Risposta di in3pida AI alla domanda: ' || coalesce(d.risposta, '') || ')');
  update public.mon_domande set richiesta_id = rid where id = p_id;
  return rid;
end $$;
revoke all on function public.mon_domanda_a_sviluppo(bigint) from public, anon;
grant execute on function public.mon_domanda_a_sviluppo(bigint) to authenticated;

commit;
