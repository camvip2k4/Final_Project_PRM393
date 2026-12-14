-- HolaFood MOBILE: Dữ liệu quán ăn có thật tại khu vực Hòa Lạc - Tân Xã - Thạch Hòa (Thạch Thất, Hà Nội)
-- Dùng để demo và kiểm thử ứng dụng phong phú hơn trên Supabase project của bạn.
-- Chạy sau khi đã áp dụng đủ 6 file trong supabase/migrations/ (có thể chạy trực tiếp trong Supabase SQL Editor).
-- Sau khi chạy file này, chạy thêm supabase/seed_hoalac_images.sql để bổ sung ảnh cho toàn bộ quán và món ăn.
-- Script có transaction và ON CONFLICT DO NOTHING nên chạy lại nhiều lần không tạo trùng dữ liệu.

BEGIN;
SET LOCAL lock_timeout = '10s';
SELECT pg_advisory_xact_lock(hashtextextended('holafood-hoalac-real-seed', 0));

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

-- 1. 1988 BBQ (342 Thạch Hòa, gần khu ĐH FPT & ĐHQGHN)
INSERT INTO public.restaurants
  (id, name, slug, description, address, latitude, longitude, phone, open_time, close_time,
   open_days, meal_periods, price_min, price_max, google_maps_url, avg_rating, view_count, is_active, is_verified)
VALUES
  ('a1000001-1111-4000-8000-000000000001', '1988 BBQ Hòa Lạc', '1988-bbq-hoa-lac',
   'Quán nướng BBQ và lẩu bình dân nổi tiếng khu Hòa Lạc, rất được sinh viên FPT và ĐHQGHN ưa chuộng để tụ tập liên hoan.',
   'Số 342, xã Thạch Hòa, Thạch Thất, Hà Nội', 21.0085, 105.5192, '0988198801', '16:30', '23:00',
   ARRAY[1,2,3,4,5,6,7]::integer[], ARRAY['dinner','late_night']::text[], 100000, 200000,
   'https://maps.google.com/?q=21.0085,105.5192', 4.6, 420, true, true)
ON CONFLICT (slug) DO NOTHING;

INSERT INTO public.restaurant_categories (restaurant_id, category_id)
SELECT r.id, c.id FROM public.restaurants r CROSS JOIN public.categories c
WHERE r.slug = '1988-bbq-hoa-lac' AND c.slug IN ('lau-nuong')
ON CONFLICT DO NOTHING;

INSERT INTO public.dishes (restaurant_id, name, description, price, is_signature, is_available, sort_order)
SELECT r.id, v.name, v.description, v.price, v.sig, true, v.ord
FROM public.restaurants r
CROSS JOIN (VALUES
  ('Buffet Nướng 1988', 'Ba chỉ bò Mỹ, nầm heo, sườn sụn, lòng nướng và panchan ăn kèm', 149000, true, 0),
  ('Lẩu Thái Tomyum', 'Nồi lẩu chua cay cho 3-4 người với thịt bò, tôm, mực và rau nấm', 199000, false, 1),
  ('Ba chỉ bò Mỹ sốt tiêu đen', 'Đĩa ba chỉ bò cắt lát ướp sốt tiêu đen đậm đà', 85000, false, 2),
  ('Nầm heo nướng chao', 'Nầm giòn ướp chao đỏ, ăn kèm rau củ nướng', 75000, false, 3)
) AS v(name, description, price, sig, ord)
WHERE r.slug = '1988-bbq-hoa-lac'
  AND NOT EXISTS (SELECT 1 FROM public.dishes d WHERE d.restaurant_id = r.id AND d.name = v.name);

-- 2. The Hill BBQ Restaurant (KĐT mới Phú Cát, Thạch Hòa)
INSERT INTO public.restaurants
  (id, name, slug, description, address, latitude, longitude, phone, open_time, close_time,
   open_days, meal_periods, price_min, price_max, google_maps_url, avg_rating, view_count, is_active, is_verified)
VALUES
  ('a1000001-1111-4000-8000-000000000002', 'The Hill BBQ Restaurant', 'the-hill-bbq-hoa-lac',
   'Nhà hàng nướng không khói và hải sản tươi sống trong khu đô thị mới Phú Cát, không gian thoáng đãng, lịch sự.',
   'Khu đô thị mới Phú Cát, xã Thạch Hòa, Thạch Thất, Hà Nội', 21.0038, 105.5145, '0966202088', '10:30', '22:30',
   ARRAY[1,2,3,4,5,6,7]::integer[], ARRAY['lunch','dinner']::text[], 150000, 320000,
   'https://maps.google.com/?q=21.0038,105.5145', 4.7, 315, true, true)
ON CONFLICT (slug) DO NOTHING;

INSERT INTO public.restaurant_categories (restaurant_id, category_id)
SELECT r.id, c.id FROM public.restaurants r CROSS JOIN public.categories c
WHERE r.slug = 'the-hill-bbq-hoa-lac' AND c.slug IN ('lau-nuong')
ON CONFLICT DO NOTHING;

INSERT INTO public.dishes (restaurant_id, name, description, price, is_signature, is_available, sort_order)
SELECT r.id, v.name, v.description, v.price, v.sig, true, v.ord
FROM public.restaurants r
CROSS JOIN (VALUES
  ('Set Nướng Hải Sản & Bò Mỹ', 'Ba chỉ bò, tôm sú, mực trứng, bạch tuộc và hàu nướng mỡ hành', 280000, true, 0),
  ('Cơm rang trứng cua', 'Cơm rang tơi hạt cùng trứng cua và hành phi thơm', 75000, false, 1),
  ('Hàu nướng phô mai (6 con)', 'Hàu sữa tươi phủ phô mai mozzarella nướng béo ngậy', 120000, false, 2),
  ('Lẩu bò nhúng giấm The Hill', 'Nước lẩu thanh chua ăn kèm gầu bò và rau xanh', 260000, false, 3)
) AS v(name, description, price, sig, ord)
WHERE r.slug = 'the-hill-bbq-hoa-lac'
  AND NOT EXISTS (SELECT 1 FROM public.dishes d WHERE d.restaurant_id = r.id AND d.name = v.name);

