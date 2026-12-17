-- Row Level Security, group RPCs and grants (docs/03-database.md → RLS summary)

-- ---------------------------------------------------------------- membership helpers
create or replace function public.is_group_member(p_group_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.group_members
    where group_id = p_group_id and user_id = (select auth.uid()) and status <> 'left');
$$;

create or replace function public.shares_active_group_with(p_user_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1
    from public.group_members me
    join public.group_members them on them.group_id = me.group_id
    join public.cycling_groups g on g.id = me.group_id and g.status = 'active'
    where me.user_id = (select auth.uid()) and me.status <> 'left'
      and them.user_id = p_user_id and them.status <> 'left');
$$;

-- ---------------------------------------------------------------- enable RLS everywhere
alter table public.profiles                    enable row level security;
alter table public.emergency_contacts          enable row level security;
alter table public.devices                     enable row level security;
alter table public.rides                       enable row level security;
alter table public.ride_points                 enable row level security;
alter table public.live_positions              enable row level security;
alter table public.cycling_groups              enable row level security;
alter table public.group_members               enable row level security;
alter table public.discovery_suggestions       enable row level security;
alter table public.discovery_suggestion_riders enable row level security;
alter table public.location_shares             enable row level security;
alter table public.share_access_logs           enable row level security;
alter table public.sos_events                  enable row level security;
alter table public.blocks                      enable row level security;
alter table public.reports                     enable row level security;

-- anon never touches app tables (public share page goes through an Edge Function)
revoke all on all tables in schema public from anon;
revoke all on all sequences in schema public from anon;
alter default privileges in schema public revoke all on tables from anon;
alter default privileges in schema public revoke all on sequences from anon;

-- ---------------------------------------------------------------- policies
-- profiles: full row only for yourself; co-members use group_member_profiles()
create policy profiles_select_self on public.profiles for select to authenticated
  using (id = (select auth.uid()));
create policy profiles_update_self on public.profiles for update to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));

create policy emergency_contacts_all_self on public.emergency_contacts for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

create policy devices_all_self on public.devices for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

create policy rides_all_self on public.rides for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-- points: read own; writes only through the sync-points Edge Function (service role)
create policy ride_points_select_self on public.ride_points for select to authenticated
  using (user_id = (select auth.uid()));

create policy live_positions_select on public.live_positions for select to authenticated
  using (user_id = (select auth.uid()) or public.shares_active_group_with(user_id));

create policy cycling_groups_select_member on public.cycling_groups for select to authenticated
  using (public.is_group_member(id));
create policy cycling_groups_update_leader on public.cycling_groups for update to authenticated
  using (leader_id = (select auth.uid())) with check (leader_id = (select auth.uid()));

create policy group_members_select on public.group_members for select to authenticated
  using (public.is_group_member(group_id));

create policy discovery_riders_select_self on public.discovery_suggestion_riders for select to authenticated
  using (user_id = (select auth.uid()));
create policy discovery_suggestions_select on public.discovery_suggestions for select to authenticated
  using (exists (select 1 from public.discovery_suggestion_riders r
                 where r.suggestion_id = id and r.user_id = (select auth.uid())));

create policy location_shares_all_self on public.location_shares for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

create policy share_access_logs_select_owner on public.share_access_logs for select to authenticated
  using (exists (select 1 from public.location_shares s
                 where s.id = share_id and s.user_id = (select auth.uid())));

create policy sos_events_select_self on public.sos_events for select to authenticated
  using (user_id = (select auth.uid()));

create policy blocks_all_self on public.blocks for all to authenticated
  using (blocker_id = (select auth.uid())) with check (blocker_id = (select auth.uid()));

create policy reports_select_self on public.reports for select to authenticated
  using (reporter_id = (select auth.uid()));
create policy reports_insert_self on public.reports for insert to authenticated
  with check (reporter_id = (select auth.uid()));

-- ---------------------------------------------------------------- group RPCs
create or replace function public.new_invite_code()
returns text language plpgsql volatile set search_path = '' as $$
declare
  alphabet constant text := '0123456789ABCDEFGHJKMNPQRSTVWXYZ'; -- Crockford base32
  bytes bytea;
  code text;
begin
  loop
    bytes := extensions.gen_random_bytes(8);
    code := '';
    for i in 0..7 loop
      code := code || substr(alphabet, (get_byte(bytes, i) % 32) + 1, 1);
    end loop;
    exit when not exists (select 1 from public.cycling_groups where invite_code = code);
  end loop;
  return code;
