-- Creating a farm, joining it by code and moving to another phone.
begin;
select plan(51);

delete from public.farms;
insert into auth.users (id) values
  ('00000000-0000-4000-8000-0000000000a0'),
  ('00000000-0000-4000-8000-0000000000b0'),
  ('00000000-0000-4000-8000-0000000000c0'),
  ('00000000-0000-4000-8000-0000000000d0'),
  ('00000000-0000-4000-8000-0000000000e0');

create function pg_temp.sign_in(who uuid) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', who, 'role', 'authenticated')::text, true),
         set_config('role', 'authenticated', true)
$$;
create temp table saved (name text primary key, value text);
grant all on saved to authenticated;

-- Without signing in
set local role anon;
select throws_ok($$ select public.create_farm('00000000-0000-7000-8000-0000000000a1', 'A') $$, '42501', null, 'a farm cannot be created without signing in');
select throws_ok($$ select public.join_farm('AAAAAA') $$, '42501', null, 'a farm cannot be joined without signing in');
select throws_ok($$ select public.create_recovery_key() $$, '42501', null, 'there is no recovery key without signing in');
select throws_ok($$ select public.use_recovery_key('x') $$, '42501', null, 'a recovery key cannot be used without signing in');
select throws_ok($$ select public.change_join_code('00000000-0000-7000-8000-0000000000a1') $$, '42501', null, 'the code cannot be changed without signing in');
select throws_ok($$ select public.remove_member('00000000-0000-7000-8000-0000000000a1', '00000000-0000-4000-8000-0000000000b0') $$, '42501', null, 'a member cannot be removed without signing in');

-- Creating
select pg_temp.sign_in('00000000-0000-4000-8000-0000000000a0');
select results_eq(
  $$ select id, name, region from public.create_farm('00000000-0000-7000-8000-0000000000a1', '  Farm A ', p_display_name => 'Owner') $$,
  $$ values ('00000000-0000-7000-8000-0000000000a1'::uuid, 'Farm A', 'ЗКО, Казталовский р-н') $$,
  'the farm keeps the id from the phone'
);
select matches((select join_code from public.farms), '^[2-9A-HJ-NP-Z]{6}$', 'the code has no characters that look alike');
select results_eq(
  $$ select user_id, role::text, display_name from public.farm_members $$,
  $$ values ('00000000-0000-4000-8000-0000000000a0'::uuid, 'owner', 'Owner') $$,
  'the creator is the owner'
);
insert into saved select 'code', join_code from public.farms;
select is(
  (select join_code from public.create_farm('00000000-0000-7000-8000-0000000000a1', 'Farm A')),
  (select value from saved where name = 'code'),
  'a repeated request returns the same farm'
);
select throws_ok($$ select public.create_farm(gen_random_uuid(), ' ') $$, '23514', null, 'a farm needs a name');

select pg_temp.sign_in('00000000-0000-4000-8000-0000000000b0');
select throws_ok($$ select public.create_farm('00000000-0000-7000-8000-0000000000a1', 'Mine') $$, '42501', null, 'the farm of someone else cannot be taken by its id');

-- Joining
select is_empty($$ select * from public.join_farm('000000') $$, 'a wrong code joins nothing');
select is_empty('select * from public.farm_members', 'and shows nothing');
select is(
  (select id from public.join_farm((select ' ' || lower(value) || ' ' from saved where name = 'code'), 'Worker')),
  '00000000-0000-7000-8000-0000000000a1'::uuid,
  'the code works in any letter case'
);
select results_eq(
  $$ select user_id, role::text from public.farm_members order by role $$,
  $$ values ('00000000-0000-4000-8000-0000000000a0'::uuid, 'owner'), ('00000000-0000-4000-8000-0000000000b0'::uuid, 'worker') $$,
  'the one who joined is a worker and sees the other members'
);
select isnt_empty($$ select * from public.join_farm((select value from saved where name = 'code')) $$, 'joining twice is harmless');

-- Half of the letters look the same in Latin and in Cyrillic, and the phone has
-- a Russian or a Kazakh keyboard.
reset role;
insert into public.farms (id, name, join_code) values ('00000000-0000-7000-8000-0000000000f1', 'Farm F', 'AKMTX7');
select pg_temp.sign_in('00000000-0000-4000-8000-0000000000d0');
select isnt_empty($$ select * from public.join_farm('АКМТХ7') $$, 'the code works in Cyrillic letters that look the same');
select isnt_empty($$ select * from public.join_farm('акм-тх7') $$, 'also in small ones and with a dash');
select pg_temp.sign_in('00000000-0000-4000-8000-0000000000b0');

