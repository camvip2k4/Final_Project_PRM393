-- HolaFood MOBILE: Bổ sung ảnh thật (HTTPS đã kiểm chứng HTTP 200) cho toàn bộ 28 quán, món ăn và thư viện ảnh quán.
-- Chạy trực tiếp trong Supabase SQL Editor (an toàn khi chạy lại nhiều lần, không ghi đè ảnh bạn đã tự upload).

BEGIN;
SET LOCAL lock_timeout = '10s';
SELECT pg_advisory_xact_lock(hashtextextended('holafood-hoalac-images-seed', 0));

-- 1. Cập nhật avatar_url cho các quán chưa có ảnh đại diện
UPDATE public.restaurants AS r
SET avatar_url = v.url
FROM (VALUES
  -- 18 quán Hòa Lạc thật
  ('1988-bbq-hoa-lac',            'https://images.unsplash.com/photo-1544025162-d76694265947?auto=format&fit=crop&w=900&q=80'),
  ('the-hill-bbq-hoa-lac',        'https://images.unsplash.com/photo-1555939594-58d7cb561ad1?auto=format&fit=crop&w=900&q=80'),
  ('ga-ri-thanh-luan',            'https://images.unsplash.com/photo-1598103442097-8b74394b95c6?auto=format&fit=crop&w=900&q=80'),
  ('nha-hang-379-minh-nga',       'https://images.unsplash.com/photo-1504674900247-0877df9cc836?auto=format&fit=crop&w=900&q=80'),
  ('hoa-lac-vien-restaurant',     'https://images.unsplash.com/photo-1569058242253-92a9c755a0ec?auto=format&fit=crop&w=900&q=80'),
  ('com-nieu-phu-ong',            'https://images.unsplash.com/photo-1512058564366-18510be2db19?auto=format&fit=crop&w=900&q=80'),
  ('quan-com-ngon-a1',            'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?auto=format&fit=crop&w=900&q=80'),
  ('com-ga-ruby-hoa-lac',         'https://images.unsplash.com/photo-1604908176997-125f25cc6f3d?auto=format&fit=crop&w=900&q=80'),
  ('pho-co-hoa-lac',              'https://images.unsplash.com/photo-1582878826629-29b7ad1cdc43?auto=format&fit=crop&w=900&q=80'),
  ('pho-manh-cuong-hoa-lac',      'https://images.unsplash.com/photo-1555126634-323283e090fa?auto=format&fit=crop&w=900&q=80'),
  ('bun-bay-cuong',               'https://images.unsplash.com/photo-1617093727343-374698b1b08d?auto=format&fit=crop&w=900&q=80'),
  ('highlands-coffee-fpt-hoa-lac','https://images.unsplash.com/photo-1509042239860-f550ce710b93?auto=format&fit=crop&w=900&q=80'),
  ('twitter-beans-coffee-hoa-lac','https://images.unsplash.com/photo-1495474472287-4d71bcdd2085?auto=format&fit=crop&w=900&q=80'),
  ('hola-sun-coffee',             'https://images.unsplash.com/photo-1501339847302-ac426a4a7cbb?auto=format&fit=crop&w=900&q=80'),
  ('bay-coffee-hoa-lac',          'https://images.unsplash.com/photo-1442512595331-e89e73853f31?auto=format&fit=crop&w=900&q=80'),
  ('cafe-hoa-lac-quan',           'https://images.unsplash.com/photo-1461023058943-07fcbe16d735?auto=format&fit=crop&w=900&q=80'),
  ('mixue-tan-xa-hoa-lac',        'https://images.unsplash.com/photo-1563805042-7684c019e1cb?auto=format&fit=crop&w=900&q=80'),
  ('te-te-chicken-hoa-lac',       'https://images.unsplash.com/photo-1626082927389-6cd097cdc6ec?auto=format&fit=crop&w=900&q=80'),
  -- 10 quán mẫu ban đầu (bỏ qua nếu đã có ảnh)
  ('com-ba-lan',                  'https://images.unsplash.com/photo-1603133872878-684f208fb84b?auto=format&fit=crop&w=900&q=80'),
  ('pho-hoa-lac',                 'https://images.unsplash.com/photo-1582878826629-29b7ad1cdc43?auto=format&fit=crop&w=900&q=80'),
  ('tra-sua-tocotoco',            'https://images.unsplash.com/photo-1558857563-b371033873b8?auto=format&fit=crop&w=900&q=80'),
  ('lau-bo-nhung-dam-29',         'https://images.unsplash.com/photo-1547592166-23ac45744acd?auto=format&fit=crop&w=900&q=80'),
  ('banh-mi-dan-to',              'https://images.unsplash.com/photo-1600454309261-3dc9b7597637?auto=format&fit=crop&w=900&q=80'),
  ('cafe-may',                    'https://images.unsplash.com/photo-1511920170033-f8396924c348?auto=format&fit=crop&w=900&q=80'),
  ('bun-cha-ha-noi-36',           'https://images.unsplash.com/photo-1569718212165-3a8278d5f624?auto=format&fit=crop&w=900&q=80'),
  ('chay-tinh-tam',               'https://images.unsplash.com/photo-1512621776951-a57141f2eefd?auto=format&fit=crop&w=900&q=80'),
  ('ga-ran-burger-hlc',           'https://images.unsplash.com/photo-1568901346375-23c9450c58cd?auto=format&fit=crop&w=900&q=80'),
  ('nuoc-ep-smoothie-fresh',      'https://images.unsplash.com/photo-1505252585461-04db1eb84625?auto=format&fit=crop&w=900&q=80')
) AS v(slug, url)
WHERE r.slug = v.slug
  AND (r.avatar_url IS NULL OR r.avatar_url = '');

