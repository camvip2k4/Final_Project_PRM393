-- HolaFood MOBILE: optional SAMPLE catalog, NOT verified real businesses.
-- Source: Project/HolaFood/data.md categories + restaurants + makeDishes (35 menu items).
-- Duplicate subset: Project/HolaFood/FoodiHoLa.md section 11.4; richer data.md wins.
-- Apply all six supabase/migrations first. Run as postgres in Supabase SQL Editor.
-- BACK UP the target database before executing. Review these sample phones/addresses/prices.
-- No auth users/profiles/reviews imported. owner_id/avatars/thumbnails remain NULL for new rows.
-- Mock/random ratings and counts are omitted (defaults 0); verification defaults false.
-- color/is_fast_food do not exist in mobile schema. Relative placeholder media are omitted.
-- Inserts only: existing slugs/menus are preserved; missing sample relationships are added.
-- Rerunnable, transactional; does NOT disable RLS or triggers and does NOT delete/update rows.

BEGIN;
SET LOCAL lock_timeout = '10s';
SELECT pg_advisory_xact_lock(hashtextextended('holafood-web-sample-catalog', 0));

-- Categories: identity IDs are allocated by the target DB, never hard-coded to 1..10.
INSERT INTO public.categories (name, slug, icon, sort_order, is_active) VALUES
  ('Cơm bình dân', 'com-binh-dan', '🍚', 1, true),
  ('Phở & Bún', 'pho-bun', '🍜', 2, true),
  ('Lẩu & Nướng', 'lau-nuong', '🥩', 3, true),
  ('Bánh mì', 'banh-mi', '🥖', 4, true),
  ('Trà sữa', 'tra-sua', '🧋', 5, true),
  ('Cà phê', 'ca-phe', '☕', 6, true),
  ('Ăn chay', 'an-chay', '🥗', 7, true),
  ('Nước ép', 'nuoc-ep', '🍹', 8, true),
  ('Cơm văn phòng', 'com-van-phong', '🍱', 9, true),
  ('Đồ ăn nhanh', 'do-an-nhanh', '🍔', 10, true)
ON CONFLICT (slug) DO NOTHING;

-- Source r1: Cơm Bà Lan
INSERT INTO public.restaurants
  (id, name, slug, description, address, latitude, longitude, phone, open_time, close_time,
   open_days, meal_periods, price_min, price_max, google_maps_url, is_active, created_at)
VALUES
  ('25a72a69-c324-5b21-8f31-30999e8974c8', 'Cơm Bà Lan', 'com-ba-lan', 'Cơm bình dân ngon, giá sinh viên, đông khách giờ trưa. Cơm rang, cơm phần với nhiều món mặn đa dạng. Không gian thoáng mát, phục vụ nhanh.', 'Km29 Đại lộ Thăng Long, Hòa Lạc', 21.0018, 105.5235, '0912345678', '06:00', '21:00',
   ARRAY[1, 2, 3, 4, 5, 6, 7]::integer[], ARRAY['breakfast', 'lunch', 'dinner']::text[], 20000, 50000, 'https://maps.google.com/?q=21.0018,105.5235', true, '2025-01-10T08:00:00Z')
ON CONFLICT (slug) DO NOTHING;

INSERT INTO public.restaurant_categories (restaurant_id, category_id)
SELECT r.id, c.id FROM public.restaurants r CROSS JOIN public.categories c
WHERE r.slug = 'com-ba-lan' AND c.slug IN ('com-binh-dan', 'com-van-phong')
ON CONFLICT (restaurant_id, category_id) DO NOTHING;

