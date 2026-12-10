create function private.require_active() returns void language plpgsql security definer set search_path='' as $$
begin
  if not private.active_user() then raise exception 'Account unavailable' using errcode='42501'; end if;
end $$;
create function private.require_admin() returns void language plpgsql security definer set search_path='' as $$
begin
  if not private.is_admin() then raise exception 'Admin required' using errcode='42501'; end if;
end $$;

-- Same validator runs at submission and approval; SQL constraints remain authoritative.
create function private.validate_restaurant_data(p_data jsonb) returns void language plpgsql set search_path='' as $$
declare v jsonb; c bigint[]; r public.restaurants;
begin
  if p_data is null or jsonb_typeof(p_data)<>'object' or octet_length(p_data::text)>200000 then
    raise exception 'Invalid restaurant payload' using errcode='22023';
  end if;
  if exists(select 1 from jsonb_object_keys(p_data) k where k not in (
    'id','name','slug','description','address','latitude','longitude','phone','open_time','close_time','open_days','meal_periods',
    'price_min','price_max','google_maps_url','avatar_url','category_ids','dishes','images','owner_id','is_active','is_verified')) then
    raise exception 'Unknown restaurant field' using errcode='22023';
  end if;
  if exists(select 1 from jsonb_each(p_data) e where e.key in ('id','name','slug','description','address','latitude','longitude','phone','open_time','close_time','open_days','meal_periods','price_min','price_max','is_active','is_verified') and e.value='null'::jsonb) then
    raise exception 'Required/defaulted fields cannot be explicit null' using errcode='22023';
  end if;
  r=jsonb_populate_record(null::public.restaurants,p_data);
  if r.name is null or length(trim(r.name)) not between 1 and 160 or r.address is null or length(trim(r.address)) not between 1 and 500
    or r.latitude is null or not (r.latitude between -90 and 90) or r.longitude is null or not (r.longitude between -180 and 180)
    or (r.slug is not null and r.slug !~ '^[a-z0-9]+(-[a-z0-9]+)*$')
    or coalesce(length(r.description),0)>10000 or coalesce(length(r.phone),0)>30
    or coalesce(r.price_min,0)<0 or coalesce(r.price_max,0)<coalesce(r.price_min,0)
    or (r.avatar_url is not null and r.avatar_url !~ '^https://')
    or (r.google_maps_url is not null and r.google_maps_url !~ '^https://') then
    raise exception 'Invalid restaurant fields' using errcode='22023';
  end if;
  if r.open_days is not null and (cardinality(r.open_days) not between 1 and 7 or not r.open_days <@ array[1,2,3,4,5,6,7] or array_position(r.open_days,null) is not null) then
    raise exception 'Invalid open_days (ISO weekday 1..7)' using errcode='22023';
  end if;
  if r.meal_periods is not null and (cardinality(r.meal_periods) not between 1 and 5 or not r.meal_periods <@ array['breakfast','lunch','dinner','late_night','all_day']::text[] or array_position(r.meal_periods,null) is not null) then
    raise exception 'Invalid meal_periods' using errcode='22023';
  end if;
  if p_data ? 'category_ids' then
    if jsonb_typeof(p_data->'category_ids') is distinct from 'array' or jsonb_array_length(p_data->'category_ids') not between 1 and 20 then
      raise exception 'category_ids must contain 1..20 active categories' using errcode='22023';
    end if;
    c=array(select value::bigint from jsonb_array_elements_text(p_data->'category_ids'));
    if array_position(c,null) is not null or cardinality(c)<>(select count(distinct x) from unnest(c) x)
      or exists(select 1 from unnest(c) x where not exists(select 1 from public.categories where id=x and is_active)) then
      raise exception 'Invalid or duplicate categories' using errcode='22023';
    end if;
  end if;
  if p_data ? 'dishes' then
    if jsonb_typeof(p_data->'dishes') is distinct from 'array' or jsonb_array_length(p_data->'dishes')>100 then raise exception 'Invalid dishes' using errcode='22023'; end if;
    for v in select value from jsonb_array_elements(p_data->'dishes') loop
      if jsonb_typeof(v)<>'object' or v->>'name' is null or length(trim(v->>'name')) not between 1 and 160
        or v->>'price' is null or (v->>'price')::numeric<0 or (v->>'price')::numeric>9999999999.99
        or coalesce(length(v->>'description'),0)>5000
        or (v->>'thumbnail_url' is not null and v->>'thumbnail_url' !~ '^https://')
        or exists(select 1 from jsonb_object_keys(v) k where k not in ('name','description','price','thumbnail_url','is_signature','is_available','sort_order')) then
        raise exception 'Invalid dish' using errcode='22023';
      end if;
      perform (v->>'is_signature')::boolean,(v->>'is_available')::boolean,(v->>'sort_order')::integer;
    end loop;
  end if;
  if p_data ? 'images' then
    if jsonb_typeof(p_data->'images') is distinct from 'array' or jsonb_array_length(p_data->'images')>30 then raise exception 'Invalid images' using errcode='22023'; end if;
    for v in select value from jsonb_array_elements(p_data->'images') loop
      if jsonb_typeof(v)<>'object' or v->>'image_url' is null or v->>'image_url' !~ '^https://'
        or coalesce(v->>'image_type','food') not in ('food','exterior','interior','menu') or coalesce(length(v->>'caption'),0)>500
        or exists(select 1 from jsonb_object_keys(v) k where k not in ('image_url','image_type','caption','sort_order')) then
        raise exception 'Invalid image' using errcode='22023';
      end if;
      perform (v->>'sort_order')::integer;
    end loop;
  end if;
