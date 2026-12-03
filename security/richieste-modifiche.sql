-- =====================================================================
-- MONITORING — Richieste modifiche (pagina "Richieste")
-- Lo staff @in3pida.it scrive le richieste di modifica al plugin;
-- Claude (dalla chat di Mario) risponde e aggiorna lo stato con la service key.
-- Esegui nel SQL Editor del progetto yyauvoqjdzrbmebeafit.
-- =====================================================================
begin;

create table if not exists public.mon_richieste (
  id           bigint generated always as identity primary key,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  autore_email text not null default (auth.jwt()->>'email'),
  autore_nome  text,
  titolo       text not null,
  stato        text not null default 'nuova'
               check (stato in ('nuova','in_corso','domanda','fatta','annullata')),
  versione     text
);

create table if not exists public.mon_richieste_msg (
  id           bigint generated always as identity primary key,
  richiesta_id bigint not null references public.mon_richieste(id) on delete cascade,
  created_at   timestamptz not null default now(),
  autore       text not null,   -- email dello staff, oppure 'claude'
  autore_nome  text,
  testo        text not null
);
create index if not exists mon_richieste_msg_rid on public.mon_richieste_msg(richiesta_id, created_at);

alter table public.mon_richieste     enable row level security;
alter table public.mon_richieste_msg enable row level security;

revoke all on public.mon_richieste, public.mon_richieste_msg from anon;
grant select, insert on public.mon_richieste, public.mon_richieste_msg to authenticated;

drop policy if exists ric_sel on public.mon_richieste;
drop policy if exists ric_ins on public.mon_richieste;
drop policy if exists msg_sel on public.mon_richieste_msg;
drop policy if exists msg_ins on public.mon_richieste_msg;

-- Lettura: solo staff
create policy ric_sel on public.mon_richieste for select to authenticated
  using ((auth.jwt()->>'email') like '%@in3pida.it');
create policy msg_sel on public.mon_richieste_msg for select to authenticated
  using ((auth.jwt()->>'email') like '%@in3pida.it');

-- Scrittura: solo staff, e solo a proprio nome (nessuno può firmarsi 'claude')
create policy ric_ins on public.mon_richieste for insert to authenticated
  with check ((auth.jwt()->>'email') like '%@in3pida.it'
              and autore_email = (auth.jwt()->>'email')
              and stato = 'nuova');
create policy msg_ins on public.mon_richieste_msg for insert to authenticated
  with check ((auth.jwt()->>'email') like '%@in3pida.it'
              and autore = (auth.jwt()->>'email'));

-- Un messaggio nuovo aggiorna updated_at della richiesta (per l'ordinamento)
create or replace function public.mon_richieste_touch() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  update public.mon_richieste set updated_at = now() where id = new.richiesta_id;
  return new;
end $$;
drop trigger if exists mon_richieste_msg_touch on public.mon_richieste_msg;
create trigger mon_richieste_msg_touch after insert on public.mon_richieste_msg
  for each row execute function public.mon_richieste_touch();

commit;