INSERT INTO public.dishes (id, restaurant_id, name, description, price, is_signature, is_available, sort_order)
SELECT seed.id, r.id, seed.name, seed.description, seed.price, seed.is_signature, true, seed.sort_order
FROM (VALUES
  ('da1c076c-11fb-559f-81e1-b4a699019f4f'::uuid, 'Cơm rang dưa bò', 'Cơm rang với dưa chua và thịt bò xào thơm lừng', 35000, true, 0),
  ('c0731659-c640-555e-8eb7-cfa2bf6f2243'::uuid, 'Cơm sườn nướng', 'Sườn nướng mật ong, kèm canh và rau', 40000, false, 1),
  ('40e6d839-d036-5ed6-8d6e-c1774138fc91'::uuid, 'Cơm gà rán', 'Đùi gà chiên giòn, sốt cay Hàn Quốc', 45000, false, 2),
  ('611c3f8a-d1f7-58a3-8263-f4669c177316'::uuid, 'Cơm rang hải sản', 'Tôm, mực, rau củ xào cùng cơm rang', 50000, false, 3)
) AS seed(id, name, description, price, is_signature, sort_order)
JOIN public.restaurants r ON r.slug = 'com-ba-lan'
WHERE NOT EXISTS (SELECT 1 FROM public.dishes d WHERE d.restaurant_id = r.id AND d.name = seed.name)
ON CONFLICT (id) DO NOTHING;

-- Source r2: Phở Hòa Lạc
INSERT INTO public.restaurants
  (id, name, slug, description, address, latitude, longitude, phone, open_time, close_time,
   open_days, meal_periods, price_min, price_max, google_maps_url, is_active, created_at)
VALUES
  ('c76560cb-4a4b-5dc2-81a2-ba0acd1a1a61', 'Phở Hòa Lạc', 'pho-hoa-lac', 'Phở bò truyền thống, nước dùng ninh xương 8 tiếng. Thịt bò tươi, bánh phở dai mềm. Quán mở từ sáng sớm phục vụ bữa sáng.', 'ĐT 21, Hòa Lạc, Thạch Thất', 21.0025, 105.5242, '0987654321', '05:30', '14:00',
   ARRAY[1, 2, 3, 4, 5, 6, 7]::integer[], ARRAY['breakfast', 'lunch']::text[], 35000, 60000, 'https://maps.google.com/?q=21.0025,105.5242', true, '2025-01-15T08:00:00Z')
ON CONFLICT (slug) DO NOTHING;

INSERT INTO public.restaurant_categories (restaurant_id, category_id)
SELECT r.id, c.id FROM public.restaurants r CROSS JOIN public.categories c
WHERE r.slug = 'pho-hoa-lac' AND c.slug IN ('pho-bun')
ON CONFLICT (restaurant_id, category_id) DO NOTHING;

INSERT INTO public.dishes (id, restaurant_id, name, description, price, is_signature, is_available, sort_order)
SELECT seed.id, r.id, seed.name, seed.description, seed.price, seed.is_signature, true, seed.sort_order
FROM (VALUES
  ('99f578b4-769a-59ec-8b42-1bede5772b70'::uuid, 'Phở bò tái', 'Phở bò tái lăn, nước dùng ninh xương 8 tiếng', 40000, true, 0),
  ('6d4aa204-b572-53d5-8b5f-99c2bc675328'::uuid, 'Phở bò chín', 'Thịt bò chín nạm, gân mềm', 40000, false, 1),
  ('6a2f0f44-f27e-5b08-8717-bbfc7c063bbf'::uuid, 'Phở bò tái nạm', 'Kết hợp tái và nạm bò', 45000, false, 2),
  ('344580ec-fb5a-5ed9-8917-c220009f7f19'::uuid, 'Phở gà', 'Gà ta luộc, nước dùng thanh ngọt', 38000, false, 3)
) AS seed(id, name, description, price, is_signature, sort_order)
JOIN public.restaurants r ON r.slug = 'pho-hoa-lac'
WHERE NOT EXISTS (SELECT 1 FROM public.dishes d WHERE d.restaurant_id = r.id AND d.name = seed.name)
ON CONFLICT (id) DO NOTHING;

-- Source r3: Trà Sữa Tocotoco Hòa Lạc
INSERT INTO public.restaurants
  (id, name, slug, description, address, latitude, longitude, phone, open_time, close_time,
   open_days, meal_periods, price_min, price_max, google_maps_url, is_active, created_at)
VALUES
  ('3c72aa4f-c390-522a-8239-58b7027dff0a', 'Trà Sữa Tocotoco Hòa Lạc', 'tra-sua-tocotoco', 'Chuỗi trà sữa nổi tiếng với trân châu đường đen. Không gian trẻ trung, menu đa dạng từ trà sữa đến trà trái cây.', 'Tòa nhà FPT, Khu CNC Hòa Lạc', 21.013, 105.525, '0901234567', '08:00', '22:00',
   ARRAY[1, 2, 3, 4, 5, 6, 7]::integer[], ARRAY['all_day']::text[], 25000, 55000, 'https://maps.google.com/?q=21.0130,105.5250', true, '2025-02-01T08:00:00Z')
