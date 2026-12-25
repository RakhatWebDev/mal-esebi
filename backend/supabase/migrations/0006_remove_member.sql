-- For a worker who has left. The code changes too, or they could come back with
-- the old one. Returns the code that is valid now. Safe to repeat when the
-- answer was lost on the way: someone who is not a member changes nothing.
create function public.remove_member(p_farm_id uuid, p_user_id uuid) returns text
language plpgsql security definer set search_path = '' as $$
begin
  if p_farm_id not in (select private.my_own_farms()) then
    raise exception 'Only the owner can remove a member' using errcode = 'insufficient_privilege';
  end if;
  if p_user_id = auth.uid() then
    raise exception 'The owner cannot leave the farm' using errcode = 'check_violation';
  end if;
  delete from public.farm_members where farm_id = p_farm_id and user_id = p_user_id;
  if found then
    return public.change_join_code(p_farm_id);
  end if;
  return (select join_code from public.farms where id = p_farm_id);
end
$$;

revoke execute on function public.remove_member from public, anon;