-- A phone that would lose records in another farm
select pg_temp.sign_in('00000000-0000-4000-8000-0000000000c0');
select is(
  (select id from public.join_farm((select value from saved where name = 'code'), null, '00000000-0000-7000-8000-0000000000f1')),
  '00000000-0000-7000-8000-0000000000a1'::uuid, 'a phone that has to stay learns whose code it is'
);
select is_empty('select * from public.farms', 'and the person is not in that farm');
select isnt_empty(
  $$ select * from public.join_farm('AKMTX7', null, '00000000-0000-7000-8000-0000000000f1') $$, 'the code of the same farm is answered too'
);
select results_eq('select name from public.farms', $$ values ('Farm F') $$, 'and lets the person in');
select pg_temp.sign_in('00000000-0000-4000-8000-0000000000b0');

-- Members change only through the functions
select throws_ok($$ update public.farm_members set role = 'owner' $$, '42501', null, 'a worker cannot become the owner');
select throws_ok($$ insert into public.farm_members (farm_id, user_id, role) values ('00000000-0000-7000-8000-0000000000a1', '00000000-0000-4000-8000-0000000000c0', 'owner') $$, '42501', null, 'members cannot be added past the code');
select throws_ok($$ insert into public.farms (id, name, join_code) values (gen_random_uuid(), 'X', 'XXXXXX') $$, '42501', null, 'farms cannot be added past create_farm');

-- Changing the code
select throws_ok($$ select public.change_join_code('00000000-0000-7000-8000-0000000000a1') $$, '42501', null, 'a worker cannot change the code');
select throws_ok($$ update public.farms set join_code = 'WWWWWW' $$, '42501', null, 'nor write it directly');
select pg_temp.sign_in('00000000-0000-4000-8000-0000000000a0');
select isnt_empty($$ select * from public.join_farm((select value from saved where name = 'code')) $$, 'the owner can enter the code too');
select is((select role::text from public.farm_members where user_id = '00000000-0000-4000-8000-0000000000a0'), 'owner', 'and stays the owner');
select isnt(public.change_join_code('00000000-0000-7000-8000-0000000000a1'), (select value from saved where name = 'code'), 'the owner gets a new code');
select pg_temp.sign_in('00000000-0000-4000-8000-0000000000c0');
select is_empty($$ select * from public.join_farm((select value from saved where name = 'code')) $$, 'the old code stops working');

-- Guessing codes. One wrong code was entered above.
do $$ begin for n in 1..9 loop perform public.join_farm('000000'); end loop; end $$;
select throws_ok($$ select public.join_farm('000000') $$, 'PT429', null, 'after 10 wrong codes in an hour the next is refused');

-- Moving to another phone
select pg_temp.sign_in('00000000-0000-4000-8000-0000000000a0');
insert into saved values ('old key', public.create_recovery_key());
insert into saved values ('key', public.create_recovery_key());
select matches((select value from saved where name = 'key'), '^[2-9A-HJ-NP-Z]{26}$', 'the key is long enough not to be guessed');

select pg_temp.sign_in('00000000-0000-4000-8000-0000000000d0');
select is_empty($$ select * from public.use_recovery_key((select value from saved where name = 'old key')) $$, 'a new key replaces the old one');
select is(
  (select id from public.use_recovery_key((select value from saved where name = 'key')) where name = 'Farm A'),
  '00000000-0000-7000-8000-0000000000a1'::uuid, 'the key opens the farm on a new phone'
);
select results_eq(
  $$ select user_id, display_name from public.farm_members where role = 'owner' and farm_id = '00000000-0000-7000-8000-0000000000a1' $$,
  $$ values ('00000000-0000-4000-8000-0000000000d0'::uuid, 'Owner') $$, 'the new phone is the owner instead of the old one'
);
select pg_temp.sign_in('00000000-0000-4000-8000-0000000000a0');
select is_empty('select * from public.farms', 'the lost phone has no access any more');