-- 3. Gà Ri Thành Luân (Thôn 6, Thạch Hòa)
INSERT INTO public.restaurants
  (id, name, slug, description, address, latitude, longitude, phone, open_time, close_time,
   open_days, meal_periods, price_min, price_max, google_maps_url, avg_rating, view_count, is_active, is_verified)
VALUES
  ('a1000001-1111-4000-8000-000000000003', 'Gà Ri Thành Luân', 'ga-ri-thanh-luan',
   'Chuyên đặc sản gà ri Hòa Lạc thịt chắc ngọt: gà rang muối, gà luộc lá chanh, lẩu gà lá giang. Sân đỗ xe rộng.',
   'Thôn 6, xã Thạch Hòa, Thạch Thất, Hà Nội', 21.0156, 105.5184, '0977345612', '09:30', '22:00',
   ARRAY[1,2,3,4,5,6,7]::integer[], ARRAY['lunch','dinner']::text[], 60000, 180000,
   'https://maps.google.com/?q=21.0156,105.5184', 4.5, 290, true, true)
ON CONFLICT (slug) DO NOTHING;

INSERT INTO public.restaurant_categories (restaurant_id, category_id)
SELECT r.id, c.id FROM public.restaurants r CROSS JOIN public.categories c
WHERE r.slug = 'ga-ri-thanh-luan' AND c.slug IN ('lau-nuong', 'com-binh-dan')
ON CONFLICT DO NOTHING;

INSERT INTO public.dishes (restaurant_id, name, description, price, is_signature, is_available, sort_order)
SELECT r.id, v.name, v.description, v.price, v.sig, true, v.ord
FROM public.restaurants r
CROSS JOIN (VALUES
  ('Gà ri rang muối (nửa con)', 'Gà ri chắc thịt rang muối sả lá chanh giòn thơm', 155000, true, 0),
  ('Lẩu gà lá giang', 'Nước lẩu chua thanh từ lá giang, gà ta thả vườn', 240000, false, 1),
  ('Xôi chim / xôi gà xé', 'Xôi nếp nương dẻo thơm ăn cùng gà xé phay', 55000, false, 2),
  ('Gà ri luộc lá chanh (nửa con)', 'Thịt gà ngọt tự nhiên, chấm muối tiêu chanh ớt', 145000, false, 3)
) AS v(name, description, price, sig, ord)
WHERE r.slug = 'ga-ri-thanh-luan'
  AND NOT EXISTS (SELECT 1 FROM public.dishes d WHERE d.restaurant_id = r.id AND d.name = v.name);

-- 4. Nhà hàng 379 Minh Nga (QL21A, Thôn 4, Thạch Hòa)
INSERT INTO public.restaurants
  (id, name, slug, description, address, latitude, longitude, phone, open_time, close_time,
   open_days, meal_periods, price_min, price_max, google_maps_url, avg_rating, view_count, is_active, is_verified)
VALUES
  ('a1000001-1111-4000-8000-000000000004', 'Nhà hàng 379 Minh Nga', 'nha-hang-379-minh-nga',
   'Nhà hàng ẩm thực đồng quê trên trục QL21A, nổi tiếng với lẩu cua đồng, cá tầm và các món gà đồi tiếp khách, gia đình.',
   'Quốc lộ 21A, Thôn 4, xã Thạch Hòa, Thạch Thất, Hà Nội', 21.0062, 105.5171, '0913379379', '09:00', '22:30',
   ARRAY[1,2,3,4,5,6,7]::integer[], ARRAY['lunch','dinner']::text[], 100000, 280000,
   'https://maps.google.com/?q=21.0062,105.5171', 4.4, 240, true, true)
ON CONFLICT (slug) DO NOTHING;

INSERT INTO public.restaurant_categories (restaurant_id, category_id)
SELECT r.id, c.id FROM public.restaurants r CROSS JOIN public.categories c
WHERE r.slug = 'nha-hang-379-minh-nga' AND c.slug IN ('lau-nuong', 'com-van-phong')
ON CONFLICT DO NOTHING;

INSERT INTO public.dishes (restaurant_id, name, description, price, is_signature, is_available, sort_order)
SELECT r.id, v.name, v.description, v.price, v.sig, true, v.ord
FROM public.restaurants r
CROSS JOIN (VALUES
  ('Lẩu cua đồng bắp bò sườn sụn', 'Nước riêu cua đậm đà, bắp bò hoa, giò tai và rau mồng tơi', 290000, true, 0),
  ('Cá tầm nướng riềng mẻ', 'Cá tầm tươi nướng than hoa thơm nức mùi riềng mẻ', 260000, false, 1),
  ('Lợn mán hấp lá móc mật', 'Thịt lợn bản săn chắc chấm chẩm chéo Tây Bắc', 180000, false, 2),
  ('Rau rừng xào tỏi', 'Rau đặc sản theo mùa xào giòn xanh', 50000, false, 3)
) AS v(name, description, price, sig, ord)
WHERE r.slug = 'nha-hang-379-minh-nga'
  AND NOT EXISTS (SELECT 1 FROM public.dishes d WHERE d.restaurant_id = r.id AND d.name = v.name);

