-- Farm A must not see or change farm B, and a worker must not delete animals.
-- User a0 owns farm A, e0 works in it, b0 owns farm B. e0 also owns farm C.
begin;
select plan(55);

delete from public.farms;
insert into auth.users (id) values
  ('00000000-0000-4000-8000-0000000000a0'),
  ('00000000-0000-4000-8000-0000000000b0'),
  ('00000000-0000-4000-8000-0000000000e0');
insert into public.farms (id, name, join_code) values
  ('00000000-0000-7000-8000-0000000000a1', 'Farm A', 'AAAAAA'),
  ('00000000-0000-7000-8000-0000000000b1', 'Farm B', 'BBBBBB'),
  ('00000000-0000-7000-8000-0000000000c1', 'Farm C', 'CCCCCC');
insert into public.farm_members (farm_id, user_id, role) values
  ('00000000-0000-7000-8000-0000000000a1', '00000000-0000-4000-8000-0000000000a0', 'owner'),
  ('00000000-0000-7000-8000-0000000000a1', '00000000-0000-4000-8000-0000000000e0', 'worker'),
  ('00000000-0000-7000-8000-0000000000b1', '00000000-0000-4000-8000-0000000000b0', 'owner'),
  ('00000000-0000-7000-8000-0000000000c1', '00000000-0000-4000-8000-0000000000e0', 'owner');
insert into public.animals (id, farm_id, tag, species, sex) values
  ('00000000-0000-7000-8000-0000000000a2', '00000000-0000-7000-8000-0000000000a1', '1', 'cattle', 'f'),
  ('00000000-0000-7000-8000-0000000000b2', '00000000-0000-7000-8000-0000000000b1', '1', 'cattle', 'f');
insert into public.weighings (id, farm_id, animal_id, date, kg, source, created_at)
  select gen_random_uuid(), farm_id, id, '2026-12-25', 400, 'scale', now() from public.animals;
insert into public.photos (id, farm_id, animal_id, taken_at, kind, width, height)
  select gen_random_uuid(), farm_id, id, now(), 'side', 1600, 1200 from public.animals;
insert into public.hay_config (farm_id) values
  ('00000000-0000-7000-8000-0000000000a1'), ('00000000-0000-7000-8000-0000000000b1');
insert into public.op_log (op_id, farm_id, device_id, entity, entity_id, patch, client_ts)
  select gen_random_uuid(), farm_id, gen_random_uuid(), 'animals', id, '{}', now() from public.animals;

create function pg_temp.sign_in(who uuid) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', who, 'role', 'authenticated')::text, true),
         set_config('role', 'authenticated', true)
$$;

-- Every table with farm data is listed here, so a new one cannot be forgotten.
create temp table farm_tables (name text primary key, key text not null default 'farm_id');
insert into farm_tables values
  ('farms', 'id'), ('farm_members', default), ('animals', default), ('weighings', default),
  ('photos', default), ('hay_config', default), ('op_log', default);
grant select on farm_tables to authenticated;
select set_eq(
  $$ select tablename::text from pg_tables where schemaname = 'public' $$,
  $$ select name from farm_tables union values ('farm_seq') $$,
  'every table is covered by this test'
);

-- Without signing in
set local role anon;
select throws_ok(format('select * from public.%I', t), '42501', null, 'nothing is readable without signing in: ' || t)
  from unnest(array['farms', 'farm_members', 'animals', 'weighings', 'photos', 'hay_config', 'op_log', 'farm_seq']) t;

-- The owner of A
select pg_temp.sign_in('00000000-0000-4000-8000-0000000000a0');
select isnt_empty(format('select * from public.%I where %I = %L', name, key, '00000000-0000-7000-8000-0000000000a1'), 'own rows are visible: ' || name) from farm_tables;
select is_empty(format('select * from public.%I where %I <> %L', name, key, '00000000-0000-7000-8000-0000000000a1'), 'rows of other farms are hidden: ' || name) from farm_tables;
select throws_ok('select * from public.farm_seq', '42501', null, 'the counter is for the server only');

-- Writing to B
prepare add_animal as insert into public.animals (id, farm_id, tag, species, sex, updated_by) values (gen_random_uuid(), $1, '2', 'cattle', 'f', $2);
prepare add_weighing as insert into public.weighings (id, farm_id, animal_id, date, kg, source, created_at, created_by) values (gen_random_uuid(), $1, $2, '2026-12-25', 400, 'scale', now(), $3);
prepare add_photo as insert into public.photos (id, farm_id, animal_id, taken_at, kind, width, height) values (gen_random_uuid(), $1, $2, now(), 'side', 1600, 1200);
prepare add_op as insert into public.op_log (op_id, farm_id, user_id, device_id, entity, entity_id, patch, client_ts) values (gen_random_uuid(), $1, $2, gen_random_uuid(), 'animals', gen_random_uuid(), '{}', now());
select throws_ok($$ execute add_animal('00000000-0000-7000-8000-0000000000b1', '00000000-0000-4000-8000-0000000000a0') $$, '42501', null, 'an animal cannot be added to another farm');
select throws_ok($$ execute add_weighing('00000000-0000-7000-8000-0000000000b1', '00000000-0000-7000-8000-0000000000b2', '00000000-0000-4000-8000-0000000000a0') $$, '42501', null, 'nor a weighing');
select throws_ok($$ execute add_photo('00000000-0000-7000-8000-0000000000b1', '00000000-0000-7000-8000-0000000000b2') $$, '42501', null, 'nor a photo');
select throws_ok($$ execute add_op('00000000-0000-7000-8000-0000000000b1', '00000000-0000-4000-8000-0000000000a0') $$, '42501', null, 'nor an operation');
select throws_ok($$ insert into public.hay_config (farm_id) values ('00000000-0000-7000-8000-0000000000c1') $$, '42501', null, 'nor hay');
-- A hidden row is not an error, it just is not there.
select is_empty($$ update public.farms set name = 'x' where id = '00000000-0000-7000-8000-0000000000b1' returning 1 $$, 'another farm cannot be renamed');
select is_empty($$ update public.animals set notes = 'x', updated_by = '00000000-0000-4000-8000-0000000000a0' where farm_id = '00000000-0000-7000-8000-0000000000b1' returning 1 $$, 'an animal of another farm cannot be edited');
select is_empty($$ update public.weighings set deleted_at = now() where farm_id = '00000000-0000-7000-8000-0000000000b1' returning 1 $$, 'nor its weighing');
select is_empty($$ update public.photos set deleted_at = now() where farm_id = '00000000-0000-7000-8000-0000000000b1' returning 1 $$, 'nor its photo');
select is_empty($$ update public.hay_config set stock_t = 1 where farm_id = '00000000-0000-7000-8000-0000000000b1' returning 1 $$, 'nor its hay');
select is_empty($$ delete from public.farms where id = '00000000-0000-7000-8000-0000000000b1' returning 1 $$, 'another farm cannot be deleted');

