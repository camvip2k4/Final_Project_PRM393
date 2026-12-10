-- Run on a disposable, migrated local Supabase database only:
-- psql "$LOCAL_DATABASE_URL" -v ON_ERROR_STOP=1 -f supabase/tests/policies.sql
-- Test fixtures are transaction-local and always rolled back; no product seed data.
begin;
create function pg_temp.assert_true(v boolean,msg text) returns void language plpgsql as $$
begin if v is distinct from true then raise exception 'Assertion: %',msg; end if; end $$;
create function pg_temp.denied(statement text) returns void language plpgsql as $$
begin
  begin execute statement;
  exception when insufficient_privilege or check_violation or invalid_parameter_value or foreign_key_violation or not_null_violation or unique_violation then return;
  end;
  raise exception 'Expected denial: %',statement;
end $$;
insert into auth.users(id,email,raw_user_meta_data) values
('10000000-0000-4000-8000-000000000001','customer@example.invalid','{"full_name":"Customer","role":"admin"}'),
('10000000-0000-4000-8000-000000000002','owner@example.invalid','{"full_name":"Owner"}'),
('10000000-0000-4000-8000-000000000003','admin@example.invalid','{"full_name":"Admin"}'),
('10000000-0000-4000-8000-000000000004','blocked@example.invalid','{}');
update public.profiles set role='shop_owner' where id='10000000-0000-4000-8000-000000000002';
update public.profiles set role='admin' where id='10000000-0000-4000-8000-000000000003';
update public.profiles set is_active=false where id='10000000-0000-4000-8000-000000000004';
insert into public.categories(id,name,slug) values(999999,'Test category','test-category');
insert into public.restaurants(id,name,slug,address,latitude,longitude,owner_id) values
('20000000-0000-4000-8000-000000000001','Test restaurant','test-restaurant','Test address',21,105,'10000000-0000-4000-8000-000000000002');
insert into public.restaurants(id,name,slug,address,latitude,longitude,is_active) values
('20000000-0000-4000-8000-000000000002','Hidden restaurant','hidden-restaurant','Test address',21,105,false);
select pg_temp.assert_true((select role='customer' from public.profiles where id='10000000-0000-4000-8000-000000000001'),'metadata cannot escalate role');

set local role authenticated;
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000001',true);
select pg_temp.denied($sql$update public.profiles set role='admin' where id=auth.uid()$sql$);
select pg_temp.denied($sql$update public.profiles set is_active=true where id=auth.uid()$sql$);
select pg_temp.denied($sql$update public.restaurants set view_count=999 where id='20000000-0000-4000-8000-000000000001'$sql$);
select pg_temp.denied($sql$select public.admin_set_user(auth.uid(),'admin',true)$sql$);
select pg_temp.denied($sql$select public.begin_food_chat(auth.uid(),null,'Bypass edge')$sql$);
select pg_temp.denied($sql$select public.submit_restaurant_request('{"name":"Q","address":"A","latitude":21,"longitude":105,"category_ids":null,"dishes":[],"images":[]}')$sql$);
select pg_temp.denied($sql$select public.submit_restaurant_request('{"name":"Q","address":"A","latitude":21,"longitude":105,"phone":null,"category_ids":[999999],"dishes":[],"images":[]}')$sql$);
select pg_temp.denied($sql$select public.submit_restaurant_request('{"name":"Q","address":"A","latitude":21,"longitude":105,"category_ids":[999999],"dishes":[],"images":[],"owner_id":"10000000-0000-4000-8000-000000000001"}')$sql$);
select pg_temp.denied($sql$select public.upsert_restaurant('{"id":"20000000-0000-4000-8000-000000000001","name":"Hijack","address":"A","latitude":21,"longitude":105}',array[999999]::bigint[])$sql$);
insert into public.reviews(id,restaurant_id,user_id,overall_rating,content) values
('30000000-0000-4000-8000-000000000001','20000000-0000-4000-8000-000000000001',auth.uid(),5,'Test review content long enough');
select pg_temp.denied($sql$update public.reviews set status='approved' where id='30000000-0000-4000-8000-000000000001'$sql$);
select pg_temp.denied($sql$update public.reviews set owner_reply='Forged' where id='30000000-0000-4000-8000-000000000001'$sql$);
select pg_temp.denied($sql$insert into public.review_images(review_id,image_url) values('30000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000002/stolen.jpg')$sql$);
select pg_temp.denied($sql$insert into public.review_images(review_id,image_url) values('30000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001/late.jpg')$sql$);
insert into storage.objects(bucket_id,name) values('review-media','10000000-0000-4000-8000-000000000001/test.jpg');
insert into public.review_images(review_id,image_url) values('30000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001/test.jpg');
select pg_temp.denied($sql$delete from storage.objects where bucket_id='review-media' and name='10000000-0000-4000-8000-000000000001/test.jpg'$sql$);
select pg_temp.denied($sql$insert into public.reviews(restaurant_id,user_id,overall_rating,content) values('20000000-0000-4000-8000-000000000001',auth.uid(),5,'A second review should fail uniqueness')$sql$);
select public.track_restaurant_visit('20000000-0000-4000-8000-000000000001');
select public.track_restaurant_visit('20000000-0000-4000-8000-000000000001');
select public.track_app_visit(); select public.track_app_visit();
select pg_temp.assert_true((select view_count=1 from public.restaurants where id='20000000-0000-4000-8000-000000000001'),'visits deduplicated');
select public.submit_restaurant_request('{"name":"New restaurant","address":"New address","latitude":21,"longitude":105,"category_ids":[999999],"dishes":[{"name":"Dish","price":20000}],"images":[{"image_url":"https://example.invalid/approved.jpg","image_type":"food"}]}');