-- 5. Hòa Lạc Viên Restaurant (Xóm 8, QL21, Thạch Hòa)
INSERT INTO public.restaurants
  (id, name, slug, description, address, latitude, longitude, phone, open_time, close_time,
   open_days, meal_periods, price_min, price_max, google_maps_url, avg_rating, view_count, is_active, is_verified)
VALUES
  ('a1000001-1111-4000-8000-000000000005', 'Hòa Lạc Viên Restaurant', 'hoa-lac-vien-restaurant',
   'Không gian nhà vườn rộng rãi gần mặt đường QL21, phục vụ cơm niêu, cá sông và các món nhậu dân dã giá hợp lý.',
   'Xóm 8, Quốc lộ 21, xã Thạch Hòa, Thạch Thất, Hà Nội', 21.0029, 105.5162, '0945112233', '10:00', '22:00',
   ARRAY[1,2,3,4,5,6,7]::integer[], ARRAY['lunch','dinner']::text[], 80000, 220000,
   'https://maps.google.com/?q=21.0029,105.5162', 4.3, 185, true, false)
ON CONFLICT (slug) DO NOTHING;

INSERT INTO public.restaurant_categories (restaurant_id, category_id)
SELECT r.id, c.id FROM public.restaurants r CROSS JOIN public.categories c
WHERE r.slug = 'hoa-lac-vien-restaurant' AND c.slug IN ('lau-nuong', 'com-van-phong')
ON CONFLICT DO NOTHING;

INSERT INTO public.dishes (restaurant_id, name, description, price, is_signature, is_available, sort_order)
SELECT r.id, v.name, v.description, v.price, v.sig, true, v.ord
FROM public.restaurants r
CROSS JOIN (VALUES
  ('Cánh gà chiên nước mắm', 'Cánh gà chiên vàng ruộm áo sốt mắm tỏi ớt', 110000, true, 0),
  ('Cá lăng nướng muối ớt', 'Thịt cá lăng chắc ngọt nướng giòn da', 220000, false, 1),
  ('Lẩu riêu cá chép giòn', 'Cá chép giòn tươi, thì là, dọc mùng và bún tươi', 270000, false, 2)
) AS v(name, description, price, sig, ord)
WHERE r.slug = 'hoa-lac-vien-restaurant'
  AND NOT EXISTS (SELECT 1 FROM public.dishes d WHERE d.restaurant_id = r.id AND d.name = v.name);

-- 6. Cơm Niêu Phú Ông (572 QL21, Khu CNC Hòa Lạc)
INSERT INTO public.restaurants
  (id, name, slug, description, address, latitude, longitude, phone, open_time, close_time,
   open_days, meal_periods, price_min, price_max, google_maps_url, avg_rating, view_count, is_active, is_verified)
VALUES
  ('a1000001-1111-4000-8000-000000000006', 'Cơm Niêu Phú Ông', 'com-nieu-phu-ong',
   'Cơm niêu đập giòn rụm ăn kèm cá kho tộ, thịt rang cháy cạnh, canh cua cà pháo chuẩn vị cơm nhà Bắc Bộ.',
   'Số 572 Quốc lộ 21, Khu CNC Hòa Lạc, Thạch Thất, Hà Nội', 21.0102, 105.5179, '0982572572', '10:00', '21:30',
   ARRAY[1,2,3,4,5,6,7]::integer[], ARRAY['lunch','dinner']::text[], 45000, 120000,
   'https://maps.google.com/?q=21.0102,105.5179', 4.6, 360, true, true)
ON CONFLICT (slug) DO NOTHING;

INSERT INTO public.restaurant_categories (restaurant_id, category_id)
SELECT r.id, c.id FROM public.restaurants r CROSS JOIN public.categories c
WHERE r.slug = 'com-nieu-phu-ong' AND c.slug IN ('com-van-phong', 'com-binh-dan')
ON CONFLICT DO NOTHING;

INSERT INTO public.dishes (restaurant_id, name, description, price, is_signature, is_available, sort_order)
SELECT r.id, v.name, v.description, v.price, v.sig, true, v.ord
FROM public.restaurants r
CROSS JOIN (VALUES
  ('Cơm niêu cá kho tộ', 'Niêu cơm cháy giòn kèm cá bống kho tộ đậm đà', 65000, true, 0),
  ('Cơm niêu sườn xào chua ngọt', 'Sườn non xào sốt chua ngọt, dưa góp và canh rau', 60000, false, 1),
  ('Cơm niêu bò xào thiên lý', 'Thịt bò mềm xào hoa thiên lý, cơm niêu nóng hổi', 70000, false, 2),
  ('Canh cua mồng tơi cà pháo', 'Combo giải nhiệt trưa hè chuẩn cơm nhà', 45000, false, 3)
) AS v(name, description, price, sig, ord)
WHERE r.slug = 'com-nieu-phu-ong'
  AND NOT EXISTS (SELECT 1 FROM public.dishes d WHERE d.restaurant_id = r.id AND d.name = v.name);

-- 7. Quán Cơm Ngon A1 (Khu CNC Hòa Lạc)
INSERT INTO public.restaurants
  (id, name, slug, description, address, latitude, longitude, phone, open_time, close_time,
   open_days, meal_periods, price_min, price_max, google_maps_url, avg_rating, view_count, is_active, is_verified)
VALUES
  ('a1000001-1111-4000-8000-000000000007', 'Quán Cơm Ngon A1', 'quan-com-ngon-a1',
   'Quán cơm văn phòng và sinh viên sạch sẽ ngay khu CNC Hòa Lạc, lên món nhanh, khẩu phần đầy đặn.',
   'Số 572 QL21, Khu CNC Hòa Lạc, Thạch Thất, Hà Nội', 21.0108, 105.5182, '0936111222', '09:30', '20:30',
   ARRAY[1,2,3,4,5,6]::integer[], ARRAY['lunch','dinner']::text[], 30000, 55000,
   'https://maps.google.com/?q=21.0108,105.5182', 4.3, 210, true, false)
