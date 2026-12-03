-- mon_heartbeats non aveva RLS (tabella legacy, non più usata dal plugin dal 2.2.320).
-- Rimuove tutte le policy esistenti, abilita RLS, solo authenticated può leggere.
alter table public.mon_heartbeats enable row level security;

do $$
declare p text;
begin
  for p in select policyname from pg_policies where schemaname='public' and tablename='mon_heartbeats'
  loop
    execute format('drop policy if exists %I on public.mon_heartbeats', p);
  end loop;
end$$;

create policy auth_sel_heartbeats on public.mon_heartbeats
    for select to authenticated using (true);
