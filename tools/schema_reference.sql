-- Prints docs/schema-reference.md from the live database.
--   psql -X -q -At -d vp_test -f tools/schema_reference.sql > docs/schema-reference.md
\pset format unaligned
\pset tuples_only on
select '# Schema reference' || E'\n\n' ||
       'Generated from the database after all migrations ran. Do not edit by hand:' || E'\n' ||
       'change a migration, then run `tools/schema_reference.sql` again.' || E'\n\n' ||
       (select count(*) from pg_tables where schemaname = 'public') || ' tables. ' ||
       'Types: `amount` = numeric(14,2), `qty` = numeric(14,3), `rate` = numeric(14,4), `pct` = numeric(5,2) from 0 to 100.' || E'\n';

with t as (
  select c.oid, c.relname
  from pg_class c join pg_namespace n on n.oid = c.relnamespace
  where n.nspname = 'public' and c.relkind = 'r'
  order by c.oid
)
select E'\n## ' || t.relname || E'\n\n' ||
       '| Column | Type | Required | Default or rule |' || E'\n' ||
       '| --- | --- | --- | --- |' || E'\n' ||
       (select string_agg(
          '| `' || a.attname || '` | ' ||
          replace(format_type(a.atttypid, a.atttypmod), 'app.', '') || ' | ' ||
          case when a.attnotnull then 'yes' else '' end || ' | ' ||
          coalesce(case when a.attgenerated = 's' then 'generated: `' else 'default `' end ||
                   replace(replace(pg_get_expr(d.adbin, d.adrelid), '|', '\|'), E'\n', ' ') || '`', '') || ' |',
          E'\n' order by a.attnum)
        from pg_attribute a
        left join pg_attrdef d on d.adrelid = a.attrelid and d.adnum = a.attnum
        where a.attrelid = t.oid and a.attnum > 0 and not a.attisdropped) ||
       coalesce(E'\n\n' || (select string_agg(
          '- ' || case co.contype when 'p' then 'Primary key' when 'f' then 'Foreign key'
                                  when 'u' then 'Unique' when 'c' then 'Check' when 'x' then 'Exclusion' end ||
          ': `' || replace(replace(pg_get_constraintdef(co.oid), '|', '\|'), E'\n', ' ') || '`',
          E'\n' order by case co.contype when 'p' then 1 when 'f' then 2 when 'u' then 3 when 'x' then 4 else 5 end, co.conname)
        from pg_constraint co where co.conrelid = t.oid), '') ||
       coalesce(E'\n' || (select string_agg(
          '- Unique index: `' || replace(regexp_replace(pg_get_indexdef(i.indexrelid), '^CREATE UNIQUE INDEX \S+ ON public\.\S+ USING btree ', ''), '|', '\|') || '`',
          E'\n' order by i.indexrelid)
        from pg_index i
        where i.indrelid = t.oid and i.indisunique
          and not exists (select 1 from pg_constraint co where co.conindid = i.indexrelid)), '') ||
       coalesce(E'\n' || (select '- Triggers: ' || string_agg('`' || tg.tgname || '`', ', ' order by tg.tgname)
        from pg_trigger tg where tg.tgrelid = t.oid and not tg.tgisinternal), '')
from t;
