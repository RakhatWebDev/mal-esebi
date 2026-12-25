-- Creating a farm, joining it by code, moving to another phone.
--
-- The functions run with the rights of the database owner, so each one checks
-- the caller itself.

-- No 0, 1, I and O: codes are read aloud and typed by hand.
create function private.random_code(length integer) returns text
language sql volatile set search_path = '' as $$
  select string_agg(
    substr('23456789ABCDEFGHJKLMNPQRSTUVWXYZ', 1 + get_byte(extensions.gen_random_bytes(1), 0) % 32, 1), ''
  ) from generate_series(1, length)
$$;

-- Turns what a person typed into a code: capital letters without spaces and
-- dashes, and Latin letters instead of the Cyrillic ones that look the same.
create function private.clean_code(typed text) returns text
language sql immutable set search_path = '' as $$
  select regexp_replace(
    upper(translate(typed, 'АВСЕНКМРТХУавсенкмртху', 'ABCEHKMPTXYABCEHKMPTXY')),
    '[^A-Z0-9]', '', 'g'
  )
$$;

-- Registers the farm that the phone has made. Safe to repeat when the answer
-- was lost on the way.
create function public.create_farm(
  p_id uuid,
  p_name text,
  p_region text default 'ЗКО, Казталовский р-н',
  p_display_name text default null
) returns public.farms
language plpgsql security definer set search_path = '' as $$
declare
  farm public.farms;
begin
  if coalesce(btrim(p_name), '') = '' then
    raise exception 'A farm needs a name' using errcode = 'check_violation';
  end if;
  loop
    insert into public.farms (id, name, region, join_code)
      values (p_id, btrim(p_name), p_region, private.random_code(6))
      on conflict do nothing
      returning * into farm;
    if found then
      insert into public.farm_members (farm_id, user_id, role, display_name)
        values (p_id, auth.uid(), 'owner', nullif(btrim(p_display_name), ''));
      return farm;
    end if;

    select * into farm from public.farms where id = p_id;
    if found then
      if p_id in (select private.my_own_farms()) then
        return farm;
      end if;
      raise exception 'This farm belongs to someone else' using errcode = 'insufficient_privilege';
    end if;
    -- Another farm has the same code: try the next one.
  end loop;
end
$$;

create table private.wrong_codes (
  user_id uuid not null references auth.users (id) on delete cascade,
  tried_at timestamptz not null default now()
);
create index wrong_codes_user on private.wrong_codes (user_id, tried_at);

-- Returns the farm, or no rows when the code is wrong. A wrong code is not an
-- exception, because an exception would also undo the record of the attempt.
create function public.join_farm(p_code text, p_display_name text default null)
returns setof public.farms
language plpgsql security definer set search_path = '' as $$
declare
  farm public.farms;
begin
  -- One attempt at a time, or parallel requests would pass the limit.
  perform pg_advisory_xact_lock(hashtextextended('join_farm' || auth.uid(), 0));
  delete from private.wrong_codes where tried_at < now() - interval '1 hour';
  if (select count(*) from private.wrong_codes where user_id = auth.uid()) >= 10 then
    -- The API answers with HTTP status 429.
    raise exception 'Too many wrong codes, try again in an hour' using errcode = 'PT429';
  end if;

  select * into farm from public.farms where join_code = private.clean_code(p_code);
  if not found then
    insert into private.wrong_codes (user_id) values (auth.uid());
    return;
  end if;

  insert into public.farm_members (farm_id, user_id, role, display_name)
    values (farm.id, auth.uid(), 'worker', nullif(btrim(p_display_name), ''))
    on conflict do nothing;
  return next farm;
end
$$;

-- For a code that reached the wrong people. Members stay in the farm.
create function public.change_join_code(p_farm_id uuid) returns text
language plpgsql security definer set search_path = '' as $$
declare
  code text;
begin
  if p_farm_id not in (select private.my_own_farms()) then
    raise exception 'Only the owner can change the code' using errcode = 'insufficient_privilege';
  end if;
  loop
    code := private.random_code(6);
    begin
      update public.farms set join_code = code where id = p_farm_id;
      return code;
    exception when unique_violation then
      -- Another farm has this code: try the next one.
    end;
  end loop;
end
$$;

-- An anonymous sign-in lives only on its phone. The key moves the farms of a
-- lost phone to a new one. Only its hash is stored.
create table private.recovery_keys (
  user_id uuid primary key references auth.users (id) on delete cascade,
  key_hash bytea not null unique,
  created_at timestamptz not null default now()
);

create function private.hash_key(key text) returns bytea
language sql immutable set search_path = '' as $$
  select extensions.digest(private.clean_code(key), 'sha256')
$$;

-- 26 characters are 130 random bits, so guessing is hopeless and there is no
-- limit on attempts. The previous key of the user stops working.
create function public.create_recovery_key() returns text
language plpgsql security definer set search_path = '' as $$
declare
  key text := private.random_code(26);
begin
  insert into private.recovery_keys (user_id, key_hash)
    values (auth.uid(), private.hash_key(key))
    on conflict (user_id) do update set key_hash = excluded.key_hash, created_at = now();
  return key;
end
$$;

-- Returns the farms that moved, or no rows when the key is wrong. The old phone
-- loses access. The key stays valid, because it may be printed on paper.
create function public.use_recovery_key(p_key text) returns setof public.farms
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  old_user uuid;
begin
  select user_id into old_user from private.recovery_keys
    where key_hash = private.hash_key(p_key) for update;
  if not found then
    return;
  end if;

  if old_user <> me then
    insert into public.farm_members (farm_id, user_id, role, display_name, created_at)
      select farm_id, me, role, display_name, created_at
        from public.farm_members where user_id = old_user
      on conflict (farm_id, user_id) do update set role = 'owner' where excluded.role = 'owner';
    delete from public.farm_members where user_id = old_user;
    delete from private.recovery_keys where user_id = me;
    update private.recovery_keys set user_id = me where user_id = old_user;
  end if;

  return query select * from public.farms where id in (select private.my_farms());
end
$$;

revoke execute on function
  public.create_farm, public.join_farm, public.change_join_code,
  public.create_recovery_key, public.use_recovery_key
  from public, anon;
revoke execute on function private.random_code, private.clean_code, private.hash_key from public;
