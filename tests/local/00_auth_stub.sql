-- Local test set-up. NOT a migration.
--
-- 1. Makes this plain PostgreSQL server look like the platform the migrations
--    expect, using the same file a real plain server (Amazon Aurora) gets.
-- 2. Imitates how the platform hands out rights on new tables, so that the
--    migrations are proved to end in the same place either way. psql variable
--    "platform_grants":
--      none     nothing is granted by default and functions are closed to
--               everyone until granted. This is a plain server such as Aurora,
--               and a Supabase project with automatic exposure switched off.
--      classic  every new table, sequence and function is granted to anon,
--               authenticated and service_role. This is a Supabase project
--               with its original defaults.

\ir ../../supabase/platform/plain_postgres.sql

\if :{?platform_grants}
\else
  \set platform_grants none
\endif

select :'platform_grants' = 'classic' as classic \gset
\if :classic
  alter default privileges in schema public
    grant all on tables to anon, authenticated, service_role;
  alter default privileges in schema public
    grant all on sequences to anon, authenticated, service_role;
  alter default privileges in schema public
    grant execute on functions to anon, authenticated, service_role;
\else
  -- The strictest case: not even the built-in "everyone may run a new
  -- function" default.
  alter default privileges revoke execute on functions from public;
\endif