end $$;

create function private.write_restaurant(p_data jsonb,p_category_ids bigint[],p_owner uuid,p_admin boolean) returns uuid
language plpgsql security definer set search_path='' as $$
declare r public.restaurants; v jsonb; v_id uuid; v_data jsonb;
begin
  if p_category_ids is null or cardinality(p_category_ids) not between 1 and 20 then raise exception 'category_ids required' using errcode='22023'; end if;
  perform private.validate_restaurant_data(p_data || jsonb_build_object('category_ids',p_category_ids));
  if not p_admin and p_data ?| array['owner_id','is_active','is_verified'] then raise exception 'Protected restaurant fields' using errcode='42501'; end if;
  if p_data ? 'id' then
    select * into r from public.restaurants where id=(p_data->>'id')::uuid for update;
    if not found then raise exception 'Restaurant not found' using errcode='P0002'; end if;
    if not p_admin and not private.manages(r.id) then raise exception 'Not restaurant owner' using errcode='42501'; end if;
  else
    if not p_admin and not exists(select 1 from public.profiles where id=auth.uid() and is_active and role='shop_owner') then
      raise exception 'Shop owner or admin required' using errcode='42501';
    end if;
    r.id=gen_random_uuid(); r.owner_id=case when p_admin then p_owner else auth.uid() end; r.is_active=true; r.is_verified=false;
    r.open_time='08:00'; r.close_time='22:00'; r.open_days=array[1,2,3,4,5,6,7]; r.meal_periods=array['all_day'];
    r.price_min=0; r.price_max=0; r.description=''; r.phone=''; r.avg_rating=0; r.total_reviews=0; r.view_count=0;
    r.created_at=now(); r.updated_at=now();
  end if;
  v_data=p_data-array['category_ids','dishes','images'];
  r=jsonb_populate_record(r,v_data);
  r.slug=coalesce(r.slug,'quan-'||replace(r.id::text,'-',''));
  if r.owner_id is not null and not exists(select 1 from public.profiles where id=r.owner_id and is_active and role in ('shop_owner','admin')) then
    raise exception 'Owner must be an active shop_owner/admin' using errcode='22023';
  end if;
  insert into public.restaurants select (r).* on conflict(id) do update set
    name=excluded.name,slug=excluded.slug,description=excluded.description,address=excluded.address,latitude=excluded.latitude,longitude=excluded.longitude,
    phone=excluded.phone,open_time=excluded.open_time,close_time=excluded.close_time,open_days=excluded.open_days,meal_periods=excluded.meal_periods,
    price_min=excluded.price_min,price_max=excluded.price_max,google_maps_url=excluded.google_maps_url,avatar_url=excluded.avatar_url,
    owner_id=excluded.owner_id,is_active=excluded.is_active,is_verified=excluded.is_verified;
  v_id=r.id;
  delete from public.restaurant_categories where restaurant_id=v_id;
  insert into public.restaurant_categories select v_id,unnest(p_category_ids);
  -- Menu updates use dishes CRUD to preserve IDs/review links. Nested dishes only create new restaurants.
  if p_data ? 'id' and p_data ? 'dishes' then raise exception 'Edit existing menu with dishes CRUD' using errcode='22023'; end if;
  if p_data ? 'dishes' then
    for v in select value from jsonb_array_elements(p_data->'dishes') loop
      insert into public.dishes(restaurant_id,name,description,price,thumbnail_url,is_signature,is_available,sort_order)
      values(v_id,v->>'name',v->>'description',(v->>'price')::numeric,v->>'thumbnail_url',coalesce((v->>'is_signature')::boolean,false),coalesce((v->>'is_available')::boolean,true),coalesce((v->>'sort_order')::integer,0));
    end loop;
  end if;
  if p_data ? 'images' then
    delete from public.restaurant_images where restaurant_id=v_id;
    for v in select value from jsonb_array_elements(p_data->'images') loop
      insert into public.restaurant_images(restaurant_id,image_url,image_type,caption,sort_order)
      values(v_id,v->>'image_url',coalesce(v->>'image_type','food'),v->>'caption',coalesce((v->>'sort_order')::integer,0));
    end loop;
  end if;
  return v_id;
