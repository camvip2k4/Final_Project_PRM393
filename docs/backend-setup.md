# Supabase riêng và Groq

## Ranh giới an toàn
Không áp dụng SQL vào database web tham khảo. Tạo project Supabase riêng dành cho PRM393. Trước mọi schema/data change trên một database đã có dữ liệu, tạo backup và kiểm tra khả năng khôi phục; không dùng reset để sửa nhanh database thật.

Source database: `supabase/migrations/`. Config cục bộ: `supabase/config.toml`. Mỗi migration có thứ tự theo tên; không copy riêng một đoạn policy rồi bỏ qua các hàm/GRANT liên quan.

## Dựng database
Cài Supabase CLI theo hướng dẫn chính thức khi cần deploy. Source không yêu cầu Next.js.

```sh
supabase login
supabase link --project-ref YOUR_NEW_PROJECT_REF
supabase db push --dry-run
# Chỉ sau backup/kiểm tra target và duyệt danh sách migration:
supabase db push
```

Các lệnh trên thay đổi hạ tầng thật và do người vận hành thực hiện sau khi xác nhận project mới. Có thể chạy từng migration theo thứ tự qua SQL Editor nếu không dùng CLI; phải đọc toàn bộ script, kiểm tra backup trước. Không gửi connection string hay password vào chat.

## Tài khoản và quyền
Supabase Auth quản lý email/password/OAuth, trigger tạo profiles. Khách hàng mặc định không được đổi role/is_active. Admin đổi quyền qua admin_set_user; chủ quán cập nhật quán qua upsert_restaurant; moderation dùng RPC.

Tạo tài khoản admin đầu tiên bằng cách đăng ký và xác thực email, sau đó người quản lý database nâng đúng profiles.id thành admin qua SQL Editor của project mới. Đây là thao tác đặc quyền ngoài ứng dụng, phải lưu bằng chứng và backup theo quy tắc vận hành. Không có admin mặc định hoặc mật khẩu mặc định trong source.

Profiles riêng tư có thông tin liên lạc; public_profiles chỉ cung cấp tên/ảnh để hiển thị tác giả review. Public catalog và dữ liệu riêng tư được tách bằng RLS. Storage gồm avatars, restaurant-media và private review-media; SQL sở hữu policy và giới hạn tải tệp.

## Xác thực và deep link
Trong Supabase Dashboard → Authentication → URL Configuration, thêm redirect:

```text
com.prm393.holafood://auth-callback
```

Bật xác thực email và cấu hình email/SMTP cho hạn mức demo thực tế. Google login cần bật Google provider và cấu hình OAuth client của chính project mới; không dùng OAuth secret của web. AndroidManifest đã đăng ký callback, Supabase Flutter xử lý phiên theo PKCE; email recovery và lời mời owner mở lại app.

## Cấu hình Groq
Tạo key trong Groq Console theo lựa chọn của người dùng. Key được lưu trong secrets của Supabase Edge Functions, không trong config/local.json hoặc Dart.

Backend cần các biến: GROQ_API_KEY, GROQ_MODEL cùng biến Supabase do nền tảng cung cấp (SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY). Chọn model còn hoạt động theo tài liệu Groq; tài liệu API tại thời điểm triển khai minh họa `llama-3.3-70b-versatile`, nhưng source yêu cầu GROQ_MODEL rõ ràng thay vì cam kết tên model tồn tại mãi.

Có thể nhập secrets trong Supabase Dashboard. Nếu dùng CLI, chạy lệnh thiết lập theo cú pháp CLI hiện tại bằng tệp bí mật local, không đặt giá trị trực tiếp trong command history và không commit tệp. Không sử dụng credential web cũ.

```sh
supabase functions deploy food-chat
supabase functions deploy admin-create-owner
```

Config `verify_jwt=false` không có nghĩa bỏ xác thực: mỗi handler tự kiểm tra bearer với Supabase Auth để hỗ trợ signing keys mới, rồi kiểm tra tài khoản active/role. Không bỏ các bước này.

Chatbot chỉ gửi câu hỏi/lịch sử cần thiết và catalog công khai sang Groq. ID đề xuất phải hợp lệ trong catalog. Chi phí/hạn mức do tài khoản Groq và Supabase quyết định; chưa gọi dịch vụ thật khi chưa được cấu hình.

## Dữ liệu ban đầu
Theo yêu cầu bổ sung, `supabase/seed.sql` cung cấp **dữ liệu mẫu để thử nghiệm** trích từ `Project/HolaFood/data.md`: 10 danh mục, 10 quán, 11 liên kết quán–danh mục và 35 món. Đây không phải catalog doanh nghiệp đã xác minh. `FoodiHoLa.md` mục 11.4 chỉ chứa tập con trùng 10 danh mục/2 quán; ưu tiên bản đầy đủ data.md (ví dụ Phở Hòa Lạc đóng 14:00 thay vì 11:00 ở bản SQL phác thảo).

Sau khi áp dụng đủ sáu migration và **sao lưu database đích**, mở SQL Editor của Supabase project mobile riêng với role postgres, dán toàn bộ `supabase/seed.sql` rồi Run. Script có transaction; chạy lại không tạo trùng danh mục/quán/menu cùng tên trong quán, không UPDATE/DELETE dữ liệu sẵn có. Liên kết danh mục và món dùng ID tra theo slug thực trong database, không giả định ID danh mục 1..10. Script bổ sung liên kết/món còn thiếu cho quán có cùng slug, vì vậy vẫn cần kiểm tra target trước khi chạy.

Giữ tên, mô tả, địa chỉ, số điện thoại mẫu, tọa độ, giờ/ngày/bữa phục vụ, mức giá và menu trong source. Không tạo user/profile/review; owner_id ban đầu NULL, admin gán chủ quán sau bằng tài khoản thật. Rating/count ngẫu nhiên và badge verified của mock không được nhập: rating/count mặc định 0, verified=false. Bỏ color/is_fast_food vì schema mobile không có; ảnh placeholder tương đối không phải URL HTTPS nên không nhập, ảnh/thumbnail để NULL. Không bổ sung ảnh hay quán tự bịa.

Giá/quán/điện thoại mẫu cần được xác minh hoặc thay bằng dữ liệu thật trước khi sử dụng ngoài đồ án. Không coi kết quả AI từ catalog mẫu là dữ liệu địa điểm thực tế. Dữ liệu production cần export nguồn được phép và ánh xạ owner/auth IDs, không copy mật khẩu, token hoặc hồ sơ khách hàng.

Có thể tái sinh/đối chiếu SQL với source bằng `node scripts/generate-web-catalog-seed.mjs` và `node scripts/generate-web-catalog-seed.mjs --check` từ thư mục project mobile; script chỉ đọc literal tĩnh, không thực thi code web. Kiểm thử migration/PGlite trong `supabase/tests/local-migrations.ts` cũng kiểm tra seed và chạy lặp không ghi đè.

## Vận hành
Theo dõi logs Edge Functions trong project Supabase riêng; không log key/JWT/nội dung nhạy cảm. Khi sửa schema, dùng migration mới và backup; khi thay đổi model, kiểm tra lại gợi ý/timeout/quota bằng dữ liệu thật. Quy trình rollback phải dựa trên backup được kiểm tra, không drop/reset project đang dùng.
