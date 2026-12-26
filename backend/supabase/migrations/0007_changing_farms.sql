-- A phone that would lose records in another farm asks with its present farm in
-- p_only_farm. It learns whose code this is, and the person gets into the other
-- farm only after they have decided.
drop function public.join_farm(text, text);
create function public.join_farm(
  p_code text,
  p_display_name text default null,
  p_only_farm uuid default null
) returns setof public.farms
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

  if p_only_farm is null or p_only_farm = farm.id then
    insert into public.farm_members (farm_id, user_id, role, display_name)
      values (farm.id, auth.uid(), 'worker', nullif(btrim(p_display_name), ''))
      on conflict do nothing;
  end if;
  return next farm;
end
$$;

revoke execute on function public.join_farm from public, anon;

-- A person can be in several farms: a worker who went to another one stays a
-- member of the first. A phone opens only one, so the farm that the lost phone
-- entered last comes first. Farms of the new phone are not among them: the key
-- says nothing about those.
create or replace function public.use_recovery_key(p_key text) returns setof public.farms
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  old_user uuid;
  farms_of_key uuid[];
begin
  select user_id into old_user from private.recovery_keys
    where key_hash = private.hash_key(p_key) for update;
  if not found then
    return;
  end if;

  select array_agg(farm_id order by created_at desc, farm_id) into farms_of_key
    from public.farm_members where user_id = old_user;

  if old_user <> me then
    insert into public.farm_members (farm_id, user_id, role, display_name, created_at)
      select farm_id, me, role, display_name, created_at
        from public.farm_members where user_id = old_user
      on conflict (farm_id, user_id) do update set role = 'owner' where excluded.role = 'owner';
    delete from public.farm_members where user_id = old_user;
    delete from private.recovery_keys where user_id = me;
    update private.recovery_keys set user_id = me where user_id = old_user;
  end if;

  return query select * from public.farms where id = any(farms_of_key)
    order by array_position(farms_of_key, id);
end
$$;