ON CONFLICT (slug) DO NOTHING;

INSERT INTO public.restaurant_categories (restaurant_id, category_id)
SELECT r.id, c.id FROM public.restaurants r CROSS JOIN public.categories c
WHERE r.slug = 'tra-sua-tocotoco' AND c.slug IN ('tra-sua')
ON CONFLICT (restaurant_id, category_id) DO NOTHING;

INSERT INTO public.dishes (id, restaurant_id, name, description, price, is_signature, is_available, sort_order)
SELECT seed.id, r.id, seed.name, seed.description, seed.price, seed.is_signature, true, seed.sort_order
FROM (VALUES
  ('54e53fb0-8318-5ff1-8739-27746eec1b03'::uuid, 'Trà sữa trân châu đường đen', 'Best seller — trà sữa nguyên bản', 29000, true, 0),
  ('d095c949-e71e-5e83-8bc3-77027bda63e7'::uuid, 'Trà đào cam sả', 'Trà đào tươi mát, thơm sả', 35000, false, 1),
  ('1467eff5-7cea-5a7c-87d2-5d1bafcc0541'::uuid, 'Matcha latte', 'Matcha Nhật Bản, sữa tươi béo ngậy', 39000, false, 2)
) AS seed(id, name, description, price, is_signature, sort_order)
JOIN public.restaurants r ON r.slug = 'tra-sua-tocotoco'
WHERE NOT EXISTS (SELECT 1 FROM public.dishes d WHERE d.restaurant_id = r.id AND d.name = seed.name)
ON CONFLICT (id) DO NOTHING;

-- Source r4: Lẩu Bò Nhúng Dấm 29
INSERT INTO public.restaurants
  (id, name, slug, description, address, latitude, longitude, phone, open_time, close_time,
   open_days, meal_periods, price_min, price_max, google_maps_url, is_active, created_at)
VALUES
  ('7911ef44-c129-508c-8e3f-ac5766f40297', 'Lẩu Bò Nhúng Dấm 29', 'lau-bo-nhung-dam-29', 'Lẩu bò nhúng dấm đặc biệt, thịt bò tươi mỗi ngày. Nước lẩu chua ngọt đậm đà. Phù hợp nhóm 4–6 người.', 'Km29+200 Đại lộ Thăng Long', 21.004, 105.521, '0934567890', '16:00', '23:00',
   ARRAY[1, 2, 3, 4, 5, 6, 7]::integer[], ARRAY['dinner', 'late_night']::text[], 80000, 200000, 'https://maps.google.com/?q=21.0040,105.5210', true, '2025-02-20T08:00:00Z')
ON CONFLICT (slug) DO NOTHING;

INSERT INTO public.restaurant_categories (restaurant_id, category_id)
SELECT r.id, c.id FROM public.restaurants r CROSS JOIN public.categories c
WHERE r.slug = 'lau-bo-nhung-dam-29' AND c.slug IN ('lau-nuong')
ON CONFLICT (restaurant_id, category_id) DO NOTHING;

INSERT INTO public.dishes (id, restaurant_id, name, description, price, is_signature, is_available, sort_order)
SELECT seed.id, r.id, seed.name, seed.description, seed.price, seed.is_signature, true, seed.sort_order
FROM (VALUES
  ('679ec298-44b9-52f0-8253-b49a6a81e14b'::uuid, 'Lẩu bò nhúng dấm (2 người)', 'Set lẩu bò tái, rau sống, bún', 180000, true, 0),
  ('a489c318-66ba-5fd8-81a5-353cf8bfaf55'::uuid, 'Bò tái chanh', 'Bò tái mỏng, nước chanh chua ngọt', 80000, false, 1),
  ('dc8f29eb-b658-5eb9-8842-b1a0e07471c1'::uuid, 'Nộm bò khô', 'Bò khô cay xé nhỏ, đu đủ xanh', 60000, false, 2)
) AS seed(id, name, description, price, is_signature, sort_order)
JOIN public.restaurants r ON r.slug = 'lau-bo-nhung-dam-29'
WHERE NOT EXISTS (SELECT 1 FROM public.dishes d WHERE d.restaurant_id = r.id AND d.name = seed.name)
ON CONFLICT (id) DO NOTHING;