end $$;
create function public.upsert_restaurant(p_data jsonb,p_category_ids bigint[]) returns uuid language plpgsql security definer set search_path='' as $$
begin
  perform private.require_active();
  return private.write_restaurant(p_data,p_category_ids,null,private.is_admin());
end $$;
create function public.submit_restaurant_request(p_request_data jsonb) returns uuid language plpgsql security definer set search_path='' as $$
declare v_id uuid;
begin
  perform private.require_active();
  if p_request_data is null or not (p_request_data ?& array['category_ids','dishes','images']) or p_request_data ?| array['id','owner_id','is_active','is_verified'] then
    raise exception 'category_ids, dishes and images required; protected fields forbidden' using errcode='22023';
  end if;
  perform private.validate_restaurant_data(p_request_data);
  insert into public.restaurant_requests(user_id,request_data) values(auth.uid(),p_request_data) returning id into v_id;
  return v_id;
end $$;
create function public.moderate_restaurant_request(p_request_id uuid,p_approve boolean,p_reason text default null) returns uuid language plpgsql security definer set search_path='' as $$
declare r public.restaurant_requests; v_id uuid;
begin
  perform private.require_admin();
  if p_approve is null then raise exception 'p_approve required' using errcode='22023'; end if;
  select * into r from public.restaurant_requests where id=p_request_id for update;
  if not found or r.status<>'pending' then raise exception 'Pending request not found' using errcode='22023'; end if;
  if p_approve then
    if not exists(select 1 from public.profiles where id=r.user_id and is_active) then raise exception 'Request owner blocked' using errcode='42501'; end if;
    update public.profiles set role='shop_owner' where id=r.user_id and role='customer';
    v_id=private.write_restaurant(r.request_data,array(select value::bigint from jsonb_array_elements_text(r.request_data->'category_ids')),r.user_id,true);
  elsif nullif(trim(p_reason),'') is null then raise exception 'Rejection reason required' using errcode='22023';
  end if;
  update public.restaurant_requests set status=case when p_approve then 'approved' else 'rejected' end,reject_reason=case when p_approve then null else p_reason end where id=r.id;
  return v_id;
