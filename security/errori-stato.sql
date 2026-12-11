-- =====================================================================
-- MONITORING — Errori: "Sistemato" e "Archivia"
-- sistemato  = nasconde gli errori del sito avvenuti fino a fino_a (un errore nuovo ricompare)
-- archiviato = nasconde per sempre quel tipo di errore del sito (chiave = integrazione|messaggio, o 'silenzio')
-- Ripristina = attivo false. Vale per tutto lo staff.
-- Esegui nel SQL Editor del progetto yyauvoqjdzrbmebeafit.
-- =====================================================================
begin;

create table if not exists public.mon_errori_stato (
  id           bigint generated always as identity primary key,
  created_at   timestamptz not null default now(),
  site_id      text not null,
  tipo         text not null check (tipo in ('sistemato', 'archiviato')),
  chiave       text,
  fino_a       timestamptz not null default now(),
  autore_email text not null default (auth.jwt()->>'email'),
  autore_nome  text,
  attivo       boolean not null default true
);
create index if not exists mon_errori_stato_site on public.mon_errori_stato(site_id) where attivo;

alter table public.mon_errori_stato enable row level security;
revoke all on public.mon_errori_stato from anon, authenticated;
grant select on public.mon_errori_stato to authenticated;
grant insert (site_id, tipo, chiave, autore_email, autore_nome) on public.mon_errori_stato to authenticated;
grant update (attivo) on public.mon_errori_stato to authenticated;

drop policy if exists err_sel on public.mon_errori_stato;
drop policy if exists err_ins on public.mon_errori_stato;
drop policy if exists err_upd on public.mon_errori_stato;
create policy err_sel on public.mon_errori_stato for select to authenticated
  using ((auth.jwt()->>'email') like '%@in3pida.it');
create policy err_ins on public.mon_errori_stato for insert to authenticated
  with check ((auth.jwt()->>'email') like '%@in3pida.it' and autore_email = (auth.jwt()->>'email'));
create policy err_upd on public.mon_errori_stato for update to authenticated
  using ((auth.jwt()->>'email') like '%@in3pida.it')
  with check ((auth.jwt()->>'email') like '%@in3pida.it');

commit;