-- Source r5: Bánh Mì Dân Tổ
INSERT INTO public.restaurants
  (id, name, slug, description, address, latitude, longitude, phone, open_time, close_time,
   open_days, meal_periods, price_min, price_max, google_maps_url, is_active, created_at)
VALUES
  ('410599c8-209f-544c-8ae3-cafb4a0df33e', 'Bánh Mì Dân Tổ', 'banh-mi-dan-to', 'Bánh mì nóng giòn, nhân đầy ắp. Từ pate, chả, thịt nướng đến trứng ốp la. Giá siêu rẻ cho sinh viên.', 'Cổng KĐT Hòa Lạc, Thạch Thất', 21.0005, 105.522, '0945678901', '06:00', '20:00',
   ARRAY[1, 2, 3, 4, 5, 6, 7]::integer[], ARRAY['breakfast', 'lunch']::text[], 15000, 35000, 'https://maps.google.com/?q=21.0005,105.5220', true, '2025-01-25T08:00:00Z')
ON CONFLICT (slug) DO NOTHING;

INSERT INTO public.restaurant_categories (restaurant_id, category_id)
SELECT r.id, c.id FROM public.restaurants r CROSS JOIN public.categories c
WHERE r.slug = 'banh-mi-dan-to' AND c.slug IN ('banh-mi')
ON CONFLICT (restaurant_id, category_id) DO NOTHING;

INSERT INTO public.dishes (id, restaurant_id, name, description, price, is_signature, is_available, sort_order)
SELECT seed.id, r.id, seed.name, seed.description, seed.price, seed.is_signature, true, seed.sort_order
FROM (VALUES
  ('7990aae1-95eb-5060-83ab-df6928474e87'::uuid, 'Bánh mì pate thịt nguội', 'Công thức truyền thống Hà Nội', 15000, true, 0),
  ('b70386f1-65f0-5aab-8455-61a9d7e87f81'::uuid, 'Bánh mì thịt nướng', 'Thịt nướng than hoa, rau sống', 25000, false, 1),
  ('338fe70e-1172-5ec8-8d6f-c0972c34d01a'::uuid, 'Bánh mì trứng ốp la', 'Trứng ốp la, pate, dưa chuột', 20000, false, 2),
  ('3db81714-1daf-5852-8404-1f3864fdb89d'::uuid, 'Bánh mì gà xé', 'Gà xé phay, rau răm, hành phi', 30000, false, 3)
) AS seed(id, name, description, price, is_signature, sort_order)
JOIN public.restaurants r ON r.slug = 'banh-mi-dan-to'
WHERE NOT EXISTS (SELECT 1 FROM public.dishes d WHERE d.restaurant_id = r.id AND d.name = seed.name)
ON CONFLICT (id) DO NOTHING;

-- Source r6: Café Mây
INSERT INTO public.restaurants
  (id, name, slug, description, address, latitude, longitude, phone, open_time, close_time,
   open_days, meal_periods, price_min, price_max, google_maps_url, is_active, created_at)
VALUES
  ('93df2b19-9031-5c54-8456-2e42572f1dab', 'Café Mây', 'cafe-may', 'Quán cà phê view đồi, không gian mở thoáng mát. Cà phê pha phin truyền thống, espresso nhập khẩu. Wifi mạnh, ổ cắm nhiều — lý tưởng cho sinh viên.', 'Đồi FPT, Khu CNC Hòa Lạc', 21.012, 105.526, '0956789012', '07:00', '23:00',
   ARRAY[1, 2, 3, 4, 5, 6, 7]::integer[], ARRAY['all_day']::text[], 20000, 55000, 'https://maps.google.com/?q=21.0120,105.5260', true, '2025-03-01T08:00:00Z')
ON CONFLICT (slug) DO NOTHING;

INSERT INTO public.restaurant_categories (restaurant_id, category_id)
SELECT r.id, c.id FROM public.restaurants r CROSS JOIN public.categories c
WHERE r.slug = 'cafe-may' AND c.slug IN ('ca-phe')
ON CONFLICT (restaurant_id, category_id) DO NOTHING;