end $$;
create function public.moderate_review(p_review_id uuid,p_status text,p_reason text default null) returns void language plpgsql security definer set search_path='' as $$
begin
  perform private.require_admin();
  if p_status is null or p_status not in ('pending','approved','rejected') or (p_status='rejected' and nullif(trim(p_reason),'') is null) then raise exception 'Invalid moderation' using errcode='22023'; end if;
  update public.reviews set status=p_status,reject_reason=case when p_status='rejected' then p_reason else null end where id=p_review_id;
  if not found then raise exception 'Review not found' using errcode='P0002'; end if;
end $$;
create function public.reply_to_review(p_review_id uuid,p_reply text) returns void language plpgsql security definer set search_path='' as $$
declare r public.reviews;
begin
  perform private.require_active();
  if p_reply is null or length(trim(p_reply)) not between 1 and 5000 then raise exception 'Invalid reply' using errcode='22023'; end if;
  select * into r from public.reviews where id=p_review_id for update;
  if not found or r.status<>'approved' or not private.manages(r.restaurant_id) then raise exception 'Review unavailable' using errcode='42501'; end if;
  update public.reviews set owner_reply=trim(p_reply),owner_reply_at=now() where id=r.id;
end $$;
create function public.toggle_review_helpful(p_review_id uuid) returns boolean language plpgsql security definer set search_path='' as $$
declare v_added boolean;
begin
  perform private.require_active();
  perform 1 from public.reviews where id=p_review_id and status='approved' and private.public_restaurant(restaurant_id) for update;
  if not found then raise exception 'Approved review not found' using errcode='22023'; end if;
  delete from public.review_helpful where review_id=p_review_id and user_id=auth.uid();
  v_added=not found;
  if v_added then insert into public.review_helpful values(p_review_id,auth.uid()); end if;
  update public.reviews set helpful_count=(select count(*) from public.review_helpful where review_id=p_review_id) where id=p_review_id;
  return v_added;
end $$;
create function public.track_restaurant_visit(p_restaurant_id uuid) returns void language plpgsql security definer set search_path='' as $$
begin
  perform private.require_active();
  if not private.public_restaurant(p_restaurant_id) then raise exception 'Restaurant unavailable' using errcode='22023'; end if;
  insert into public.restaurant_visits(restaurant_id,user_id) values(p_restaurant_id,auth.uid()) on conflict do nothing;
  if found then update public.restaurants set view_count=view_count+1 where id=p_restaurant_id; end if;
end $$;
create function public.admin_set_user(p_user_id uuid,p_role text,p_is_active boolean) returns void language plpgsql security definer set search_path='' as $$
begin
  -- Global transaction lock prevents two admins concurrently removing the last admin.
  perform pg_advisory_xact_lock(76123001);
  perform private.require_admin();
  if p_role is null or p_role not in ('customer','shop_owner','admin') or p_is_active is null then raise exception 'Invalid role/state' using errcode='22023'; end if;
  if p_user_id=auth.uid() and (p_role<>'admin' or not p_is_active) then raise exception 'Self lockout forbidden' using errcode='42501'; end if;
  if exists(select 1 from public.profiles where id=p_user_id and role='admin' and is_active)
    and (p_role<>'admin' or not p_is_active) and (select count(*) from public.profiles where role='admin' and is_active)<=1 then
    raise exception 'Last active admin protected' using errcode='42501';
  end if;
  update public.profiles set role=p_role,is_active=p_is_active where id=p_user_id;
  if not found then raise exception 'User not found' using errcode='P0002'; end if;
end $$;

