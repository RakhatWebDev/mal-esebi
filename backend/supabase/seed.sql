-- A farm to try things on. `supabase db reset` loads it into the local database
-- only, and the passwords below open nothing else.
--
--   owner@example.com  / password   owner
--   worker@example.com / password   worker
--   join code TEST22

insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
  confirmation_token, recovery_token, email_change, email_change_token_new
)
select '00000000-0000-0000-0000-000000000000', id, 'authenticated', 'authenticated', email,
  extensions.crypt('password', extensions.gen_salt('bf')), now(),
  '{"provider": "email", "providers": ["email"]}', '{}', now(), now(), '', '', '', ''
from (values
  ('00000000-0000-4000-8000-000000000001'::uuid, 'owner@example.com'),
  ('00000000-0000-4000-8000-000000000002'::uuid, 'worker@example.com')
) as u (id, email);
insert into auth.identities (user_id, provider_id, provider, identity_data, last_sign_in_at, created_at, updated_at)
select id, id::text, 'email', jsonb_build_object('sub', id, 'email', email), now(), now(), now()
from auth.users where email in ('owner@example.com', 'worker@example.com');

insert into public.farms (id, name, join_code) values
  ('00000000-0000-7000-8000-000000000001', 'Тестовая ферма', 'TEST22');
insert into public.farm_members (farm_id, user_id, role, display_name) values
  ('00000000-0000-7000-8000-000000000001', '00000000-0000-4000-8000-000000000001', 'owner', 'Владелец'),
  ('00000000-0000-7000-8000-000000000001', '00000000-0000-4000-8000-000000000002', 'worker', 'Работник');
insert into public.hay_config (farm_id, stock_t) values
  ('00000000-0000-7000-8000-000000000001', 120);

-- One animal of each group.
insert into public.animals (id, farm_id, tag, species, sex, breed, birth_date, updated_by)
select ('00000000-0000-7000-8000-0000000001' || lpad(n::text, 2, '0'))::uuid,
  '00000000-0000-7000-8000-000000000001', tag, species::public.species, sex::public.sex,
  case species when 'cattle' then 'казахская белоголовая' end,
  (current_date - make_interval(months => months))::date,
  '00000000-0000-4000-8000-000000000001'
from (values
  (1, '0401', 'cattle', 'f', 60),
  (2, '0402', 'cattle', 'm', 48),
  (3, '0403', 'cattle', 'f', 20),
  (4, '0404', 'cattle', 'm', 18),
  (5, '0405', 'cattle', 'f', 4),
  (6, '0406', 'sheep', 'f', 24)
) as a (n, tag, species, sex, months);

insert into public.weighings (id, farm_id, animal_id, date, kg, source, created_at, created_by)
select ('00000000-0000-7000-8000-0000000002' || lpad(n::text, 2, '0'))::uuid,
  '00000000-0000-7000-8000-000000000001', ('00000000-0000-7000-8000-0000000001' || animal)::uuid,
  current_date - days, kg, 'scale', now() - make_interval(days => days),
  '00000000-0000-4000-8000-000000000001'
from (values
  (1, '01', 40, 505.0), (2, '01', 5, 512.5), (3, '04', 10, 338.0), (4, '05', 3, 121.5)
) as w (n, animal, days, kg);
