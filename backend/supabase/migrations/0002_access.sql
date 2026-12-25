-- Who can read and change what.
--
-- A phone works as the role `authenticated`, also when the sign-in is anonymous.
-- Everything is closed first, then opened table by table. sync_push and
-- sync_pull should run with the rights of the caller, so that these rules hold
-- there as well.

revoke all on all tables in schema public from anon, authenticated;

-- Helpers that the API does not expose.
create schema private;
grant usage on schema private to authenticated;

-- Security definer: a policy on farm_members that reads farm_members would
-- otherwise call itself.
create function private.my_farms() returns setof uuid
language sql stable security definer set search_path = '' as $$
  select farm_id from public.farm_members where user_id = (select auth.uid())
$$;

create function private.my_own_farms() returns setof uuid
language sql stable security definer set search_path = '' as $$
  select farm_id from public.farm_members
    where user_id = (select auth.uid()) and role = 'owner'
$$;

-- Farms are created with create_farm. The code changes only with
-- change_join_code, so join_code is not in the list of columns.
grant select, delete on public.farms to authenticated;
grant update (name, region, settings, field_ts) on public.farms to authenticated;
create policy farms_read on public.farms for select to authenticated
  using (id in (select private.my_farms()));
create policy farms_edit on public.farms for update to authenticated
  using (id in (select private.my_farms()));
create policy farms_delete on public.farms for delete to authenticated
  using (id in (select private.my_own_farms()));

-- Members change only through the functions in 0003_membership.sql.
grant select on public.farm_members to authenticated;
create policy farm_members_read on public.farm_members for select to authenticated
  using (farm_id in (select private.my_farms()));

-- No update of id and farm_id: moving an animal to a farm of one's own would be
-- a way around the ban on deleting it.
grant select, insert on public.animals to authenticated;
grant update (
  tag, species, sex, breed, birth_date, birth_approx, mother_tag, inzh, purchase_date, sale_date,
  breeding_status, photo_id, avatar, notes, is_example, tag_conflict, deleted_at, field_ts,
  updated_at, updated_by
) on public.animals to authenticated;
create policy animals_read on public.animals for select to authenticated
  using (farm_id in (select private.my_farms()));
create policy animals_add on public.animals for insert to authenticated
  with check (farm_id in (select private.my_farms()) and updated_by = (select auth.uid()));
create policy animals_edit on public.animals for update to authenticated
  using (farm_id in (select private.my_farms()))
  with check (farm_id in (select private.my_farms()) and updated_by = (select auth.uid()));

-- A policy cannot compare the old row with the new one, so this is a trigger.
-- Without a signed-in user it is the server itself.
create function private.only_owner_deletes_animals() returns trigger
language plpgsql set search_path = '' as $$
begin
  if auth.uid() is not null and new.farm_id not in (select private.my_own_farms()) then
    raise exception 'Only the owner of the farm can delete an animal'
      using errcode = 'insufficient_privilege';
  end if;
  return new;
end
$$;
create trigger animals_only_owner_deletes before update on public.animals
  for each row when (old.deleted_at is distinct from new.deleted_at)
  execute function private.only_owner_deletes_animals();

grant select, insert on public.weighings to authenticated;
grant update (deleted_at) on public.weighings to authenticated;
create policy weighings_read on public.weighings for select to authenticated
  using (farm_id in (select private.my_farms()));
create policy weighings_add on public.weighings for insert to authenticated
  with check (farm_id in (select private.my_farms()) and created_by = (select auth.uid()));
create policy weighings_delete on public.weighings for update to authenticated
  using (farm_id in (select private.my_farms()));

grant select, insert on public.photos to authenticated;
grant update (deleted_at, storage_path) on public.photos to authenticated;
create policy photos_read on public.photos for select to authenticated
  using (farm_id in (select private.my_farms()));
create policy photos_add on public.photos for insert to authenticated
  with check (farm_id in (select private.my_farms()));
create policy photos_edit on public.photos for update to authenticated
  using (farm_id in (select private.my_farms()));

grant select, insert on public.hay_config to authenticated;
grant update (days_on_hay, stock_t, norms, field_ts) on public.hay_config to authenticated;
create policy hay_config_read on public.hay_config for select to authenticated
  using (farm_id in (select private.my_farms()));
create policy hay_config_add on public.hay_config for insert to authenticated
  with check (farm_id in (select private.my_farms()));
create policy hay_config_edit on public.hay_config for update to authenticated
  using (farm_id in (select private.my_farms()));

-- History: added, never rewritten.
grant select, insert on public.op_log to authenticated;
create policy op_log_read on public.op_log for select to authenticated
  using (farm_id in (select private.my_farms()));
create policy op_log_add on public.op_log for insert to authenticated
  with check (farm_id in (select private.my_farms()) and user_id = (select auth.uid()));

-- farm_seq has no grants and no policies: only triggers and the server use it.