INSERT INTO public.dishes (id, restaurant_id, name, description, price, is_signature, is_available, sort_order)
SELECT seed.id, r.id, seed.name, seed.description, seed.price, seed.is_signature, true, seed.sort_order
FROM (VALUES
  ('074d22c9-c6b0-5fb8-84c0-52d0305be9f7'::uuid, 'Cà phê sữa đá', 'Phin truyền thống, sữa đặc Ông Thọ', 22000, true, 0),
  ('e2d02747-fbd8-5ec2-8ed2-bf37fdcd4a04'::uuid, 'Espresso', 'Espresso đậm đà từ hạt Arabica Đà Lạt', 30000, false, 1),
  ('2256acef-7739-58d4-8220-be5c9253404f'::uuid, 'Bạc xỉu', 'Nhiều sữa, ít cà phê, thơm nhẹ', 25000, false, 2),
  ('0c29fcc0-c5a7-5cd2-840a-1baa5c63d06c'::uuid, 'Sinh tố bơ', 'Bơ sáp Đắk Lắk, sữa đặc', 35000, false, 3)
) AS seed(id, name, description, price, is_signature, sort_order)
JOIN public.restaurants r ON r.slug = 'cafe-may'
WHERE NOT EXISTS (SELECT 1 FROM public.dishes d WHERE d.restaurant_id = r.id AND d.name = seed.name)
ON CONFLICT (id) DO NOTHING;

-- Source r7: Bún Chả Hà Nội 36
INSERT INTO public.restaurants
  (id, name, slug, description, address, latitude, longitude, phone, open_time, close_time,
   open_days, meal_periods, price_min, price_max, google_maps_url, is_active, created_at)
VALUES
  ('14164b84-6827-5c77-8782-d04140914216', 'Bún Chả Hà Nội 36', 'bun-cha-ha-noi-36', 'Bún chả nướng than hoa đúng kiểu Hà Nội. Chả miếng, chả viên thơm lừng. Nước chấm chua ngọt đặc trưng.', 'Ngã 3 Hòa Lạc, Thạch Thất', 21.0035, 105.5248, '0967890123', '10:00', '20:00',
   ARRAY[1, 2, 3, 4, 5, 6]::integer[], ARRAY['lunch', 'dinner']::text[], 30000, 55000, 'https://maps.google.com/?q=21.0035,105.5248', true, '2025-02-15T08:00:00Z')
ON CONFLICT (slug) DO NOTHING;

INSERT INTO public.restaurant_categories (restaurant_id, category_id)
SELECT r.id, c.id FROM public.restaurants r CROSS JOIN public.categories c
WHERE r.slug = 'bun-cha-ha-noi-36' AND c.slug IN ('pho-bun')
ON CONFLICT (restaurant_id, category_id) DO NOTHING;

INSERT INTO public.dishes (id, restaurant_id, name, description, price, is_signature, is_available, sort_order)
SELECT seed.id, r.id, seed.name, seed.description, seed.price, seed.is_signature, true, seed.sort_order
FROM (VALUES
  ('b60a3c87-330c-571c-83af-901a3d4e8cf9'::uuid, 'Bún chả nướng', 'Bún chả thịt nướng than hoa, rau sống', 35000, true, 0),
  ('2b77c317-bf53-5a5d-8263-4dc3d55fb61c'::uuid, 'Bún chả giò', 'Bún chả kèm nem rán giòn', 40000, false, 1),
  ('b0e67e50-0759-567c-8597-8bf77609e4a7'::uuid, 'Nem cua bể', 'Nem cua bể rán vàng', 15000, false, 2)
) AS seed(id, name, description, price, is_signature, sort_order)
JOIN public.restaurants r ON r.slug = 'bun-cha-ha-noi-36'
WHERE NOT EXISTS (SELECT 1 FROM public.dishes d WHERE d.restaurant_id = r.id AND d.name = seed.name)
ON CONFLICT (id) DO NOTHING;

-- Source r8: Chay Tịnh Tâm
INSERT INTO public.restaurants
  (id, name, slug, description, address, latitude, longitude, phone, open_time, close_time,
   open_days, meal_periods, price_min, price_max, google_maps_url, is_active, created_at)
