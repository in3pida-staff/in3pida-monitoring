-- Totale richieste (form_submitted) per sito in UNA query (sostituisce 116 count paralleli di loadSites)
create or replace function public.mon_totali_richieste()
returns json
language sql
stable
security invoker
set search_path = public
as $$
  select coalesce(json_object_agg(site_id, n), '{}'::json)
  from (
    select site_id, count(*) as n
    from mon_events
    where event_type = 'form_submitted'
    group by site_id
  ) t;
$$;
revoke all on function public.mon_totali_richieste() from public, anon;
grant execute on function public.mon_totali_richieste() to authenticated;
