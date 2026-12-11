-- =====================================================================
-- MONITORING — "Chiedi": archivio delle domande
-- Ognuno può archiviare/ripristinare solo le proprie domande (solo quel campo).
-- Ogni notte le domande con risposta "Sì" più vecchie di 30 giorni si archiviano da sole,
-- una volta sola: se qualcuno le ripristina non tornano in archivio (archiviata_at resta valorizzato).
-- Esegui nel SQL Editor del progetto yyauvoqjdzrbmebeafit.
-- =====================================================================
begin;

alter table public.mon_domande add column if not exists archiviata    boolean not null default false;
alter table public.mon_domande add column if not exists archiviata_at timestamptz;

grant update (archiviata) on public.mon_domande to authenticated;
drop policy if exists dom_upd on public.mon_domande;
create policy dom_upd on public.mon_domande for update to authenticated
  using (((auth.jwt()->>'email') like '%@in3pida.it') and autore_email = (auth.jwt()->>'email'))
  with check (((auth.jwt()->>'email') like '%@in3pida.it') and autore_email = (auth.jwt()->>'email'));

create or replace function public.mon_domande_archivio_ts() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.archiviata and not old.archiviata then new.archiviata_at := now(); end if;
  return new;
end $$;
drop trigger if exists mon_domande_archivio on public.mon_domande;
create trigger mon_domande_archivio before update on public.mon_domande
  for each row execute function public.mon_domande_archivio_ts();

commit;

-- archiviazione automatica ogni notte alle 3:15
select cron.unschedule('mon_domande_auto_archivio') where exists (select 1 from cron.job where jobname = 'mon_domande_auto_archivio');
select cron.schedule('mon_domande_auto_archivio', '15 3 * * *', $$
  update public.mon_domande set archiviata = true
   where esito = 'si' and archiviata = false and archiviata_at is null
     and risposta_at < now() - interval '30 days'
$$);