-- Writing to A
select lives_ok($$ execute add_animal('00000000-0000-7000-8000-0000000000a1', '00000000-0000-4000-8000-0000000000a0') $$, 'the owner adds an animal');
select throws_ok($$ execute add_animal('00000000-0000-7000-8000-0000000000a1', '00000000-0000-4000-8000-0000000000e0') $$, '42501', null, 'but not under the name of someone else');
select throws_ok($$ execute add_op('00000000-0000-7000-8000-0000000000a1', '00000000-0000-4000-8000-0000000000e0') $$, '42501', null, 'the same for an operation');
select throws_ok($$ update public.op_log set patch = '{}' $$, '42501', null, 'the history cannot be rewritten');
select throws_ok($$ delete from public.animals $$, '42501', null, 'nobody erases animals, they are only marked');

-- The worker of A
select pg_temp.sign_in('00000000-0000-4000-8000-0000000000e0');
select lives_ok($$ execute add_animal('00000000-0000-7000-8000-0000000000a1', '00000000-0000-4000-8000-0000000000e0') $$, 'a worker adds an animal');
select isnt_empty($$ update public.animals set notes = 'x', updated_by = '00000000-0000-4000-8000-0000000000e0' where id = '00000000-0000-7000-8000-0000000000a2' returning 1 $$, 'a worker edits an animal');
select isnt_empty($$ update public.animals set left_date = '2026-12-25', left_reason = 'died', sale_price = null, updated_by = '00000000-0000-4000-8000-0000000000e0' where id = '00000000-0000-7000-8000-0000000000a2' returning 1 $$, 'a worker marks an animal that died');
select isnt_empty($$ update public.animals set tag_temp = false, old_tags = '{1}', sire_tag = '7', sire_no = '1', registered_date = '2026-12-25', ibspr_no = '2', due_date = '2027-04-01', left_date = null, left_reason = null, updated_by = '00000000-0000-4000-8000-0000000000e0' where id = '00000000-0000-7000-8000-0000000000a2' returning 1 $$, 'and changes its other fields');
select lives_ok($$ execute add_weighing('00000000-0000-7000-8000-0000000000a1', '00000000-0000-7000-8000-0000000000a2', '00000000-0000-4000-8000-0000000000e0') $$, 'a worker adds a weighing');
select isnt_empty($$ update public.weighings set deleted_at = now() where farm_id = '00000000-0000-7000-8000-0000000000a1' returning 1 $$, 'a worker deletes a weighing');
select isnt_empty($$ update public.hay_config set stock_t = 5 where farm_id = '00000000-0000-7000-8000-0000000000a1' returning 1 $$, 'a worker changes hay');
select lives_ok($$ execute add_op('00000000-0000-7000-8000-0000000000a1', '00000000-0000-4000-8000-0000000000e0') $$, 'a worker sends an operation');
prepare delete_animal as update public.animals set deleted_at = $1, updated_by = $2 where id = '00000000-0000-7000-8000-0000000000a2' returning 1;
select throws_ok($$ execute delete_animal(now(), '00000000-0000-4000-8000-0000000000e0') $$, '42501', null, 'a worker cannot delete an animal');
select throws_ok($$ update public.animals set farm_id = '00000000-0000-7000-8000-0000000000c1', updated_by = '00000000-0000-4000-8000-0000000000e0' where id = '00000000-0000-7000-8000-0000000000a2' $$, '42501', null, 'nor move it to a farm of their own');
select throws_ok($$ update public.animals set id = gen_random_uuid(), updated_by = '00000000-0000-4000-8000-0000000000e0' where id = '00000000-0000-7000-8000-0000000000a2' $$, '42501', null, 'nor replace its id');
select is_empty($$ delete from public.farms where id = '00000000-0000-7000-8000-0000000000a1' returning 1 $$, 'nor delete the farm');

-- The owner again
select pg_temp.sign_in('00000000-0000-4000-8000-0000000000a0');
select results_eq($$ execute delete_animal(now(), '00000000-0000-4000-8000-0000000000a0') $$, 'values (1)', 'the owner deletes an animal');
select pg_temp.sign_in('00000000-0000-4000-8000-0000000000e0');
select throws_ok($$ execute delete_animal(null, '00000000-0000-4000-8000-0000000000e0') $$, '42501', null, 'a worker cannot bring it back');
select pg_temp.sign_in('00000000-0000-4000-8000-0000000000a0');
select isnt_empty($$ delete from public.farms where id = '00000000-0000-7000-8000-0000000000a1' returning 1 $$, 'the owner deletes the farm');

select * from finish();
rollback;
