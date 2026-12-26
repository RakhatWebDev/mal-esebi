begin;
select plan(35);

-- The local database starts with the farm from seed.sql.
delete from public.farms;

-- app/test/contracts/sync_schema_test.dart reads these lists and compares them
-- with contracts/sync.schema.json. Keep one table per statement.
select columns_are('public', 'farms', array['id', 'name', 'region', 'join_code', 'settings', 'field_ts', 'created_at']);
select columns_are('public', 'farm_members', array['farm_id', 'user_id', 'role', 'display_name', 'created_at']);
select columns_are('public', 'animals', array['id', 'farm_id', 'tag', 'tag_temp', 'old_tags', 'species', 'sex', 'breed', 'birth_date', 'birth_approx', 'mother_tag', 'sire_tag', 'sire_no', 'inzh', 'registered_date', 'ibspr_no', 'due_date', 'purchase_date', 'left_date', 'left_reason', 'sale_price', 'breeding_status', 'photo_id', 'avatar', 'notes', 'is_example', 'tag_conflict', 'deleted_at', 'field_ts', 'updated_at', 'updated_by', 'server_seq']);
select columns_are('public', 'weighings', array['id', 'farm_id', 'animal_id', 'date', 'kg', 'kg_low', 'kg_high', 'source', 'photo_id', 'measurements', 'model_version', 'deleted_at', 'created_at', 'created_by', 'server_seq']);
select columns_are('public', 'photos', array['id', 'farm_id', 'animal_id', 'storage_path', 'taken_at', 'kind', 'width', 'height', 'deleted_at', 'server_seq']);
select columns_are('public', 'hay_config', array['farm_id', 'days_on_hay', 'winters', 'stock_t', 'stock_date', 'bale_kg', 'frost', 'norms', 'field_ts', 'server_seq']);

select is_empty(
  $$ select tablename from pg_tables where schemaname = 'public' and not rowsecurity $$,
  'row level security is on for every table'
);

insert into public.farms (id, name, join_code) values
  ('00000000-0000-7000-8000-0000000000a1', 'Farm A', 'AAAAAA'),
  ('00000000-0000-7000-8000-0000000000b1', 'Farm B', 'BBBBBB');
insert into public.animals (id, farm_id, tag, species, sex) values
  ('00000000-0000-7000-8000-0000000000a2', '00000000-0000-7000-8000-0000000000a1', '0412', 'cattle', 'f'),
  ('00000000-0000-7000-8000-0000000000b2', '00000000-0000-7000-8000-0000000000b1', '0412', 'cattle', 'm');

-- Someone without a farm sees nothing.
set local role authenticated;
select is_empty('select id from public.farms', 'a user without a farm sees no farms');
select throws_ok(
  $$ insert into public.animals (id, farm_id, tag, species, sex) values (gen_random_uuid(), '00000000-0000-7000-8000-0000000000a1', '1', 'cattle', 'f') $$,
  '42501', null, 'a user without a farm cannot write'
);
reset role;

-- server_seq
select results_eq(
  $$ select server_seq from public.animals order by id $$,
  array[1, 1]::bigint[], 'each farm counts from 1'
);
update public.animals set notes = 'x' where id = '00000000-0000-7000-8000-0000000000a2';
select is(
  (select server_seq from public.animals where id = '00000000-0000-7000-8000-0000000000a2'),
  2::bigint, 'an edit gets the next number'
);
insert into public.weighings (id, farm_id, animal_id, date, kg, source, created_at) values
  ('00000000-0000-7000-8000-0000000000a3', '00000000-0000-7000-8000-0000000000a1', '00000000-0000-7000-8000-0000000000a2', '2026-12-25', 412.5, 'scale', now());
select is(
  (select server_seq from public.weighings where id = '00000000-0000-7000-8000-0000000000a3'),
  3::bigint, 'all tables of a farm share one counter'
);

-- animals
select lives_ok(
  $$ insert into public.animals (id, farm_id, tag, species, sex) values (gen_random_uuid(), '00000000-0000-7000-8000-0000000000a1', '0412', 'sheep', 'f') $$,
  'a repeated tag is accepted'
);
select throws_ok(
  $$ insert into public.animals (id, farm_id, tag, species, sex) values (gen_random_uuid(), '00000000-0000-7000-8000-0000000000a1', '', 'sheep', 'f') $$,
  '23514', null, 'an empty tag is refused'
);
select throws_ok(
  $$ insert into public.animals (id, farm_id, tag, species, sex) values (gen_random_uuid(), '00000000-0000-7000-8000-0000000000a1', ' 1', 'sheep', 'f') $$,
  '23514', null, 'a tag with spaces around it is refused'
);
select throws_ok(
  $$ update public.animals set left_date = '2026-12-25' where id = '00000000-0000-7000-8000-0000000000a2' $$,
  '23514', null, 'a day of leaving without a reason is refused'
);
select throws_ok(
  $$ update public.animals set left_reason = 'sold' where id = '00000000-0000-7000-8000-0000000000a2' $$,
  '23514', null, 'a reason of leaving without a day is refused'
);
select throws_ok(
  $$ update public.animals set sale_price = -1 where id = '00000000-0000-7000-8000-0000000000a2' $$,
  '23514', null, 'a negative price is refused'
);