-- 2. Cập nhật thumbnail_url cho các món ăn chưa có ảnh, khớp theo tên món
UPDATE public.dishes AS d
SET thumbnail_url = CASE
  WHEN lower(d.name) ~ '(phở|bún|miến)' THEN 'https://images.unsplash.com/photo-1582878826629-29b7ad1cdc43?auto=format&fit=crop&w=900&q=80'
  WHEN lower(d.name) ~ '(mì cay|tokbokki|mì trộn)' THEN 'https://images.unsplash.com/photo-1552611052-33e04de081de?auto=format&fit=crop&w=900&q=80'
  WHEN lower(d.name) ~ '(nướng|bbq|ba chỉ|nầm|cá tầm|cá lăng|hàu|lợn)' THEN 'https://images.unsplash.com/photo-1544025162-d76694265947?auto=format&fit=crop&w=900&q=80'
  WHEN lower(d.name) ~ '(lẩu)' THEN 'https://images.unsplash.com/photo-1547592166-23ac45744acd?auto=format&fit=crop&w=900&q=80'
  WHEN lower(d.name) ~ '(gà rán|cánh gà|gà quay|gà xối|gà ri|gà ta|gà luộc)' THEN 'https://images.unsplash.com/photo-1598103442097-8b74394b95c6?auto=format&fit=crop&w=900&q=80'
  WHEN lower(d.name) ~ '(burger|khoai tây)' THEN 'https://images.unsplash.com/photo-1568901346375-23c9450c58cd?auto=format&fit=crop&w=900&q=80'
  WHEN lower(d.name) ~ '(cơm|xôi)' THEN 'https://images.unsplash.com/photo-1603133872878-684f208fb84b?auto=format&fit=crop&w=900&q=80'
  WHEN lower(d.name) ~ '(bánh mì|croissant)' THEN 'https://images.unsplash.com/photo-1600454309261-3dc9b7597637?auto=format&fit=crop&w=900&q=80'
  WHEN lower(d.name) ~ '(trà sữa|trà đào|trà sen|trà vải|trà ổi|trà chanh|matcha|freeze|hồng trà)' THEN 'https://images.unsplash.com/photo-1558857563-b371033873b8?auto=format&fit=crop&w=900&q=80'
  WHEN lower(d.name) ~ '(cà phê|phindi|espresso|bạc xỉu|macchiato|cacao)' THEN 'https://images.unsplash.com/photo-1509042239860-f550ce710b93?auto=format&fit=crop&w=900&q=80'
  WHEN lower(d.name) ~ '(kem)' THEN 'https://images.unsplash.com/photo-1563805042-7684c019e1cb?auto=format&fit=crop&w=900&q=80'
  WHEN lower(d.name) ~ '(nước ép|sinh tố|smoothie|detox|chanh tươi)' THEN 'https://images.unsplash.com/photo-1505252585461-04db1eb84625?auto=format&fit=crop&w=900&q=80'
  WHEN lower(d.name) ~ '(chay|rau|canh cua)' THEN 'https://images.unsplash.com/photo-1512621776951-a57141f2eefd?auto=format&fit=crop&w=900&q=80'
  ELSE COALESCE(
    (SELECT r.avatar_url FROM public.restaurants r WHERE r.id = d.restaurant_id),
    'https://images.unsplash.com/photo-1504674900247-0877df9cc836?auto=format&fit=crop&w=900&q=80'
  )
END
WHERE d.thumbnail_url IS NULL OR d.thumbnail_url = '';

-- 3. Bổ sung 2 ảnh cho tab "Ảnh & Video" của các quán chưa có thư viện ảnh
INSERT INTO public.restaurant_images (restaurant_id, image_url, image_type, caption, sort_order)
SELECT r.id, COALESCE(r.avatar_url, 'https://images.unsplash.com/photo-1504674900247-0877df9cc836?auto=format&fit=crop&w=900&q=80'), 'food', 'Món đặc trưng tại ' || r.name, 0
FROM public.restaurants r
WHERE NOT EXISTS (SELECT 1 FROM public.restaurant_images ri WHERE ri.restaurant_id = r.id);

INSERT INTO public.restaurant_images (restaurant_id, image_url, image_type, caption, sort_order)
SELECT r.id,
  CASE
    WHEN EXISTS (
      SELECT 1 FROM public.restaurant_categories rc
      JOIN public.categories c ON c.id = rc.category_id
      WHERE rc.restaurant_id = r.id AND c.slug IN ('ca-phe', 'tra-sua', 'nuoc-ep')
    ) THEN 'https://images.unsplash.com/photo-1501339847302-ac426a4a7cbb?auto=format&fit=crop&w=900&q=80'
    WHEN EXISTS (
      SELECT 1 FROM public.restaurant_categories rc
      JOIN public.categories c ON c.id = rc.category_id
      WHERE rc.restaurant_id = r.id AND c.slug IN ('lau-nuong')
    ) THEN 'https://images.unsplash.com/photo-1555939594-58d7cb561ad1?auto=format&fit=crop&w=900&q=80'
    ELSE 'https://images.unsplash.com/photo-1504674900247-0877df9cc836?auto=format&fit=crop&w=900&q=80'
  END,
  'interior',
  'Không gian tại ' || r.name,
  1
FROM public.restaurants r
WHERE (SELECT count(*) FROM public.restaurant_images ri WHERE ri.restaurant_id = r.id) = 1;

COMMIT;

SELECT
  count(*) FILTER (WHERE avatar_url IS NOT NULL AND avatar_url <> '') AS quan_co_anh,
  (SELECT count(*) FROM public.dishes WHERE thumbnail_url IS NOT NULL AND thumbnail_url <> '') AS mon_co_anh,
  (SELECT count(*) FROM public.restaurant_images) AS anh_thu_vien
FROM public.restaurants;
