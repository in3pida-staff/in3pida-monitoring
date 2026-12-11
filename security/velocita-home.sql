-- =====================================================================
-- MONITORING — Velocità della home
-- Prima il browser scaricava ~12.000 righe di richieste (30 giorni) e ~1.600 righe di traffico
-- in 15 chiamate. Ora il database le riassume e risponde con una sola chiamata per tipo:
--   mon_submit_30g()  → per sito e giorno: numero richieste + ora dell'ultima
--   mon_traffico_ultimo() → per sito: l'ultimo conteggio visite del form
-- security invoker: valgono le stesse regole di lettura di mon_events (solo staff).
-- =====================================================================
create or replace function public.mon_submit_30g()
returns json language sql stable security invoker set search_path = public as $$
  select coalesce(json_agg(json_build_array(site_id, giorno, n, ultimo)), '[]'::json) from (
    select site_id, to_char(created_at at time zone 'UTC', 'YYYY-MM-DD') as giorno, count(*) as n, max(created_at) as ultimo
      from public.mon_events
     where event_type = 'form_submitted' and created_at >= now() - interval '30 days'
     group by 1, 2
  ) t;
$$;
create or replace function public.mon_traffico_ultimo()
returns json language sql stable security invoker set search_path = public as $$
  select coalesce(json_object_agg(site_id, payload), '{}'::json) from (
    select distinct on (site_id) site_id, payload
      from public.mon_events
     where event_type = 'form_traffic' and created_at >= now() - interval '30 hours'
     order by site_id, created_at desc
  ) t;
$$;
revoke all on function public.mon_submit_30g(), public.mon_traffico_ultimo() from public, anon;
grant execute on function public.mon_submit_30g(), public.mon_traffico_ultimo() to authenticated;
