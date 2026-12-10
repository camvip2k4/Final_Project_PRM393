create function private.review_object_exists(p_name text) returns boolean language sql stable security definer set search_path='' as $$
  select exists(select 1 from storage.objects where bucket_id='review-media' and name=p_name)
$$;
revoke all on function private.review_object_exists(text) from public;

create function private.review_media_object_guard() returns trigger language plpgsql security definer set search_path='' as $$
begin
  if tg_table_name='review_images' then
    if not private.review_object_exists(new.image_url) then raise exception 'Upload image before attaching' using errcode='22023'; end if;
  else
    if not private.review_object_exists(new.video_url) or (new.thumbnail_url is not null and not private.review_object_exists(new.thumbnail_url)) then
      raise exception 'Upload video/thumbnail before attaching' using errcode='22023';
    end if;
  end if;
  return new;
end $$;
create trigger review_images_object_guard before insert on public.review_images for each row execute function private.review_media_object_guard();
create trigger review_videos_object_guard before insert on public.review_videos for each row execute function private.review_media_object_guard();
-- A deleted approved object must never be replaced under an already approved metadata path.
drop policy review_objects_insert on storage.objects;
create policy review_objects_insert on storage.objects for insert to authenticated with check(
  bucket_id='review-media' and private.active_user() and split_part(name,'/',1)=auth.uid()::text
  and name !~ '(^|/)\.\.(/|$)' and not private.locked_review_object(name));

-- Review bytes are immutable even while pending. No Storage UPDATE policy exists.
-- Deletion races serialize against metadata attachment using the same path advisory lock.
create function private.lock_review_object() returns trigger language plpgsql security definer set search_path='' as $$
declare v_name text;
begin
  v_name=case when tg_op='DELETE' then old.name else new.name end;
  if (case when tg_op='DELETE' then old.bucket_id else new.bucket_id end)='review-media' then
    perform pg_advisory_xact_lock(hashtextextended(v_name,0));
    if tg_op='DELETE' and (
      exists(select 1 from public.review_images where image_url=v_name)
      or exists(select 1 from public.review_videos where video_url=v_name or thumbnail_url=v_name)
    ) then raise exception 'Detach review metadata before deleting object' using errcode='42501'; end if;
  end if;
  return coalesce(new,old);
end $$;
create trigger review_object_lock before insert or delete on storage.objects for each row execute function private.lock_review_object();
create function private.lock_review_media_path() returns trigger language plpgsql security definer set search_path='' as $$
begin
  if tg_table_name='review_images' then
    perform pg_advisory_xact_lock(hashtextextended(new.image_url,0));
  else
    perform pg_advisory_xact_lock(hashtextextended(new.video_url,0));
    if new.thumbnail_url is not null then perform pg_advisory_xact_lock(hashtextextended(new.thumbnail_url,0)); end if;
  end if;
  return new;
end $$;
create trigger review_images_a_path_lock before insert on public.review_images for each row execute function private.lock_review_media_path();
create trigger review_videos_a_path_lock before insert on public.review_videos for each row execute function private.lock_review_media_path();

create function public.submit_review(p_data jsonb,p_images text[],p_video text default null) returns uuid language plpgsql security definer set search_path='' as $$
declare r public.reviews; v_id uuid; path text;
begin
  perform private.require_active();
  if p_data is null or jsonb_typeof(p_data)<>'object' or octet_length(p_data::text)>30000
    or exists(select 1 from jsonb_object_keys(p_data) k where k not in ('restaurant_id','dish_id','overall_rating','taste_rating','service_rating','ambience_rating','value_rating','content'))
    or p_images is null or cardinality(p_images)>5 or array_position(p_images,null) is not null
    or cardinality(p_images)<>(select count(distinct x) from unnest(p_images) x) then raise exception 'Invalid review payload' using errcode='22023'; end if;
  r=jsonb_populate_record(null::public.reviews,p_data);
  if not private.public_restaurant(r.restaurant_id) then raise exception 'Restaurant unavailable' using errcode='22023'; end if;
  -- Lock before inserting the pending row and all metadata; moderation sees only complete submissions.
  perform 1 from public.restaurants where id=r.restaurant_id for update;
  insert into public.reviews(restaurant_id,dish_id,user_id,overall_rating,taste_rating,service_rating,ambience_rating,value_rating,content)
    values(r.restaurant_id,r.dish_id,auth.uid(),r.overall_rating,r.taste_rating,r.service_rating,r.ambience_rating,r.value_rating,trim(r.content)) returning id into v_id;
  foreach path in array p_images loop
    if split_part(path,'/',1)<>auth.uid()::text then raise exception 'Image ownership required' using errcode='42501'; end if;
    insert into public.review_images(review_id,image_url,sort_order) values(v_id,path,array_position(p_images,path)-1);
  end loop;
  if p_video is not null then
    if split_part(p_video,'/',1)<>auth.uid()::text then raise exception 'Video ownership required' using errcode='42501'; end if;
    insert into public.review_videos(review_id,video_url) values(v_id,p_video);
  end if;
  return v_id;
end $$;
revoke all on function private.review_media_object_guard(),private.lock_review_object(),private.lock_review_media_path() from public;
revoke all on function public.submit_review(jsonb,text[],text) from public,anon;
grant execute on function public.submit_review(jsonb,text[],text) to authenticated;