VALUES
  ('f9f2614e-91cb-5be9-86e6-30796a27d8ac', 'Chay Tịnh Tâm', 'chay-tinh-tam', 'Quán chay thanh đạm, nguyên liệu hữu cơ. Menu đa dạng từ cơm chay, bún chay đến lẩu chay. Giá bình dân.', 'Đường vào Đại học FPT, Hòa Lạc', 21.01, 105.523, '0978901234', '06:30', '20:00',
   ARRAY[1, 2, 3, 4, 5, 6, 7]::integer[], ARRAY['breakfast', 'lunch', 'dinner']::text[], 20000, 45000, 'https://maps.google.com/?q=21.0100,105.5230', true, '2025-03-15T08:00:00Z')
ON CONFLICT (slug) DO NOTHING;

INSERT INTO public.restaurant_categories (restaurant_id, category_id)
SELECT r.id, c.id FROM public.restaurants r CROSS JOIN public.categories c
WHERE r.slug = 'chay-tinh-tam' AND c.slug IN ('an-chay')
ON CONFLICT (restaurant_id, category_id) DO NOTHING;

INSERT INTO public.dishes (id, restaurant_id, name, description, price, is_signature, is_available, sort_order)
SELECT seed.id, r.id, seed.name, seed.description, seed.price, seed.is_signature, true, seed.sort_order
FROM (VALUES
  ('0b1faeb9-e21e-53c5-8231-fba263794818'::uuid, 'Cơm chay thập cẩm', '5 món chay đặc biệt, cơm trắng', 30000, true, 0),
  ('5d3f9445-ee5c-5a34-812e-f42d8ef8bec7'::uuid, 'Bún chay Huế', 'Nước dùng chay đậm đà kiểu Huế', 25000, false, 1),
  ('f70c33cc-115f-57b1-8455-f53b1d5968f2'::uuid, 'Lẩu nấm chay', 'Nấm tươi các loại, rau sống', 45000, false, 2)
) AS seed(id, name, description, price, is_signature, sort_order)
JOIN public.restaurants r ON r.slug = 'chay-tinh-tam'
WHERE NOT EXISTS (SELECT 1 FROM public.dishes d WHERE d.restaurant_id = r.id AND d.name = seed.name)
ON CONFLICT (id) DO NOTHING;

-- Source r9: Gà Rán & Burger HLC
INSERT INTO public.restaurants
  (id, name, slug, description, address, latitude, longitude, phone, open_time, close_time,
   open_days, meal_periods, price_min, price_max, google_maps_url, is_active, created_at)
VALUES
  ('984f9a3d-2925-5b74-8239-cdd4dfdcfd05', 'Gà Rán & Burger HLC', 'ga-ran-burger-hlc', 'Fast food kiểu Việt — gà rán giòn tan, burger thịt bò Úc, khoai tây chiên. Giao hàng nhanh quanh khu Hòa Lạc.', 'Km30 Đại lộ Thăng Long', 21.0055, 105.5265, '0989012345', '09:00', '22:30',
   ARRAY[1, 2, 3, 4, 5, 6, 7]::integer[], ARRAY['lunch', 'dinner', 'late_night']::text[], 30000, 85000, 'https://maps.google.com/?q=21.0055,105.5265', true, '2025-04-01T08:00:00Z')
ON CONFLICT (slug) DO NOTHING;

INSERT INTO public.restaurant_categories (restaurant_id, category_id)
SELECT r.id, c.id FROM public.restaurants r CROSS JOIN public.categories c
WHERE r.slug = 'ga-ran-burger-hlc' AND c.slug IN ('do-an-nhanh')
ON CONFLICT (restaurant_id, category_id) DO NOTHING;