ON CONFLICT (slug) DO NOTHING;

INSERT INTO public.restaurant_categories (restaurant_id, category_id)
SELECT r.id, c.id FROM public.restaurants r CROSS JOIN public.categories c
WHERE r.slug = 'quan-com-ngon-a1' AND c.slug IN ('com-van-phong', 'com-binh-dan')
ON CONFLICT DO NOTHING;

INSERT INTO public.dishes (restaurant_id, name, description, price, is_signature, is_available, sort_order)
SELECT r.id, v.name, v.description, v.price, v.sig, true, v.ord
FROM public.restaurants r
CROSS JOIN (VALUES
  ('Cơm sườn cốt lết rim mặn', 'Sườn cốt lết rim tiêu hành kèm trứng ốp và canh', 40000, true, 0),
  ('Cơm gà quay mật ong', 'Đùi gà góc tư quay vàng óng, đồ chua và cơm dẻo', 45000, false, 1),
  ('Cơm thịt kho tàu trứng cút', 'Thịt ba chỉ kho mềm, trứng cút và rau luộc', 35000, false, 2)
) AS v(name, description, price, sig, ord)
WHERE r.slug = 'quan-com-ngon-a1'
  AND NOT EXISTS (SELECT 1 FROM public.dishes d WHERE d.restaurant_id = r.id AND d.name = v.name);

-- 8. Cơm Gà Ruby Hòa Lạc (Tân Xã - Thạch Hòa)
INSERT INTO public.restaurants
  (id, name, slug, description, address, latitude, longitude, phone, open_time, close_time,
   open_days, meal_periods, price_min, price_max, google_maps_url, avg_rating, view_count, is_active, is_verified)
VALUES
  ('a1000001-1111-4000-8000-000000000008', 'Cơm Gà Ruby Hòa Lạc', 'com-ga-ruby-hoa-lac',
   'Quán cơm gà xối mỡ, cơm trộn và mì ý giá sinh viên cực kỳ đông khách FPT vào giờ trưa và tối.',
   'Đường Tân Xã, gần cổng ĐH FPT Hòa Lạc, Thạch Thất, Hà Nội', 21.0149, 105.5318, '0974889900', '09:00', '21:30',
   ARRAY[1,2,3,4,5,6,7]::integer[], ARRAY['lunch','dinner']::text[], 30000, 60000,
   'https://maps.google.com/?q=21.0149,105.5318', 4.5, 380, true, true)
ON CONFLICT (slug) DO NOTHING;

INSERT INTO public.restaurant_categories (restaurant_id, category_id)
SELECT r.id, c.id FROM public.restaurants r CROSS JOIN public.categories c
WHERE r.slug = 'com-ga-ruby-hoa-lac' AND c.slug IN ('com-binh-dan', 'do-an-nhanh')
ON CONFLICT DO NOTHING;

INSERT INTO public.dishes (restaurant_id, name, description, price, is_signature, is_available, sort_order)
SELECT r.id, v.name, v.description, v.price, v.sig, true, v.ord
FROM public.restaurants r
CROSS JOIN (VALUES
  ('Cơm gà xối mỡ da giòn', 'Đùi gà xối mỡ nóng giòn rụm kèm cơm đảo gấc và tương ớt', 38000, true, 0),
  ('Cơm gà sốt mắm tỏi', 'Gà chiên thấm đẫm sốt mắm tỏi cay nhẹ', 42000, false, 1),
  ('Cơm trộn Hàn Quốc Ruby', 'Thịt bò băm, kim chi, trứng ốp lòng đào và rong biển', 45000, false, 2),
  ('Cơm sườn nướng mật ong', 'Sườn nướng mềm thơm kèm dưa góp', 40000, false, 3)
) AS v(name, description, price, sig, ord)
WHERE r.slug = 'com-ga-ruby-hoa-lac'
  AND NOT EXISTS (SELECT 1 FROM public.dishes d WHERE d.restaurant_id = r.id AND d.name = v.name);

-- 9. Phở Cồ Hòa Lạc (Ngã 3 Hòa Lạc)
INSERT INTO public.restaurants
  (id, name, slug, description, address, latitude, longitude, phone, open_time, close_time,
   open_days, meal_periods, price_min, price_max, google_maps_url, avg_rating, view_count, is_active, is_verified)
VALUES
  ('a1000001-1111-4000-8000-000000000009', 'Phở Cồ Hòa Lạc', 'pho-co-hoa-lac',
   'Phở bò gia truyền Nam Định tại Hòa Lạc, nước dùng thanh ngọt ninh xương ống, bánh phở mềm, quẩy giòn.',
   'Ngã 3 Hòa Lạc, xã Thạch Hòa, Thạch Thất, Hà Nội', 21.0021, 105.5198, '0915667788', '05:30', '21:30',
   ARRAY[1,2,3,4,5,6,7]::integer[], ARRAY['breakfast','lunch','dinner']::text[], 35000, 65000,
   'https://maps.google.com/?q=21.0021,105.5198', 4.6, 410, true, true)
ON CONFLICT (slug) DO NOTHING;

INSERT INTO public.restaurant_categories (restaurant_id, category_id)
SELECT r.id, c.id FROM public.restaurants r CROSS JOIN public.categories c
WHERE r.slug = 'pho-co-hoa-lac' AND c.slug IN ('pho-bun')
ON CONFLICT DO NOTHING;

