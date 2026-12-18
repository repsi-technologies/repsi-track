-- RLS helper functions should not be callable as /rest/v1/rpc endpoints.
-- Move them to a schema PostgREST does not expose. Policies reference
-- functions by OID, so they keep working after the move.
create schema if not exists private;
revoke all on schema private from public, anon;
grant usage on schema private to authenticated;

alter function public.is_group_member(uuid) set schema private;
alter function public.shares_active_group_with(uuid) set schema private;

-- Bodies are stored as text and use fully qualified names; update callers.
create or replace function public.group_member_profiles(p_group_id uuid)
returns table (user_id uuid, display_name text, avatar_path text, role text,
               status text, last_seen_at timestamptz)
language sql stable security definer set search_path = '' as $$
  select m.user_id, p.display_name, p.avatar_path, m.role, m.status, m.last_seen_at
  from public.group_members m join public.profiles p on p.id = m.user_id
  where m.group_id = p_group_id and private.is_group_member(p_group_id)
  order by m.joined_at;
$$;
