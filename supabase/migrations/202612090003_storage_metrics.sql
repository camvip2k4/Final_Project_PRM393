insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values
('restaurant-media','restaurant-media',true,52428800,array['image/jpeg','image/png','image/webp','video/mp4','video/webm','video/quicktime']),
('review-media','review-media',false,52428800,array['image/jpeg','image/png','image/webp','video/mp4','video/webm','video/quicktime']),
('avatars','avatars',true,5242880,array['image/jpeg','image/png','image/webp']);

create function private.read_review_object(p_name text) returns boolean language sql stable security definer set search_path='' as $$
  select exists(select 1 from public.review_images where image_url=p_name and private.read_review(review_id))
    or exists(select 1 from public.review_videos where (video_url=p_name or thumbnail_url=p_name) and private.read_review(review_id))
$$;
create function private.locked_review_object(p_name text) returns boolean language sql stable security definer set search_path='' as $$
  select exists(select 1 from public.review_images i join public.reviews r on r.id=i.review_id where i.image_url=p_name and r.status<>'pending')
    or exists(select 1 from public.review_videos v join public.reviews r on r.id=v.review_id where (v.video_url=p_name or v.thumbnail_url=p_name) and r.status<>'pending')
$$;
create function private.owner_upload() returns boolean language sql stable security definer set search_path='' as $$
  select exists(select 1 from public.profiles where id=auth.uid() and is_active and role in ('shop_owner','admin'))
$$;
revoke all on function private.read_review_object(text),private.locked_review_object(text),private.owner_upload() from public;
grant execute on function private.read_review_object(text) to anon,authenticated;
grant execute on function private.locked_review_object(text),private.owner_upload() to authenticated;
create policy media_public_read on storage.objects for select using(bucket_id in ('restaurant-media','avatars'));
create policy media_public_insert on storage.objects for insert to authenticated with check(
  split_part(name,'/',1)=auth.uid()::text and name !~ '(^|/)\.\.(/|$)' and
  ((bucket_id='restaurant-media' and private.owner_upload()) or (bucket_id='avatars' and private.active_user())));
create policy media_public_update on storage.objects for update to authenticated using(
  split_part(name,'/',1)=auth.uid()::text and ((bucket_id='restaurant-media' and private.owner_upload()) or (bucket_id='avatars' and private.active_user()))) with check(
  split_part(name,'/',1)=auth.uid()::text and name !~ '(^|/)\.\.(/|$)' and ((bucket_id='restaurant-media' and private.owner_upload()) or (bucket_id='avatars' and private.active_user())));
create policy media_public_delete on storage.objects for delete to authenticated using(
  (split_part(name,'/',1)=auth.uid()::text and ((bucket_id='restaurant-media' and private.owner_upload()) or (bucket_id='avatars' and private.active_user())))
  or (bucket_id in ('restaurant-media','avatars') and private.is_admin()));
create policy review_objects_read on storage.objects for select using(bucket_id='review-media' and (
  (split_part(name,'/',1)=auth.uid()::text and private.active_user()) or private.is_admin() or private.read_review_object(name)));
create policy review_objects_insert on storage.objects for insert to authenticated with check(
  bucket_id='review-media' and private.active_user() and split_part(name,'/',1)=auth.uid()::text and name !~ '(^|/)\.\.(/|$)');
-- Review uploads are immutable: use a fresh UUID filename instead of overwriting evidence.
create policy review_objects_delete on storage.objects for delete to authenticated using(bucket_id='review-media' and (
  (private.active_user() and split_part(name,'/',1)=auth.uid()::text and not private.locked_review_object(name)) or private.is_admin()));

create table public.site_metrics (
  id boolean primary key default true check(id), total_visits bigint not null default 0 check(total_visits>=0)
);
insert into public.site_metrics(id) values(true);
create table private.app_visits (
  user_id uuid not null references public.profiles(id) on delete cascade,
  visit_date date not null, primary key(user_id,visit_date)
);
alter table public.site_metrics enable row level security;
alter table private.app_visits enable row level security;
revoke all on public.site_metrics from anon,authenticated;
create policy metrics_admin on public.site_metrics for select to authenticated using(private.is_admin());
grant select on public.site_metrics to authenticated;
create function public.track_app_visit() returns void language plpgsql security definer set search_path='' as $$
begin
  perform private.require_active();
  insert into private.app_visits values(auth.uid(),(now() at time zone 'Asia/Saigon')::date) on conflict do nothing;
  if found then update public.site_metrics set total_visits=total_visits+1 where id; end if;
end $$;
revoke all on function public.track_app_visit() from public;
grant execute on function public.track_app_visit() to authenticated;

create function private.helpful_aggregate() returns trigger language plpgsql security definer set search_path='' as $$
begin
  update public.reviews set helpful_count=(select count(*) from public.review_helpful where review_id=coalesce(new.review_id,old.review_id)) where id=coalesce(new.review_id,old.review_id);
  return null;
end $$;
create trigger helpful_aggregate after insert or delete on public.review_helpful for each row execute function private.helpful_aggregate();
revoke all on function private.helpful_aggregate() from public;
