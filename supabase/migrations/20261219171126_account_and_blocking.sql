-- Delete an account, block and report a rider (docs/03, ADR-023).
-- Google Play requires all three before the app can be listed.

-- ------------------------------------------------------------ deleting
-- A group used to hold on to the rider who made it, so deleting that rider
-- failed. Who made a group is only history; who leads it is handed over below.
alter table public.cycling_groups
  alter column created_by drop not null,
  drop constraint cycling_groups_created_by_fkey,
  add constraint cycling_groups_created_by_fkey
    foreign key (created_by) references public.profiles on delete set null;

-- Runs however the account goes: from the app, or by hand in the dashboard.
create function private.leave_before_delete()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  g record;
  next_leader uuid;
begin
  for g in select id, status from public.cycling_groups where leader_id = old.id loop
    select user_id into next_leader from public.group_members
     where group_id = g.id and user_id <> old.id and status <> 'left'
       -- not to someone who is being deleted in the same go
       and exists (select 1 from auth.users u where u.id = user_id)
     order by joined_at limit 1;
    if next_leader is null then
      delete from public.cycling_groups where id = g.id;
    else
      update public.cycling_groups set leader_id = next_leader where id = g.id;
      update public.group_members set role = 'leader'
       where group_id = g.id and user_id = next_leader;
    end if;
  end loop;
  return old;
end $$;
create trigger profiles_leave_groups before delete on public.profiles
  for each row execute function private.leave_before_delete();

-- Everything else follows through "on delete cascade".
create function public.delete_my_account()
returns void language plpgsql security definer set search_path = '' as $$
declare uid uuid := (select auth.uid());
begin
  if uid is null then raise exception 'not authenticated' using errcode = '42501'; end if;
  delete from auth.users where id = uid;
end $$;

-- ------------------------------------------------------------ blocking
-- Members of a group see each other's place, so a block also ends every group
-- the two share: a leader takes the other rider out, anyone else leaves.
-- join_group and auto_join_nearby already refuse to bring them together again.
create function public.block_rider(p_user_id uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := (select auth.uid());
  g record;
begin
  if uid is null then raise exception 'not authenticated' using errcode = '42501'; end if;
  -- Only someone you have been in a group with: no probing for accounts.
  if not exists (select 1 from public.group_members a
                   join public.group_members b on b.group_id = a.group_id
                  where a.user_id = uid and b.user_id = p_user_id and p_user_id <> uid) then
    raise exception 'rider not found' using errcode = 'P0002';
  end if;
  insert into public.blocks (blocker_id, blocked_id) values (uid, p_user_id)
  on conflict do nothing;
  for g in select c.id, c.leader_id from public.cycling_groups c
             join public.group_members a on a.group_id = c.id and a.user_id = uid and a.status <> 'left'
             join public.group_members b on b.group_id = c.id and b.user_id = p_user_id and b.status <> 'left'
            where c.status = 'active' loop
    if g.leader_id = uid then
      update public.group_members set status = 'left', left_at = now(), role = 'member'
       where group_id = g.id and user_id = p_user_id;
    else
      perform public.leave_group(g.id);
    end if;
  end loop;
end $$;

-- Names for the "Blocked riders" list; profiles themselves stay private.
create function public.my_blocks()
returns table (user_id uuid, display_name text)
language sql stable security definer set search_path = '' as $$
  select b.blocked_id, p.display_name
    from public.blocks b join public.profiles p on p.id = b.blocked_id
   where b.blocker_id = (select auth.uid())
   order by b.created_at desc;
$$;

-- ------------------------------------------------------------ reporting
-- Reports are read in the dashboard (docs/09 → Reports). Through a function,
-- so a reporter can't set the status or name someone they never rode with.
drop policy reports_insert_self on public.reports;
create function public.report_rider(
  p_user_id uuid, p_group_id uuid, p_reason text, p_details text default null)
returns void language plpgsql security definer set search_path = '' as $$
declare uid uuid := (select auth.uid());
begin
  if uid is null then raise exception 'not authenticated' using errcode = '42501'; end if;
  if p_user_id = uid or not exists (
       select 1 from public.group_members a
         join public.group_members b on b.group_id = a.group_id
        where a.group_id = p_group_id and a.user_id = uid and b.user_id = p_user_id) then
    raise exception 'rider not found' using errcode = 'P0002';
  end if;
  if (select count(*) from public.reports
       where reporter_id = uid and created_at > now() - interval '1 day') >= 20 then
    raise exception 'rate_limited' using errcode = '53400';
  end if;
  insert into public.reports (reporter_id, reported_id, group_id, reason, details)
  values (uid, p_user_id, p_group_id, p_reason, nullif(trim(p_details), ''));
end $$;

revoke execute on function public.delete_my_account(), public.block_rider(uuid),
  public.my_blocks(), public.report_rider(uuid, uuid, text, text) from public, anon;
grant execute on function public.delete_my_account(), public.block_rider(uuid),
  public.my_blocks(), public.report_rider(uuid, uuid, text, text) to authenticated;
revoke execute on function private.leave_before_delete() from public, anon, authenticated;
