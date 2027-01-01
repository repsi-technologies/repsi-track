-- Signals within a group (ADR-040): "puncture", "wait for me", "taking a
-- break", "all good". They reach the others in the answer to their ride's own
-- uploads, because those go on with the screen off; the Realtime channel
-- doesn't. Kept for a day, told for ten minutes.

create table public.group_signals (
  id uuid primary key,
  group_id uuid not null references public.cycling_groups on delete cascade,
  user_id uuid not null references public.profiles on delete cascade,
  signal text not null check (signal in ('puncture','wait','break','go')),
  created_at timestamptz not null default now()
);
create index group_signals_group_idx on public.group_signals (group_id, created_at);
create index group_signals_user_idx on public.group_signals (user_id);
alter table public.group_signals enable row level security;
revoke all on public.group_signals from public, anon, authenticated;

-- Safe to repeat: p_id is made on the phone.
create function public.send_group_signal(p_group_id uuid, p_signal text, p_id uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare uid uuid := auth.uid();
begin
  if not private.hit('send_group_signal', 6) then
    raise exception 'rate_limited' using errcode = '53400';
  end if;
  if p_id is null or p_signal is null or p_signal not in ('puncture','wait','break','go') then
    raise exception 'invalid_signal' using errcode = '22023';
  end if;
  if not exists (select 1 from public.group_members m
                   join public.cycling_groups g on g.id = m.group_id and g.status = 'active'
                  where m.group_id = p_group_id and m.user_id = uid and m.status <> 'left') then
    raise exception 'not_a_member' using errcode = '42501';
  end if;
  delete from public.group_signals where group_id = p_group_id and created_at < now() - interval '1 day';
  insert into public.group_signals (id, group_id, user_id, signal)
  values (p_id, p_group_id, uid, p_signal)
  on conflict (id) do nothing;
end $$;
revoke execute on function public.send_group_signal(uuid, text, uuid) from public, anon;
grant execute on function public.send_group_signal(uuid, text, uuid) to authenticated;

-- What this rider should hear now: signals of others in their groups, not
-- from before they joined, and not between riders who blocked each other.
-- A problem here must never fail an upload.
create function private.signals_for(p_uid uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  return coalesce((
    select jsonb_agg(jsonb_build_object('id', x.id, 'signal', x.signal, 'name', x.display_name,
             'ago_s', greatest(0, floor(extract(epoch from now() - x.created_at)))::int) order by x.created_at)
      from (select s.id, s.signal, s.created_at, p.display_name
              from public.group_members me
              join public.cycling_groups g on g.id = me.group_id and g.status = 'active'
              join public.group_signals s on s.group_id = me.group_id and s.user_id <> p_uid
               and s.created_at > now() - interval '10 minutes' and s.created_at >= me.joined_at
              join public.group_members them on them.group_id = s.group_id and them.user_id = s.user_id
               and them.status <> 'left'
              join public.profiles p on p.id = s.user_id
             where me.user_id = p_uid and me.status <> 'left'
               and not exists (select 1 from public.blocks b
                                where (b.blocker_id = p_uid and b.blocked_id = s.user_id)
                                   or (b.blocker_id = s.user_id and b.blocked_id = p_uid))
             order by s.created_at desc limit 10) x), '[]'::jsonb);
exception when others then
  raise warning 'signals_for: %', sqlerrm;
  return '[]'::jsonb;
end $$;
revoke execute on function private.signals_for(uuid) from public, anon, authenticated;

-- sync_ride's answer gets 'signals' while a ride is going on.
do $$
declare
  body text;
  old constant text := '''followed'', followed);';
begin
  select pg_get_functiondef('public.sync_ride(jsonb, jsonb)'::regprocedure) into body;
  if (length(body) - length(replace(body, old, ''))) / length(old) <> 1 then
    raise exception 'sync_ride changed: add its signals by hand';
  end if;
  execute replace(body, old,
    '''followed'', followed,
                            ''signals'', case when new_status in (''recording'',''paused'')
                              then private.signals_for(uid) else ''[]''::jsonb end);');
end $$;
