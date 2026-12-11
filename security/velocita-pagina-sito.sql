-- Pagina singolo sito: ultimi 20 log per sito senza leggere tutti i log del sito (prima 6-22 s)
create index if not exists idx_log_site_time on public.mon_logs (site_id, created_at desc);
-- Lista siti: ultima richiesta per sito in una query (prima scaricava tutte le righe form_submitted)
create or replace function public.mon_ultima_richiesta()
returns json language sql stable security invoker set search_path = public as $$
  select coalesce(json_object_agg(site_id, ultimo), '{}'::json) from (
    select site_id, max(created_at) as ultimo from public.mon_events
     where event_type = 'form_submitted' group by site_id
  ) t;
$$;
revoke all on function public.mon_ultima_richiesta() from public, anon;
grant execute on function public.mon_ultima_richiesta() to authenticated;
