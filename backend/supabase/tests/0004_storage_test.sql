-- Photos of a farm are for its members only.
begin;
select plan(14);

delete from public.farms;
insert into auth.users (id) values
  ('00000000-0000-4000-8000-0000000000a0'), ('00000000-0000-4000-8000-0000000000b0');
insert into public.farms (id, name, join_code) values
  ('00000000-0000-7000-8000-0000000000a1', 'Farm A', 'AAAAAA'),
  ('00000000-0000-7000-8000-0000000000b1', 'Farm B', 'BBBBBB');
insert into public.farm_members (farm_id, user_id, role) values
  ('00000000-0000-7000-8000-0000000000a1', '00000000-0000-4000-8000-0000000000a0', 'worker'),
  ('00000000-0000-7000-8000-0000000000b1', '00000000-0000-4000-8000-0000000000b0', 'owner');

create function pg_temp.sign_in(who uuid) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', who, 'role', 'authenticated')::text, true),
         set_config('role', 'authenticated', true)
$$;
prepare upload as insert into storage.objects (bucket_id, name) values ($1, $2);

select results_eq(
  $$ select id, public from storage.buckets where id in ('photos', 'calibration') order by id $$,
  $$ values ('calibration', false), ('photos', false) $$, 'both buckets are private'
);

select pg_temp.sign_in('00000000-0000-4000-8000-0000000000a0');
select lives_ok($$ execute upload('photos', '00000000-0000-7000-8000-0000000000a1/00000000-0000-7000-8000-0000000000a2/00000000-0000-7000-8000-0000000000a4.jpg') $$, 'a member uploads a photo');
select lives_ok($$ execute upload('calibration', '00000000-0000-7000-8000-0000000000a1/00000000-0000-7000-8000-0000000000a3/depth.bin') $$, 'and a calibration file');
select results_eq('select count(*) from storage.objects', 'values (2::bigint)', 'and sees both');
select throws_ok($$ execute upload('photos', '00000000-0000-7000-8000-0000000000b1/00000000-0000-7000-8000-0000000000a2/00000000-0000-7000-8000-0000000000a4.jpg') $$, '42501', null, 'not to another farm');
select throws_ok($$ execute upload('calibration', '00000000-0000-7000-8000-0000000000b1/00000000-0000-7000-8000-0000000000a3/depth.bin') $$, '42501', null, 'not to its calibration either');
select throws_ok($$ execute upload('photos', '00000000-0000-7000-8000-0000000000a1/cow.jpg') $$, '42501', null, 'a photo path has the animal and the photo id');
select throws_ok($$ execute upload('photos', 'cow.jpg') $$, '42501', null, 'a file outside any farm is refused');
select throws_ok($$ execute upload('other', '00000000-0000-7000-8000-0000000000a1/00000000-0000-7000-8000-0000000000a2/00000000-0000-7000-8000-0000000000a4.jpg') $$, '42501', null, 'no other bucket is open');
select is_empty($$ update storage.objects set name = '00000000-0000-7000-8000-0000000000a1/00000000-0000-7000-8000-0000000000a2/00000000-0000-7000-8000-0000000000a5.jpg' returning 1 $$, 'an uploaded file cannot be replaced');

select pg_temp.sign_in('00000000-0000-4000-8000-0000000000b0');
select is_empty('select * from storage.objects', 'another farm does not see the files');
select is_empty($$ update storage.objects set name = '00000000-0000-7000-8000-0000000000b1/00000000-0000-7000-8000-0000000000a2/00000000-0000-7000-8000-0000000000a4.jpg' returning 1 $$, 'and cannot take them');

select set_config('request.jwt.claims', '', true);
set local role anon;
select is_empty('select * from storage.objects', 'nothing is visible without signing in');
select throws_ok($$ execute upload('photos', '00000000-0000-7000-8000-0000000000a1/00000000-0000-7000-8000-0000000000a2/00000000-0000-7000-8000-0000000000a4.jpg') $$, '42501', null, 'and nothing can be uploaded');

select * from finish();
rollback;