set local role anon;
select set_config('request.jwt.claim.sub','',true);
select pg_temp.assert_true((select count(*)=0 from public.reviews),'pending reviews hidden');
select pg_temp.assert_true((select count(*)=0 from public.review_images),'pending media hidden');
select pg_temp.assert_true((select count(*)=1 from public.restaurants),'inactive restaurants hidden');

set local role authenticated;
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000003',true);
select public.moderate_review('30000000-0000-4000-8000-000000000001','approved');
select pg_temp.assert_true((select avg_rating=5 and total_reviews=1 from public.restaurants where id='20000000-0000-4000-8000-000000000001'),'approved-only aggregate');
select pg_temp.assert_true(private.locked_review_object('10000000-0000-4000-8000-000000000001/test.jpg'),'approved attachment prevents upload replacement');
select pg_temp.denied($sql$select public.admin_set_user(auth.uid(),'customer',false)$sql$);
select public.moderate_restaurant_request((select id from public.restaurant_requests where user_id='10000000-0000-4000-8000-000000000001'),true);
select pg_temp.assert_true((select role='shop_owner' from public.profiles where id='10000000-0000-4000-8000-000000000001'),'approval promotes owner');
select pg_temp.assert_true((select count(*)=1 from public.dishes where name='Dish'),'approval inserts dishes atomically');
select pg_temp.assert_true((select count(*)=1 from public.restaurant_images where image_url='https://example.invalid/approved.jpg'),'approval inserts images atomically');
select pg_temp.assert_true((select total_visits=1 from public.site_metrics),'app metrics deduplicated');

select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000002',true);
select public.reply_to_review('30000000-0000-4000-8000-000000000001','Owner reply');
select public.toggle_review_helpful('30000000-0000-4000-8000-000000000001');
select pg_temp.assert_true((select helpful_count=1 from public.reviews where id='30000000-0000-4000-8000-000000000001'),'helpful increments');
select public.toggle_review_helpful('30000000-0000-4000-8000-000000000001');
select pg_temp.assert_true((select helpful_count=0 from public.reviews where id='30000000-0000-4000-8000-000000000001'),'helpful toggle removes');
select pg_temp.denied($sql$update public.dishes set avg_rating=5 where name='Dish'$sql$);
select public.upsert_restaurant('{"name":"Owner direct create","address":"Owner address","latitude":21,"longitude":105}',array[999999]::bigint[]);
select pg_temp.assert_true((select owner_id=auth.uid() and is_active and not is_verified from public.restaurants where name='Owner direct create'),'owner direct create assigns own ownership');
insert into storage.objects(bucket_id,name) values('review-media','10000000-0000-4000-8000-000000000002/atomic.jpg');
select public.submit_review(jsonb_build_object('restaurant_id',(select id from public.restaurants where name='Owner direct create'),'overall_rating',4,'content','An atomic review with real attachment'),array['10000000-0000-4000-8000-000000000002/atomic.jpg']);
select pg_temp.assert_true((select count(*)=1 from public.review_images where image_url='10000000-0000-4000-8000-000000000002/atomic.jpg'),'atomic submission inserts metadata');
select pg_temp.denied($sql$select public.submit_review('{"restaurant_id":"20000000-0000-4000-8000-000000000001","overall_rating":4,"content":"Rollback review when attachment does not exist"}',array['10000000-0000-4000-8000-000000000002/missing.jpg'])$sql$);
select pg_temp.assert_true((select count(*)=0 from public.reviews where user_id=auth.uid() and restaurant_id='20000000-0000-4000-8000-000000000001'),'invalid attachment rolls back review');
select pg_temp.denied($sql$select public.upsert_restaurant('{"name":"Forbidden owner","address":"A","latitude":21,"longitude":105,"owner_id":"10000000-0000-4000-8000-000000000003"}',array[999999]::bigint[])$sql$);
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000001',true);
update public.reviews set content='Edited approved review returns to moderation' where id='30000000-0000-4000-8000-000000000001';
select pg_temp.assert_true((select avg_rating=0 and total_reviews=0 from public.restaurants where id='20000000-0000-4000-8000-000000000001'),'content-only edit resets approved aggregate');
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000004',true);
select pg_temp.denied($sql$insert into public.reviews(restaurant_id,user_id,overall_rating,content) values('20000000-0000-4000-8000-000000000001',auth.uid(),5,'Blocked')$sql$);
select pg_temp.denied($sql$select public.track_app_visit()$sql$);

reset role;
-- Service-only turn persists both messages or neither; sessions cannot cross users.
select public.begin_food_chat('10000000-0000-4000-8000-000000000001',null,'Hello');
do $$
declare s uuid; l uuid;
begin
  select id into s from public.chat_sessions where user_id='10000000-0000-4000-8000-000000000001';
  select lease_id into l from private.chat_rate_limits where user_id='10000000-0000-4000-8000-000000000001';
  perform pg_temp.denied(format('select public.begin_food_chat(%L,%L,%L)','10000000-0000-4000-8000-000000000002',s,'Hijack'));
  perform public.finish_food_chat('10000000-0000-4000-8000-000000000001',s,l,'Hello','Catalog reply',array['20000000-0000-4000-8000-000000000001']::uuid[]);
  perform pg_temp.assert_true((select count(*)=2 from public.chat_messages where session_id=s),'atomic chat pair');
end $$;
rollback;
