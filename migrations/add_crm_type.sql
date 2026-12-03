-- Aggiunge crm_type a mon_sites e aggiorna mon_heartbeat
begin;

alter table public.mon_sites
  add column if not exists crm_type text default '';

create or replace function public.mon_heartbeat(p jsonb)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.mon_sites
    (site_id, api_key, plugin_name, plugin_version, wp_version, php_version,
     theme_active, site_url, site_name, last_heartbeat, has_supabase, has_crm, has_amelia, crm_type)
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
    coalesce((p->>'has_amelia')::boolean, false),
    coalesce(p->>'crm_type', '')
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
    has_amelia     = excluded.has_amelia,
    crm_type       = excluded.crm_type;
end $$;

commit;