-- Only service_role can acquire/finish a chat turn. Edge verifies auth before calling these.
create function public.begin_food_chat(p_user_id uuid,p_session_id uuid,p_message text) returns jsonb language plpgsql security definer set search_path='' as $$
declare v_lease uuid=gen_random_uuid(); v_session uuid=p_session_id; v_now timestamptz=clock_timestamp(); limits private.chat_rate_limits;
begin
  if p_message is null or length(trim(p_message)) not between 1 and 2000 then raise exception 'Invalid message' using errcode='22023'; end if;
  if not exists(select 1 from public.profiles where id=p_user_id and is_active) then raise exception 'Account unavailable' using errcode='42501'; end if;
  insert into private.chat_rate_limits(user_id,window_start,request_count) values(p_user_id,v_now,0) on conflict do nothing;
  select * into limits from private.chat_rate_limits where user_id=p_user_id for update;
  if limits.lease_until>v_now then raise exception 'CHAT_BUSY' using errcode='P0001'; end if;
  if limits.window_start<=v_now-interval '1 minute' then limits.window_start=v_now; limits.request_count=0; end if;
  if limits.request_count>=10 then raise exception 'CHAT_RATE_LIMIT' using errcode='P0001'; end if;
  if v_session is not null and not exists(select 1 from public.chat_sessions where id=v_session and user_id=p_user_id) then raise exception 'Session unavailable' using errcode='42501'; end if;
  if v_session is null then
    insert into public.chat_sessions(user_id,title) values(p_user_id,left(trim(p_message),100)) returning id into v_session;
  end if;
  update private.chat_rate_limits set window_start=limits.window_start,request_count=limits.request_count+1,lease_id=v_lease,lease_until=v_now+interval '45 seconds' where user_id=p_user_id;
  return jsonb_build_object('session_id',v_session,'lease_id',v_lease);
end $$;
create function public.finish_food_chat(p_user_id uuid,p_session_id uuid,p_lease_id uuid,p_message text,p_reply text,p_restaurant_ids uuid[]) returns void language plpgsql security definer set search_path='' as $$
begin
  perform 1 from private.chat_rate_limits where user_id=p_user_id and lease_id=p_lease_id and lease_until>clock_timestamp() for update;
  if not found or not exists(select 1 from public.profiles where id=p_user_id and is_active) or not exists(select 1 from public.chat_sessions where id=p_session_id and user_id=p_user_id) then raise exception 'Chat lease/session unavailable' using errcode='42501'; end if;
  if p_message is null or length(trim(p_message)) not between 1 and 2000 or p_reply is null or length(trim(p_reply)) not between 1 and 6000
    or p_restaurant_ids is null or cardinality(p_restaurant_ids)>5 or array_position(p_restaurant_ids,null) is not null
    or exists(select 1 from unnest(p_restaurant_ids) x where not private.public_restaurant(x)) then raise exception 'Invalid chat result' using errcode='22023'; end if;
  insert into public.chat_messages(session_id,role,content,restaurant_ids,created_at) values
    (p_session_id,'user',p_message,'{}',clock_timestamp()),
    (p_session_id,'assistant',p_reply,p_restaurant_ids,clock_timestamp()+interval '1 microsecond');
  update private.chat_rate_limits set lease_id=null,lease_until=null where user_id=p_user_id and lease_id=p_lease_id;
end $$;
create function public.cancel_food_chat(p_user_id uuid,p_lease_id uuid) returns void language sql security definer set search_path='' as $$
  update private.chat_rate_limits set lease_id=null,lease_until=null where user_id=p_user_id and lease_id=p_lease_id
$$;
revoke all on all functions in schema private from public;
revoke all on function public.upsert_restaurant(jsonb,bigint[]),public.submit_restaurant_request(jsonb),public.moderate_restaurant_request(uuid,boolean,text),public.moderate_review(uuid,text,text),public.reply_to_review(uuid,text),public.toggle_review_helpful(uuid),public.track_restaurant_visit(uuid),public.admin_set_user(uuid,text,boolean),public.begin_food_chat(uuid,uuid,text),public.finish_food_chat(uuid,uuid,uuid,text,text,uuid[]),public.cancel_food_chat(uuid,uuid) from public,anon,authenticated;
grant execute on function public.upsert_restaurant(jsonb,bigint[]),public.submit_restaurant_request(jsonb),public.moderate_restaurant_request(uuid,boolean,text),public.moderate_review(uuid,text,text),public.reply_to_review(uuid,text),public.toggle_review_helpful(uuid),public.track_restaurant_visit(uuid),public.admin_set_user(uuid,text,boolean) to authenticated;
grant execute on function public.begin_food_chat(uuid,uuid,text),public.finish_food_chat(uuid,uuid,uuid,text,text,uuid[]),public.cancel_food_chat(uuid,uuid) to service_role;