-- The same printed key, on a phone that has already joined as a worker
select pg_temp.sign_in('00000000-0000-4000-8000-0000000000b0');
select isnt_empty($$ select * from public.use_recovery_key((select value from saved where name = 'key')) $$, 'the key works again after a move');
select results_eq(
  $$ select user_id, role::text from public.farm_members where farm_id = '00000000-0000-7000-8000-0000000000a1' $$,
  $$ values ('00000000-0000-4000-8000-0000000000b0'::uuid, 'owner') $$, 'a worker with the key of the owner becomes the owner'
);

-- A lost phone that had changed farms, and a new one that is in a farm too
reset role;
insert into public.farms (id, name, join_code) values
  ('00000000-0000-7000-8000-0000000000e1', 'First', 'FARM22'),
  ('00000000-0000-7000-8000-0000000000e2', 'Last', 'FARM33'),
  ('00000000-0000-7000-8000-0000000000e3', 'Of the new phone', 'FARM44');
insert into public.farm_members (farm_id, user_id, role, created_at) values
  ('00000000-0000-7000-8000-0000000000e1', '00000000-0000-4000-8000-0000000000e0', 'worker', now() - interval '2 days'),
  ('00000000-0000-7000-8000-0000000000e2', '00000000-0000-4000-8000-0000000000e0', 'worker', now() - interval '1 day'),
  ('00000000-0000-7000-8000-0000000000e3', '00000000-0000-4000-8000-0000000000c0', 'worker', now());
select pg_temp.sign_in('00000000-0000-4000-8000-0000000000e0');
insert into saved values ('key of two farms', public.create_recovery_key());
select pg_temp.sign_in('00000000-0000-4000-8000-0000000000c0');
select results_eq(
  $$ select name from public.use_recovery_key((select value from saved where name = 'key of two farms')) $$,
  $$ values ('Last'), ('First') $$, 'the farm that the lost phone was in last comes first'
);

-- Removing a member
select pg_temp.sign_in('00000000-0000-4000-8000-0000000000b0');
insert into saved select 'code before', join_code from public.farms where id = '00000000-0000-7000-8000-0000000000a1';
select pg_temp.sign_in('00000000-0000-4000-8000-0000000000d0');
select isnt_empty($$ select * from public.join_farm((select value from saved where name = 'code before'), 'Leaver') $$, 'a worker joins and will leave');
select throws_ok($$ select public.remove_member('00000000-0000-7000-8000-0000000000a1', '00000000-0000-4000-8000-0000000000b0') $$, '42501', null, 'a worker cannot remove anyone');
select throws_ok($$ select public.remove_member('00000000-0000-7000-8000-0000000000a1', '00000000-0000-4000-8000-0000000000d0') $$, '42501', null, 'not even themselves');
select pg_temp.sign_in('00000000-0000-4000-8000-0000000000b0');
select throws_ok($$ select public.remove_member('00000000-0000-7000-8000-0000000000a1', '00000000-0000-4000-8000-0000000000b0') $$, '23514', null, 'the owner cannot remove themselves');
insert into saved values ('code after', public.remove_member('00000000-0000-7000-8000-0000000000a1', '00000000-0000-4000-8000-0000000000d0'));
select results_eq(
  $$ select user_id from public.farm_members where farm_id = '00000000-0000-7000-8000-0000000000a1' $$,
  $$ values ('00000000-0000-4000-8000-0000000000b0'::uuid) $$, 'the owner removes a worker'
);
select results_eq(
  $$ select join_code from public.farms where id = '00000000-0000-7000-8000-0000000000a1' and join_code <> (select value from saved where name = 'code before') $$,
  $$ select value from saved where name = 'code after' $$, 'and the farm gets the new code that the owner is told'
);
select is(
  public.remove_member('00000000-0000-7000-8000-0000000000a1', '00000000-0000-4000-8000-0000000000d0'),
  (select value from saved where name = 'code after'), 'a repeated request does not change the code again'
);
select pg_temp.sign_in('00000000-0000-4000-8000-0000000000d0');
select is_empty($$ select * from public.farms where id = '00000000-0000-7000-8000-0000000000a1' $$, 'the removed worker sees the farm no more');
select is_empty($$ select * from public.join_farm((select value from saved where name = 'code before')) $$, 'and cannot return with the old code');

reset role;
select is_empty(
  $$ select 1 from private.recovery_keys k, saved s where strpos(k::text, s.value) > 0 $$,
  'the key itself is not stored'
);

select * from finish();
rollback;