-- weighings
prepare weigh as insert into public.weighings (id, farm_id, animal_id, date, kg, kg_low, kg_high, source, created_at)
  values (gen_random_uuid(), $1, $2, '2026-12-25', $3, $4, $5, $6, now());
select throws_ok($$ execute weigh('00000000-0000-7000-8000-0000000000a1', '00000000-0000-7000-8000-0000000000a2', 0, null, null, 'scale') $$, '23514', null, '0 kg is refused');
select throws_ok($$ execute weigh('00000000-0000-7000-8000-0000000000a1', '00000000-0000-7000-8000-0000000000a2', 1500, null, null, 'scale') $$, '23514', null, '1500 kg is refused');
select throws_ok($$ execute weigh('00000000-0000-7000-8000-0000000000a1', '00000000-0000-7000-8000-0000000000a2', 400, null, null, 'photo') $$, '23514', null, 'a photo weight without a range is refused');
select throws_ok($$ execute weigh('00000000-0000-7000-8000-0000000000a1', '00000000-0000-7000-8000-0000000000a2', 400, 410, 450, 'photo') $$, '23514', null, 'a range that misses the weight is refused');
select lives_ok($$ execute weigh('00000000-0000-7000-8000-0000000000a1', '00000000-0000-7000-8000-0000000000a2', 410, 370, 450, 'photo') $$, 'a photo weight with a range is accepted');
select throws_ok($$ execute weigh('00000000-0000-7000-8000-0000000000a1', '00000000-0000-7000-8000-0000000000b2', 400, null, null, 'scale') $$, '23503', null, 'an animal of another farm is refused');
select throws_ok(
  $$ update public.weighings set kg = 500 where id = '00000000-0000-7000-8000-0000000000a3' $$,
  '23514', null, 'a weighing cannot be edited'
);
select lives_ok(
  $$ update public.weighings set deleted_at = now() where id = '00000000-0000-7000-8000-0000000000a3' $$,
  'a weighing can be deleted'
);

-- photos
insert into public.photos (id, farm_id, animal_id, taken_at, kind, width, height) values
  ('00000000-0000-7000-8000-0000000000a4', '00000000-0000-7000-8000-0000000000a1', '00000000-0000-7000-8000-0000000000a2', now(), 'side', 1600, 1200);
select lives_ok(
  $$ update public.photos set storage_path = 'a/b/c.jpg' where id = '00000000-0000-7000-8000-0000000000a4' $$,
  'the path can be added after the upload'
);
select throws_ok(
  $$ update public.photos set width = 1 where id = '00000000-0000-7000-8000-0000000000a4' $$,
  '23514', null, 'a photo cannot be edited'
);

-- hay
insert into public.hay_config (farm_id) values ('00000000-0000-7000-8000-0000000000a1');
select results_eq(
  $$ select days_on_hay, winters, stock_t, frost, (norms ->> 'sheep')::numeric from public.hay_config $$,
  $$ values (180, '{}'::jsonb, 0.0, '{}'::jsonb, 1.5) $$, 'hay starts with the usual norms'
);
select throws_ok(
  $$ update public.hay_config set stock_t = -1 $$,
  '23514', null, 'a negative stock is refused'
);
select throws_ok(
  $$ update public.hay_config set bale_kg = 0 $$,
  '23514', null, 'a bale without weight is refused'
);
select results_eq(
  $$ update public.hay_config set stock_t = 0.25 returning stock_t $$,
  $$ values (0.25) $$, 'the stock is kept to a kilogram'
);

-- op_log
insert into public.op_log (op_id, farm_id, device_id, entity, entity_id, patch, client_ts) values
  ('00000000-0000-7000-8000-0000000000a5', '00000000-0000-7000-8000-0000000000a1', gen_random_uuid(), 'animals', '00000000-0000-7000-8000-0000000000a2', '{"notes": "x"}', now());
select throws_ok(
  $$ insert into public.op_log (op_id, farm_id, device_id, entity, entity_id, patch, client_ts) values
     ('00000000-0000-7000-8000-0000000000a5', '00000000-0000-7000-8000-0000000000a1', gen_random_uuid(), 'animals', '00000000-0000-7000-8000-0000000000a2', '{}', now()) $$,
  '23505', null, 'the same operation is not applied twice'
);

-- deleting a farm
select lives_ok(
  $$ delete from public.farms where id = '00000000-0000-7000-8000-0000000000a1' $$,
  'a farm can be deleted with everything in it'
);
select results_eq(
  $$ select (select count(*) from public.animals), (select count(*) from public.weighings), (select count(*) from public.op_log) $$,
  $$ values (1::bigint, 0::bigint, 0::bigint) $$, 'the other farm is untouched'
);

select * from finish();
rollback;