INSERT INTO public.dishes (restaurant_id, name, description, price, is_signature, is_available, sort_order)
SELECT r.id, v.name, v.description, v.price, v.sig, true, v.ord
FROM public.restaurants r
CROSS JOIN (VALUES
  ('Phở bò tái chín đặc biệt', 'Bò tái mềm, nạm gầu giòn, nước dùng đậm vị thảo quả quế hồi', 50000, true, 0),
  ('Phở bò sốt vang', 'Thịt gân bò hầm rượu vang đỏ sánh thơm, ăn kèm bánh phở hoặc bánh mì', 50000, false, 1),
  ('Phở bò tái lăn', 'Thịt bò xào tỏi cháy cạnh thơm lừng', 45000, false, 2),
  ('Cơm rang dưa bò', 'Cơm rang nóng giòn với dưa cải chua và thịt bò', 45000, false, 3)
) AS v(name, description, price, sig, ord)
WHERE r.slug = 'pho-co-hoa-lac'
  AND NOT EXISTS (SELECT 1 FROM public.dishes d WHERE d.restaurant_id = r.id AND d.name = v.name);

-- 10. Phở Mạnh Cường (Thạch Hòa)
INSERT INTO public.restaurants
  (id, name, slug, description, address, latitude, longitude, phone, open_time, close_time,
   open_days, meal_periods, price_min, price_max, google_maps_url, avg_rating, view_count, is_active, is_verified)
VALUES
  ('a1000001-1111-4000-8000-000000000010', 'Phở Mạnh Cường', 'pho-manh-cuong-hoa-lac',
   'Quán ăn sáng quen thuộc của dân công nghệ và sinh viên Hòa Lạc với phở bò, bún bò và miến ngan.',
   'Thôn 2, xã Thạch Hòa, Thạch Thất, Hà Nội', 21.0044, 105.5204, '0989223344', '05:30', '13:30',
   ARRAY[1,2,3,4,5,6,7]::integer[], ARRAY['breakfast','lunch']::text[], 35000, 55000,
   'https://maps.google.com/?q=21.0044,105.5204', 4.4, 195, true, false)
ON CONFLICT (slug) DO NOTHING;

INSERT INTO public.restaurant_categories (restaurant_id, category_id)
SELECT r.id, c.id FROM public.restaurants r CROSS JOIN public.categories c
WHERE r.slug = 'pho-manh-cuong-hoa-lac' AND c.slug IN ('pho-bun')
ON CONFLICT DO NOTHING;

INSERT INTO public.dishes (restaurant_id, name, description, price, is_signature, is_available, sort_order)
SELECT r.id, v.name, v.description, v.price, v.sig, true, v.ord
FROM public.restaurants r
CROSS JOIN (VALUES
  ('Phở bò tái nạm', 'Bánh phở tươi cùng thịt tái, nạm gầu béo ngậy', 40000, true, 0),
  ('Phở gà ta chặt', 'Gà ta da vàng giòn, nước dùng trong ngọt', 40000, false, 1),
  ('Bún bò gân', 'Gân bò hầm nhừ mềm tan trong miệng', 45000, false, 2)
) AS v(name, description, price, sig, ord)
WHERE r.slug = 'pho-manh-cuong-hoa-lac'
  AND NOT EXISTS (SELECT 1 FROM public.dishes d WHERE d.restaurant_id = r.id AND d.name = v.name);

-- 11. Bún Bảy Cường (Thôn 4, Thạch Hòa)
INSERT INTO public.restaurants
  (id, name, slug, description, address, latitude, longitude, phone, open_time, close_time,
   open_days, meal_periods, price_min, price_max, google_maps_url, avg_rating, view_count, is_active, is_verified)
VALUES
  ('a1000001-1111-4000-8000-000000000011', 'Bún Bảy Cường', 'bun-bay-cuong',
   'Chuyên bún cá rô đồng, bún riêu cua và bún mọc buổi sáng, giá bình dân, phục vụ cực nhanh kịp giờ lên lớp.',
   'Thôn 4, xã Thạch Hòa, Thạch Thất, Hà Nội', 21.0071, 105.5189, '0971556677', '06:00', '13:30',
   ARRAY[1,2,3,4,5,6,7]::integer[], ARRAY['breakfast','lunch']::text[], 25000, 45000,
   'https://maps.google.com/?q=21.0071,105.5189', 4.5, 225, true, false)
ON CONFLICT (slug) DO NOTHING;

INSERT INTO public.restaurant_categories (restaurant_id, category_id)
SELECT r.id, c.id FROM public.restaurants r CROSS JOIN public.categories c
WHERE r.slug = 'bun-bay-cuong' AND c.slug IN ('pho-bun')
ON CONFLICT DO NOTHING;

INSERT INTO public.dishes (restaurant_id, name, description, price, is_signature, is_available, sort_order)
SELECT r.id, v.name, v.description, v.price, v.sig, true, v.ord
FROM public.restaurants r
CROSS JOIN (VALUES
  ('Bún cá rô đồng giòn', 'Cá rô rán giòn không xương, dọc mùng và rau cần', 35000, true, 0),
  ('Bún riêu cua bò giò', 'Riêu cua đồng chưng gạch, thịt bò chần và giò tai', 40000, false, 1),
  ('Bún mọc sườn chua', 'Sườn sụn ninh mềm, mọc nấm hương thanh ngọt', 35000, false, 2)
) AS v(name, description, price, sig, ord)
WHERE r.slug = 'bun-bay-cuong'
  AND NOT EXISTS (SELECT 1 FROM public.dishes d WHERE d.restaurant_id = r.id AND d.name = v.name);

-- 12. Highlands Coffee - ĐH FPT Hòa Lạc
INSERT INTO public.restaurants
  (id, name, slug, description, address, latitude, longitude, phone, open_time, close_time,
   open_days, meal_periods, price_min, price_max, google_maps_url, avg_rating, view_count, is_active, is_verified)
