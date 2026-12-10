create trigger profiles_updated before update on public.profiles for each row execute function private.touch_updated();
create function private.sync_profile_email() returns trigger language plpgsql security definer set search_path='' as $$
begin update public.profiles set email=new.email where id=new.id; return new; end $$;
create trigger auth_email_updated after update of email on auth.users for each row execute function private.sync_profile_email();

-- Lock parent before changing review state so aggregate writers follow one lock order.
create function private.lock_review_parent() returns trigger language plpgsql security definer set search_path='' as $$
begin
  perform 1 from public.restaurants where id=coalesce(new.restaurant_id,old.restaurant_id) for update;
  return coalesce(new,old);
end $$;
create trigger reviews_parent_lock before insert or update or delete on public.reviews for each row execute function private.lock_review_parent();

-- Serialize media changes and moderation on the same review row. Approved evidence cannot change.
create function private.review_media_guard() returns trigger language plpgsql security definer set search_path='' as $$
declare r public.reviews; n integer;
begin
  select * into r from public.reviews where id=coalesce(new.review_id,old.review_id) for update;
  if not found then return coalesce(new,old); end if; -- parent cascade deletion
  if tg_op='DELETE' then
    if not private.is_admin() and (r.user_id is distinct from auth.uid() or r.status<>'pending' or not private.active_user()) then
      raise exception 'Pending own review required' using errcode='42501';
    end if;
    return old;
  end if;
  if r.user_id is distinct from auth.uid() or r.status<>'pending' or not private.active_user() then
    raise exception 'Pending own review required' using errcode='42501';
  end if;
  if tg_table_name='review_images' then
    select count(*) into n from public.review_images where review_id=r.id;
    if n>=5 then raise exception 'At most 5 review images' using errcode='22023'; end if;
  else
    select count(*) into n from public.review_videos where review_id=r.id;
    if n>=1 then raise exception 'At most 1 review video' using errcode='22023'; end if;
  end if;
  return new;
end $$;
create trigger review_images_guard before insert or delete on public.review_images for each row execute function private.review_media_guard();
create trigger review_videos_guard before insert or delete on public.review_videos for each row execute function private.review_media_guard();
revoke all on function private.sync_profile_email(),private.lock_review_parent(),private.review_media_guard() from public;
