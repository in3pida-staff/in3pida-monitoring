-- =====================================================================
-- MONITORING — Blindatura accessi, FASE B: scrittura mon_sites sicura
-- Esegui DOPO la Fase A. Poi aggiorna i siti al plugin 2.2.320+.
-- Effetto: i siti aggiornano il proprio stato SOLO tramite la funzione
--          mon_heartbeat (che agisce solo sul proprio site_id). La chiave
--          pubblica NON può più scrivere direttamente su mon_sites, quindi
--          nessuno può modificare/cancellare i dati dei siti.
-- =====================================================================
begin;

create or replace function public.mon_heartbeat(p jsonb)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.mon_sites
    (site_id, api_key, plugin_name, plugin_version, wp_version, php_version,
     theme_active, site_url, site_name, last_heartbeat, has_supabase, has_crm, has_amelia)
  values (
    (p->>'site_id')::uuid,
    p->>'api_key',
    p->>'plugin_name',
    p->>'plugin_version',
    p->>'wp_version',
    p->>'php_version',
    p->>'theme_active',
    p->>'site_url',
    p->>'site_name',
    coalesce((p->>'last_heartbeat')::timestamptz, now()),
    coalesce((p->>'has_supabase')::boolean, false),
    coalesce((p->>'has_crm')::boolean, false),
    coalesce((p->>'has_amelia')::boolean, false)
  )
  on conflict (site_id) do update set
    api_key        = excluded.api_key,
    plugin_name    = excluded.plugin_name,
    plugin_version = excluded.plugin_version,
    wp_version     = excluded.wp_version,
    php_version    = excluded.php_version,
    theme_active   = excluded.theme_active,
    site_url       = excluded.site_url,
    site_name      = excluded.site_name,
    last_heartbeat = excluded.last_heartbeat,
    has_supabase   = excluded.has_supabase,
    has_crm        = excluded.has_crm,
    has_amelia     = excluded.has_amelia
  where mon_sites.api_key = excluded.api_key
     or mon_sites.api_key is null;
end $$;

revoke all on function public.mon_heartbeat(jsonb) from public;
grant execute on function public.mon_heartbeat(jsonb) to anon, authenticated;

-- Toglie la scrittura diretta della chiave pubblica su mon_sites
drop policy if exists anon_ins_sites on public.mon_sites;
drop policy if exists anon_upd_sites on public.mon_sites;

commit;
