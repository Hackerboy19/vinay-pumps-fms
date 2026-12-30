-- What a plain PostgreSQL server needs before the migrations.
--
-- The migrations were written for Supabase, which brings three roles and an
-- "auth" schema of its own. A plain PostgreSQL server (Amazon Aurora
-- PostgreSQL, a local server, the test database) has neither, so this file
-- provides the same pieces. It is NOT a migration: it is applied before the
-- migrations, only on a server that is not Supabase, and it is safe to apply
-- again at any time.
--
--   roles   anon            a visitor who is not signed in; holds no rights
--           authenticated   a signed-in person; every row rule is written for it
--           service_role    trusted server-side work
--   auth.users              one row per sign-in
--   auth.uid()              the signed-in user's id for the current request
--
-- How a request reaches the database without Supabase's API: the web app
-- opens a transaction and, before anything else, runs
--   set local role authenticated;
--   select set_config('request.jwt.claims', '{"sub":"<user id>"}', true),
--          set_config('request.headers',    '{"x-company-id":"<company id>"}', true);
-- From there the same row rules and functions apply as on Supabase.

create schema if not exists auth;
comment on schema auth is 'plain-postgres platform: provided by supabase/platform/plain_postgres.sql, not by Supabase';

create table if not exists auth.users (
  id         uuid primary key default gen_random_uuid(),
  email      text,
  created_at timestamptz not null default now()
);

-- The signed-in user's id. Reads the same two settings Supabase's own
-- auth.uid() reads, so code and tests behave alike on both.
create or replace function auth.uid() returns uuid
language sql stable as
$$
  select coalesce(
    nullif(current_setting('request.jwt.claim.sub', true), ''),
    nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub'
  )::uuid
$$;

do $$
begin
  if not exists (select from pg_roles where rolname = 'anon') then
    create role anon nologin;
  end if;
  if not exists (select from pg_roles where rolname = 'authenticated') then
    create role authenticated nologin;
  end if;
  if not exists (select from pg_roles where rolname = 'service_role') then
    begin
      create role service_role nologin bypassrls;
    exception when insufficient_privilege then
      -- A managed server may not let its admin user hand out BYPASSRLS.
      -- Trusted work then runs as the owner of the tables, who passes row
      -- rules anyway.
      create role service_role nologin;
    end;
  end if;
end $$;

-- The user that connects must be able to become each role for a request.
do $$
begin
  execute format('grant anon, authenticated, service_role to %I', current_user);
exception when others then
  null;   -- a superuser needs no grant, and may not grant to itself
end $$;

grant usage on schema public to anon, authenticated, service_role;
grant usage on schema auth to anon, authenticated, service_role;