VALUES
  ('a1000001-1111-4000-8000-000000000012', 'Highlands Coffee - ĐH FPT Hòa Lạc', 'highlands-coffee-fpt-hoa-lac',
   'Điểm hẹn quen thuộc của sinh viên và giảng viên ĐH FPT để họp nhóm, chạy deadline với wifi mạnh và điều hòa mát.',
   'Khuôn viên Đại học FPT, Khu CNC Hòa Lạc, Thạch Thất, Hà Nội', 21.0124, 105.5256, '19001755', '07:00', '22:00',
   ARRAY[1,2,3,4,5,6,7]::integer[], ARRAY['all_day']::text[], 29000, 69000,
   'https://maps.google.com/?q=21.0124,105.5256', 4.7, 510, true, true)
ON CONFLICT (slug) DO NOTHING;

INSERT INTO public.restaurant_categories (restaurant_id, category_id)
SELECT r.id, c.id FROM public.restaurants r CROSS JOIN public.categories c
WHERE r.slug = 'highlands-coffee-fpt-hoa-lac' AND c.slug IN ('ca-phe', 'banh-mi', 'tra-sua')
ON CONFLICT DO NOTHING;

INSERT INTO public.dishes (restaurant_id, name, description, price, is_signature, is_available, sort_order)
SELECT r.id, v.name, v.description, v.price, v.sig, true, v.ord
FROM public.restaurants r
CROSS JOIN (VALUES
  ('PhinDi Hạnh Nhân (M)', 'Cà phê phin dịu nhẹ hòa quyện sữa và siro hạnh nhân', 45000, true, 0),
  ('Trà Sen Vàng (M)', 'Trà ô long thanh mát, hạt sen bùi và lớp kem sữa', 45000, true, 1),
  ('Freeze Trà Xanh (M)', 'Trà xanh đá xay cùng thạch giòn và kem tươi', 55000, false, 2),
  ('Bánh mì que pate', 'Bánh mì que giòn nóng nhân pate đặc trưng', 19000, false, 3)
) AS v(name, description, price, sig, ord)
WHERE r.slug = 'highlands-coffee-fpt-hoa-lac'
  AND NOT EXISTS (SELECT 1 FROM public.dishes d WHERE d.restaurant_id = r.id AND d.name = v.name);

-- 13. Twitter Beans Coffee Hòa Lạc
INSERT INTO public.restaurants
  (id, name, slug, description, address, latitude, longitude, phone, open_time, close_time,
   open_days, meal_periods, price_min, price_max, google_maps_url, avg_rating, view_count, is_active, is_verified)
VALUES
  ('a1000001-1111-4000-8000-000000000013', 'Twitter Beans Coffee Hòa Lạc', 'twitter-beans-coffee-hoa-lac',
   'Không gian làm việc chuyên nghiệp ngay Khu CNC Hòa Lạc, phù hợp gặp đối tác, học tập và thưởng thức cà phê máy.',
   'Khu Công nghệ cao Hòa Lạc, Thạch Thất, Hà Nội', 21.0112, 105.5228, '02432009988', '07:30', '21:30',
   ARRAY[1,2,3,4,5,6,7]::integer[], ARRAY['all_day']::text[], 35000, 70000,
   'https://maps.google.com/?q=21.0112,105.5228', 4.5, 275, true, true)
ON CONFLICT (slug) DO NOTHING;

INSERT INTO public.restaurant_categories (restaurant_id, category_id)
SELECT r.id, c.id FROM public.restaurants r CROSS JOIN public.categories c
WHERE r.slug = 'twitter-beans-coffee-hoa-lac' AND c.slug IN ('ca-phe', 'nuoc-ep')
ON CONFLICT DO NOTHING;

INSERT INTO public.dishes (restaurant_id, name, description, price, is_signature, is_available, sort_order)
SELECT r.id, v.name, v.description, v.price, v.sig, true, v.ord
FROM public.restaurants r
CROSS JOIN (VALUES
  ('Caramel Macchiato', 'Espresso Ý hòa cùng sữa tươi đánh bọt và sốt caramel', 55000, true, 0),
  ('Trà đào cam sả Twitter Beans', 'Trà đào thanh mát kèm lát cam vàng tươi', 49000, false, 1),
  ('Bạc xỉu đá', 'Cà phê pha máy đậm vị cân bằng sữa đặc', 39000, false, 2),
  ('Bánh Croissant bơ tỏi', 'Bánh sừng bò nướng giòn thơm mùi bơ Pháp', 35000, false, 3)
) AS v(name, description, price, sig, ord)
WHERE r.slug = 'twitter-beans-coffee-hoa-lac'
  AND NOT EXISTS (SELECT 1 FROM public.dishes d WHERE d.restaurant_id = r.id AND d.name = v.name);

-- 14. Hola Sun Coffee (Gần ĐHQGHN & FPT)
INSERT INTO public.restaurants
  (id, name, slug, description, address, latitude, longitude, phone, open_time, close_time,
   open_days, meal_periods, price_min, price_max, google_maps_url, avg_rating, view_count, is_active, is_verified)
VALUES
  ('a1000001-1111-4000-8000-000000000014', 'Hola Sun Coffee', 'hola-sun-coffee',
   'Quán cà phê phong cách tối giản nhiều cây xanh và ánh sáng tự nhiên, nhiều ổ cắm điện lý tưởng để học bài.',
   'Thôn Tân Xã, gần cổng ĐH FPT & ĐHQGHN, Thạch Thất, Hà Nội', 21.0161, 105.5331, '0963445566', '07:00', '23:00',
   ARRAY[1,2,3,4,5,6,7]::integer[], ARRAY['all_day','late_night']::text[], 25000, 55000,
   'https://maps.google.com/?q=21.0161,105.5331', 4.8, 460, true, true)
ON CONFLICT (slug) DO NOTHING;

