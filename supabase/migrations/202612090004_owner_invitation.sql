create function public.provision_invited_owner(p_actor_id uuid,p_user_id uuid) returns void language plpgsql security definer set search_path='' as $$
begin
  if not exists(select 1 from public.profiles where id=p_actor_id and role='admin' and is_active) then
    raise exception 'Active admin required' using errcode='42501';
  end if;
  update public.profiles set role='shop_owner' where id=p_user_id and role='customer' and is_active;
  if not found then raise exception 'Invited account not provisionable' using errcode='42501'; end if;
end $$;
revoke all on function public.provision_invited_owner(uuid,uuid) from public,anon,authenticated;
grant execute on function public.provision_invited_owner(uuid,uuid) to service_role;
