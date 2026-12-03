-- =====================================================================
-- MONITORING — Richieste: archivio
-- Lo staff può archiviare/ripristinare una conversazione (solo quel campo).
-- Un messaggio nuovo in una conversazione archiviata la riporta tra le attive.
-- Esegui nel SQL Editor del progetto yyauvoqjdzrbmebeafit.
-- =====================================================================
begin;

alter table public.mon_richieste add column if not exists archiviata boolean not null default false;

grant update (archiviata) on public.mon_richieste to authenticated;

drop policy if exists ric_upd on public.mon_richieste;
create policy ric_upd on public.mon_richieste for update to authenticated
  using ((auth.jwt()->>'email') like '%@in3pida.it')
  with check ((auth.jwt()->>'email') like '%@in3pida.it');

create or replace function public.mon_richieste_touch() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  update public.mon_richieste set updated_at = now(), archiviata = false where id = new.richiesta_id;
  return new;
end $$;

commit;