INSERT INTO public.restaurant_categories (restaurant_id, category_id)
SELECT r.id, c.id FROM public.restaurants r CROSS JOIN public.categories c
WHERE r.slug = 'hola-sun-coffee' AND c.slug IN ('ca-phe', 'nuoc-ep')
ON CONFLICT DO NOTHING;

INSERT INTO public.dishes (restaurant_id, name, description, price, is_signature, is_available, sort_order)
SELECT r.id, v.name, v.description, v.price, v.sig, true, v.ord
FROM public.restaurants r
CROSS JOIN (VALUES
  ('Cà phê muối kem béo', 'Cà phê phin đậm đà phủ lớp kem muối mặn ngọt hài hòa', 35000, true, 0),
  ('Matcha Latte kem cheese', 'Bột matcha Uji Nhật kết hợp sữa tươi và kem cheese', 42000, false, 1),
  ('Trà ổi hồng chanh dây', 'Đồ uống giải nhiệt chua ngọt mát lạnh', 35000, false, 2),
  ('Cacao nóng / đá', 'Cacao nguyên chất béo thơm hợp buổi tối se lạnh', 32000, false, 3)
) AS v(name, description, price, sig, ord)
WHERE r.slug = 'hola-sun-coffee'
  AND NOT EXISTS (SELECT 1 FROM public.dishes d WHERE d.restaurant_id = r.id AND d.name = v.name);

-- 15. Bay Coffee Hòa Lạc (QL21, Thạch Hòa)
INSERT INTO public.restaurants
  (id, name, slug, description, address, latitude, longitude, phone, open_time, close_time,
   open_days, meal_periods, price_min, price_max, google_maps_url, avg_rating, view_count, is_active, is_verified)
VALUES
  ('a1000001-1111-4000-8000-000000000015', 'Bay Coffee Hòa Lạc', 'bay-coffee-hoa-lac',
   'Quán cà phê sân vườn yên tĩnh gần thiên nhiên trên mặt đường QL21, có đồ uống đa dạng và đồ ăn nhẹ buổi sáng.',
   'Đường Quốc lộ 21, xã Thạch Hòa, Thạch Thất, Hà Nội', 21.0051, 105.5168, '0919778899', '07:00', '22:30',
   ARRAY[1,2,3,4,5,6,7]::integer[], ARRAY['all_day']::text[], 25000, 58000,
   'https://maps.google.com/?q=21.0051,105.5168', 4.4, 175, true, false)
ON CONFLICT (slug) DO NOTHING;

INSERT INTO public.restaurant_categories (restaurant_id, category_id)
SELECT r.id, c.id FROM public.restaurants r CROSS JOIN public.categories c
WHERE r.slug = 'bay-coffee-hoa-lac' AND c.slug IN ('ca-phe', 'nuoc-ep')
ON CONFLICT DO NOTHING;

INSERT INTO public.dishes (restaurant_id, name, description, price, is_signature, is_available, sort_order)
SELECT r.id, v.name, v.description, v.price, v.sig, true, v.ord
FROM public.restaurants r
CROSS JOIN (VALUES
  ('Cà phê cốt dừa đá xay', 'Cà phê đen đánh bông cùng nước cốt dừa béo ngậy', 42000, true, 0),
  ('Nước ép dứa chanh leo', 'Trái cây tươi ép nguyên chất nhiều vitamin', 35000, false, 1),
  ('Trà vải hoa hồng', 'Trà thơm hương hoa hồng và trái vải ngọt thanh', 38000, false, 2)
) AS v(name, description, price, sig, ord)
WHERE r.slug = 'bay-coffee-hoa-lac'
  AND NOT EXISTS (SELECT 1 FROM public.dishes d WHERE d.restaurant_id = r.id AND d.name = v.name);

-- 16. Cafe Hòa Lạc Quán (Ngã ba Hòa Lạc)
INSERT INTO public.restaurants
  (id, name, slug, description, address, latitude, longitude, phone, open_time, close_time,
   open_days, meal_periods, price_min, price_max, google_maps_url, avg_rating, view_count, is_active, is_verified)
VALUES
  ('a1000001-1111-4000-8000-000000000016', 'Cafe Hòa Lạc Quán', 'cafe-hoa-lac-quan',
   'Không gian sân vườn rộng rãi nhiều cây xanh ngay khu vực ngã ba Hòa Lạc, phù hợp thư giãn cuối tuần.',
   'Thôn 2, xã Thạch Hòa (Ngã ba Hòa Lạc), Thạch Thất, Hà Nội', 21.0016, 105.5206, '0904223311', '06:30', '22:30',
   ARRAY[1,2,3,4,5,6,7]::integer[], ARRAY['all_day']::text[], 22000, 50000,
   'https://maps.google.com/?q=21.0016,105.5206', 4.3, 150, true, false)
ON CONFLICT (slug) DO NOTHING;

INSERT INTO public.restaurant_categories (restaurant_id, category_id)
SELECT r.id, c.id FROM public.restaurants r CROSS JOIN public.categories c
WHERE r.slug = 'cafe-hoa-lac-quan' AND c.slug IN ('ca-phe')
ON CONFLICT DO NOTHING;

INSERT INTO public.dishes (restaurant_id, name, description, price, is_signature, is_available, sort_order)
SELECT r.id, v.name, v.description, v.price, v.sig, true, v.ord
FROM public.restaurants r
CROSS JOIN (VALUES
  ('Cà phê nâu đá truyền thống', 'Cà phê phin đậm đà pha cùng sữa đặc', 25000, true, 0),
  ('Sinh tố bơ sáp', 'Bơ sáp xay mịn cùng sữa tươi và sữa đặc', 38000, false, 1),
  ('Trà chanh mật ong gừng', 'Thức uống ấm dịu cho buổi sáng sớm', 28000, false, 2)
) AS v(name, description, price, sig, ord)
WHERE r.slug = 'cafe-hoa-lac-quan'
  AND NOT EXISTS (SELECT 1 FROM public.dishes d WHERE d.restaurant_id = r.id AND d.name = v.name);