INSERT INTO public.dishes (id, restaurant_id, name, description, price, is_signature, is_available, sort_order)
SELECT seed.id, r.id, seed.name, seed.description, seed.price, seed.is_signature, true, seed.sort_order
FROM (VALUES
  ('d21e9d6e-496e-5241-8b66-7b580f90a5ae'::uuid, 'Combo gà rán (2 miếng)', 'Gà rán giòn + khoai tây + nước', 55000, true, 0),
  ('fd54a9f1-3c62-5ac3-8cac-149405a53319'::uuid, 'Burger bò Úc', 'Thịt bò Úc, phô mai, rau tươi', 65000, false, 1),
  ('192fbf08-49a2-501a-87d5-9e9712c40ae5'::uuid, 'Khoai tây chiên L', 'Khoai tây chiên giòn, sốt cà chua', 30000, false, 2)
) AS seed(id, name, description, price, is_signature, sort_order)
JOIN public.restaurants r ON r.slug = 'ga-ran-burger-hlc'
WHERE NOT EXISTS (SELECT 1 FROM public.dishes d WHERE d.restaurant_id = r.id AND d.name = seed.name)
ON CONFLICT (id) DO NOTHING;

-- Source r10: Nước Ép & Smoothie Fresh
INSERT INTO public.restaurants
  (id, name, slug, description, address, latitude, longitude, phone, open_time, close_time,
   open_days, meal_periods, price_min, price_max, google_maps_url, is_active, created_at)
VALUES
  ('8e95e203-5f53-536c-8ffb-a1c834998aee', 'Nước Ép & Smoothie Fresh', 'nuoc-ep-smoothie-fresh', 'Nước ép trái cây tươi 100%, smoothie healthy. Ép tại chỗ, không đường hoá học. Lựa chọn lành mạnh cho sinh viên.', 'Tầng 1, KTX ĐH FPT Hòa Lạc', 21.0115, 105.5245, '0990123456', '07:30', '21:00',
   ARRAY[1, 2, 3, 4, 5, 6, 7]::integer[], ARRAY['all_day']::text[], 20000, 45000, 'https://maps.google.com/?q=21.0115,105.5245', true, '2025-04-10T08:00:00Z')
ON CONFLICT (slug) DO NOTHING;

INSERT INTO public.restaurant_categories (restaurant_id, category_id)
SELECT r.id, c.id FROM public.restaurants r CROSS JOIN public.categories c
WHERE r.slug = 'nuoc-ep-smoothie-fresh' AND c.slug IN ('nuoc-ep')
ON CONFLICT (restaurant_id, category_id) DO NOTHING;

INSERT INTO public.dishes (id, restaurant_id, name, description, price, is_signature, is_available, sort_order)
SELECT seed.id, r.id, seed.name, seed.description, seed.price, seed.is_signature, true, seed.sort_order
FROM (VALUES
  ('018a760a-287b-5251-8a1f-d0c5ed063d4a'::uuid, 'Nước ép cam tươi', 'Cam sành nguyên chất, không đường', 25000, true, 0),
  ('3b450941-9bc7-5aa0-8800-92b0d0c1e785'::uuid, 'Smoothie xoài', 'Xoài cát + sữa chua + đá xay', 35000, false, 1),
  ('288bce40-3e76-54af-860c-9b56f26f2d2e'::uuid, 'Detox dưa leo bạc hà', 'Dưa leo, bạc hà, chanh, mật ong', 30000, false, 2),
  ('ba3d4a5e-cedc-5ac0-81a8-ec3362a6298d'::uuid, 'Sinh tố dâu', 'Dâu tây tươi, sữa đặc, đá xay', 38000, false, 3)
) AS seed(id, name, description, price, is_signature, sort_order)
JOIN public.restaurants r ON r.slug = 'nuoc-ep-smoothie-fresh'
WHERE NOT EXISTS (SELECT 1 FROM public.dishes d WHERE d.restaurant_id = r.id AND d.name = seed.name)
ON CONFLICT (id) DO NOTHING;

COMMIT;

-- Expected for an empty catalog: 10 categories, 10 restaurants, 11 category links, 35 dishes.
-- Counts below cover only the source restaurant slugs, not unrelated existing catalog rows.
SELECT r.slug, r.name, count(d.id) AS menu_items
FROM public.restaurants r LEFT JOIN public.dishes d ON d.restaurant_id = r.id
WHERE r.slug IN ('com-ba-lan', 'pho-hoa-lac', 'tra-sua-tocotoco', 'lau-bo-nhung-dam-29', 'banh-mi-dan-to', 'cafe-may', 'bun-cha-ha-noi-36', 'chay-tinh-tam', 'ga-ran-burger-hlc', 'nuoc-ep-smoothie-fresh')
GROUP BY r.id, r.slug, r.name ORDER BY r.slug;
