-- Garmin (ADR-028): FIT imports, and the Garmin Connect link for when
-- Garmin has approved REPSI for its Connect Developer Program.
--
-- Imported points carry source 'file'. The link itself is dormant until
-- the `garmin` Edge Function has keys and GARMIN_ENABLED=true:
--   garmin_links         tokens per rider; no rider can read them, ever
--   garmin_oauth_states  PKCE verifier between "Connect" and Garmin's return
--   garmin_inbox         finished activities Garmin pushed, waiting for the
--                        rider's phone to import them (FIT in garmin-files)
-- Only the Edge Function (service role) writes these. Riders see their own
-- inbox and can mark items imported or skipped.

alter table public.ride_points drop constraint if exists ride_points_source_check;
alter table public.ride_points add constraint ride_points_source_check
  check (source in ('phone','replay','repsi_hw','file'));

-- sync_ride's own list of sources. Points from a file were refused as
-- invalid before; now they are stored.
do $$
declare
  body text;
begin
  select pg_get_functiondef('public.sync_ride(jsonb, jsonb)'::regprocedure) into body;
  if position('src in (''phone'',''replay'',''repsi_hw'')' in body) = 0 then
    raise exception 'sync_ride changed: update its source list by hand';
  end if;
  execute replace(body, 'src in (''phone'',''replay'',''repsi_hw'')',
                        'src in (''phone'',''replay'',''repsi_hw'',''file'')');
end $$;

create table public.garmin_links (
  user_id uuid primary key references public.profiles on delete cascade,
  garmin_user_id text not null unique,
  access_token text not null,
  refresh_token text,
  access_expires_at timestamptz,
  connected_at timestamptz not null default now()
);
alter table public.garmin_links enable row level security;
revoke all on public.garmin_links from public, anon, authenticated;

create table public.garmin_oauth_states (
  state text primary key,
  user_id uuid not null references public.profiles on delete cascade,
  code_verifier text not null,
  created_at timestamptz not null default now()
);
alter table public.garmin_oauth_states enable row level security;
revoke all on public.garmin_oauth_states from public, anon, authenticated;

create table public.garmin_inbox (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles on delete cascade,
  summary_id text not null,
  file_path text not null check (file_path like user_id::text || '/%'),
  start_time timestamptz,
  name text,
  status text not null default 'pending' check (status in ('pending','imported','skipped')),
  created_at timestamptz not null default now(),
  unique (user_id, summary_id)
);
alter table public.garmin_inbox enable row level security;
create policy garmin_inbox_select_self on public.garmin_inbox for select to authenticated
  using (user_id = (select auth.uid()));
create policy garmin_inbox_update_self on public.garmin_inbox for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
revoke all on public.garmin_inbox from public, anon, authenticated;
grant select on public.garmin_inbox to authenticated;
grant update (status) on public.garmin_inbox to authenticated;

insert into storage.buckets (id, name, public, file_size_limit)
values ('garmin-files', 'garmin-files', false, 26214400)
on conflict (id) do nothing;
create policy garmin_files_read_own on storage.objects for select to authenticated
  using (bucket_id = 'garmin-files' and (storage.foldername(name))[1] = (select auth.uid())::text);