-- 17. Mixue Hòa Lạc - Tân Xã
INSERT INTO public.restaurants
  (id, name, slug, description, address, latitude, longitude, phone, open_time, close_time,
   open_days, meal_periods, price_min, price_max, google_maps_url, avg_rating, view_count, is_active, is_verified)
VALUES
  ('a1000001-1111-4000-8000-000000000017', 'Mixue Tân Xã - Hòa Lạc', 'mixue-tan-xa-hoa-lac',
   'Kem tươi, hồng trà kem và trà sữa trân châu giá cực kỳ sinh viên tại khu vực hồ Tân Xã - cổng ĐH FPT.',
   'Trục đường chính Tân Xã, gần hồ Tân Xã, Thạch Thất, Hà Nội', 21.0155, 105.5342, '0981101010', '08:30', '22:30',
   ARRAY[1,2,3,4,5,6,7]::integer[], ARRAY['all_day']::text[], 10000, 35000,
   'https://maps.google.com/?q=21.0155,105.5342', 4.6, 490, true, true)
ON CONFLICT (slug) DO NOTHING;

INSERT INTO public.restaurant_categories (restaurant_id, category_id)
SELECT r.id, c.id FROM public.restaurants r CROSS JOIN public.categories c
WHERE r.slug = 'mixue-tan-xa-hoa-lac' AND c.slug IN ('tra-sua', 'nuoc-ep')
ON CONFLICT DO NOTHING;

INSERT INTO public.dishes (restaurant_id, name, description, price, is_signature, is_available, sort_order)
SELECT r.id, v.name, v.description, v.price, v.sig, true, v.ord
FROM public.restaurants r
CROSS JOIN (VALUES
  ('Kem tươi ốc quế', 'Kem vani mịn mát giá siêu hạt dẻ cho sinh viên', 10000, true, 0),
  ('Sữa kem lắc dâu tây', 'Kem tươi hòa quyện mứt dâu tây chua ngọt', 25000, true, 1),
  ('Trà sữa bá vương', 'Trà sữa đầy topping trân châu, thạch dừa và pudding', 30000, false, 2),
  ('Nước chanh tươi lạnh', 'Nước chanh tươi ép mát lạnh giải khát ngày hè', 20000, false, 3)
) AS v(name, description, price, sig, ord)
WHERE r.slug = 'mixue-tan-xa-hoa-lac'
  AND NOT EXISTS (SELECT 1 FROM public.dishes d WHERE d.restaurant_id = r.id AND d.name = v.name);

-- 18. Tê Tê Chicken & Mì Cay Hòa Lạc (Tân Xã)
INSERT INTO public.restaurants
  (id, name, slug, description, address, latitude, longitude, phone, open_time, close_time,
   open_days, meal_periods, price_min, price_max, google_maps_url, avg_rating, view_count, is_active, is_verified)
VALUES
  ('a1000001-1111-4000-8000-000000000018', 'Tê Tê Chicken & Mì Cay Hòa Lạc', 'te-te-chicken-hoa-lac',
   'Thiên đường ăn vặt sinh viên FPT tại Tân Xã: gà rán không xương sốt cay ngọt, Rose Tokbokki, mì cay 7 cấp độ.',
   'Khu trọ Tân Xã, gần ĐH FPT Hòa Lạc, Thạch Thất, Hà Nội', 21.0168, 105.5305, '0979686868', '10:00', '23:00',
   ARRAY[1,2,3,4,5,6,7]::integer[], ARRAY['lunch','dinner','late_night']::text[], 25000, 95000,
   'https://maps.google.com/?q=21.0168,105.5305', 4.7, 435, true, true)
ON CONFLICT (slug) DO NOTHING;

INSERT INTO public.restaurant_categories (restaurant_id, category_id)
SELECT r.id, c.id FROM public.restaurants r CROSS JOIN public.categories c
WHERE r.slug = 'te-te-chicken-hoa-lac' AND c.slug IN ('do-an-nhanh', 'pho-bun')
ON CONFLICT DO NOTHING;

INSERT INTO public.dishes (restaurant_id, name, description, price, is_signature, is_available, sort_order)
SELECT r.id, v.name, v.description, v.price, v.sig, true, v.ord
FROM public.restaurants r
CROSS JOIN (VALUES
  ('Gà rán không xương sốt cay ngọt', 'Miếng gà giòn rụm phủ sốt Hàn Quốc và mè rang', 49000, true, 0),
  ('Mì cay hải sản cấp độ 1-7', 'Mì Hàn Quốc cùng tôm, mực, bò Mỹ, xúc xích và kim chi', 45000, true, 1),
  ('Rose Tokbokki phô mai', 'Bánh gạo mềm dẻo sốt kem béo cay nhẹ, phủ phô mai kéo sợi', 55000, false, 2),
  ('Mì trộn Indomie full topping', 'Mì trộn trứng ốp, xúc xích, viên chiên và gà popcorn', 35000, false, 3)
) AS v(name, description, price, sig, ord)
WHERE r.slug = 'te-te-chicken-hoa-lac'
  AND NOT EXISTS (SELECT 1 FROM public.dishes d WHERE d.restaurant_id = r.id AND d.name = v.name);

COMMIT;

-- Kiểm tra kết quả sau khi chạy
SELECT count(*) AS tong_quan_hoat_dong,
       (SELECT count(*) FROM public.dishes) AS tong_mon_an
FROM public.restaurants
WHERE is_active = true;