end $$;

create or replace function public.create_group(p_name text, p_ride_id uuid default null)
returns table (group_id uuid, invite_code text)
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := (select auth.uid());
  gid uuid;
  code text;
begin
  if uid is null then raise exception 'not authenticated' using errcode = '42501'; end if;
  if p_ride_id is not null and not exists
     (select 1 from public.rides where id = p_ride_id and user_id = uid) then
    raise exception 'ride not found' using errcode = 'P0002';
  end if;
  code := public.new_invite_code();
  insert into public.cycling_groups (name, invite_code, leader_id, origin, created_by)
  values (trim(p_name), code, uid, 'manual', uid)
  returning id into gid;
  insert into public.group_members (group_id, user_id, ride_id, role)
  values (gid, uid, p_ride_id, 'leader');
  return query select gid, code;
end $$;

create or replace function public.join_group(p_invite_code text, p_ride_id uuid default null)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := (select auth.uid());
  gid uuid;
begin
  if uid is null then raise exception 'not authenticated' using errcode = '42501'; end if;
  select id into gid from public.cycling_groups
   where invite_code = upper(trim(p_invite_code)) and status = 'active';
  if gid is null then raise exception 'group not found' using errcode = 'P0002'; end if;
  if exists (select 1 from public.group_members m join public.blocks b
               on (b.blocker_id = m.user_id and b.blocked_id = uid)
               or (b.blocker_id = uid and b.blocked_id = m.user_id)
             where m.group_id = gid and m.status <> 'left') then
    raise exception 'group not found' using errcode = 'P0002'; -- don't reveal blocks
  end if;
  if p_ride_id is not null and not exists
     (select 1 from public.rides where id = p_ride_id and user_id = uid) then
    raise exception 'ride not found' using errcode = 'P0002';
  end if;
  insert into public.group_members (group_id, user_id, ride_id)
  values (gid, uid, p_ride_id)
  on conflict (group_id, user_id) do update
    set status = 'active', left_at = null, last_seen_at = now(),
        ride_id = coalesce(excluded.ride_id, public.group_members.ride_id);
  return gid;
end $$;

create or replace function public.leave_group(p_group_id uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := (select auth.uid());
  next_leader uuid;
begin
  update public.group_members set status = 'left', left_at = now(), role = 'member'
   where group_id = p_group_id and user_id = uid and status <> 'left';
  if not found then return; end if;

  if exists (select 1 from public.cycling_groups where id = p_group_id and leader_id = uid) then
    select user_id into next_leader from public.group_members
     where group_id = p_group_id and status <> 'left'
     order by joined_at limit 1;
    if next_leader is null then
      update public.cycling_groups set status = 'closed', closed_at = now() where id = p_group_id;
    else
      update public.cycling_groups set leader_id = next_leader where id = p_group_id;
      update public.group_members set role = 'leader'
       where group_id = p_group_id and user_id = next_leader;
    end if;
  elsif not exists (select 1 from public.group_members
                     where group_id = p_group_id and status <> 'left') then
    update public.cycling_groups set status = 'closed', closed_at = now() where id = p_group_id;
  end if;
end $$;

-- Co-member directory without exposing private profile fields (weight, settings).
create or replace function public.group_member_profiles(p_group_id uuid)
returns table (user_id uuid, display_name text, avatar_path text, role text,
               status text, last_seen_at timestamptz)
language sql stable security definer set search_path = '' as $$
  select m.user_id, p.display_name, p.avatar_path, m.role, m.status, m.last_seen_at
  from public.group_members m join public.profiles p on p.id = m.user_id
  where m.group_id = p_group_id and public.is_group_member(p_group_id)
  order by m.joined_at;
$$;

-- ---------------------------------------------------------------- function grants
revoke execute on all functions in schema public from public, anon;
alter default privileges in schema public revoke execute on functions from public, anon;
revoke execute on function public.handle_new_user() from authenticated;
revoke execute on function public.set_updated_at() from authenticated;
revoke execute on function public.limit_emergency_contacts() from authenticated;
revoke execute on function public.new_invite_code() from authenticated;
grant execute on function public.create_group(text, uuid) to authenticated;
grant execute on function public.join_group(text, uuid) to authenticated;
grant execute on function public.leave_group(uuid) to authenticated;
grant execute on function public.group_member_profiles(uuid) to authenticated;
grant execute on function public.is_group_member(uuid) to authenticated;
grant execute on function public.shares_active_group_with(uuid) to authenticated;
