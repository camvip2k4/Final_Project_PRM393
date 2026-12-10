# Kiến trúc ứng dụng

## Thành phần và trách nhiệm
- Flutter/Dart cung cấp toàn bộ màn hình native Android, không WebView, không phụ thuộc server Next.js.
- Provider quản lý SessionController: phiên đăng nhập, hồ sơ/vai trò, trạng thái tải/lỗi và recovery. Màn hình giữ trạng thái UI cục bộ; Repository sở hữu các truy vấn Supabase và RPC.
- Supabase Auth quản lý danh tính; PostgreSQL là nguồn dữ liệu, RLS/RPC bảo vệ thao tác thực. Ẩn nút chỉ là UX, không phải kiểm soát quyền.
- Supabase Storage lưu ảnh/video. Review media private, ký URL sau khi kiểm tra quyền; avatar và nội dung quán công khai có policy upload theo vai trò/chủ sở hữu.
- Edge Functions kiểm tra bearer/role trước khi gọi dịch vụ đặc quyền. food-chat gọi Groq; admin-create-owner dùng Supabase Auth để mời chủ quán bằng email thật.

## Luồng điển hình
Khám phá gọi Repository để lấy catalog công khai, lọc/tìm kiếm và mở chi tiết. Detail tăng lượt xem thông qua RPC có cơ chế chống lặp, không cho client tự tăng counter.

Gửi review tải bytes vào private storage trước, sau đó submit_review ghi nội dung và metadata media trong một transaction. Nếu một metadata không hợp lệ thì toàn transaction rollback. Review pending chỉ hiển thị cho tác giả/admin. Admin duyệt bằng RPC; trigger cập nhật rating/count. Mỗi người chỉ được một review/quán theo UNIQUE constraint, không dựa vào check UI.

Đăng ký quán tạo request_data và pending request. Admin approve trong transaction tạo quán, danh mục/menu/ảnh từ payload hợp lệ, nâng vai trò đúng người gửi và cập nhật trạng thái. Chủ quán đã có quyền có thể tạo trực tiếp quán riêng theo nghiệp vụ web; không được tự xác minh hoặc gán quán cho tài khoản khác.

AI nhận message/session_id từ Flutter; backend kiểm tra người dùng và lease/rate limit. Backend đọc catalog công khai giới hạn 30 quán, 8 món/quán và 12 tin nhắn gần nhất để giới hạn dữ liệu/chi phí. Groq chọn tối đa 5 ID hợp lệ. Backend dựng thông tin gợi ý từ catalog thay vì tin vào tên/giá do mô hình viết. Lịch sử được lưu theo user; Flutter loại bỏ kết quả async cũ khi đổi tài khoản/hội thoại.

## Giới hạn có chủ đích
- Không có offline catalog/sync. Mạng lỗi có thông báo và thử lại, không thay bằng dữ liệu giả.
- Catalog UI đọc theo trang 200 đến hết, phù hợp đồ án nhỏ; nếu tăng quy mô cần chuyển search/filter sang server và UI phân trang thay vì tải toàn bộ. AI chỉ xét tập ứng viên giới hạn nêu trên, chưa phải tìm kiếm ngữ nghĩa toàn catalog.
- Lịch mở cửa theo dữ liệu nhập và thời gian thiết bị; không chứng minh quán đang phục vụ thực tế tức thời.
- APK thử nghiệm Release dùng debug signing. Phát hành cửa hàng cần khóa ký riêng và yêu cầu Play Store hiện hành, không nằm trong phạm vi này.
- SQL test WASM không kiểm chứng Supabase gateway, SMTP/OAuth, MIME byte inspection hoặc concurrency nhiều connection thật.

## Dữ liệu chính
Profiles, categories, restaurants, restaurant_categories, restaurant_images, dishes, reviews, review_images, review_videos, restaurant_videos, restaurant_requests, review_helpful, chat_sessions, chat_messages, restaurant_visits và site_metrics. DDL/constraints/index/policy/RPC được quản lý trong supabase/migrations, không sao chép SQL vào tài liệu này.

## Bảo mật và vận hành
Session lưu bằng FlutterSecureStorage, không SharedPreferences cho credential chính. Android tắt backup để tránh sao lưu phiên. Publishable Supabase key được phép có trong app; Groq/service-role key chỉ server. Người dùng có thông báo trước khi gửi chat sang Groq. Chỉ thông tin catalog công khai và lịch sử cần thiết được gửi, không tự đính kèm hồ sơ/phone/email.

Tạo admin đầu do người vận hành project riêng thực hiện; không có backdoor hoặc tài khoản mặc định. Mọi migration/data mutation trên database có dữ liệu cần backup trước. Source web tham khảo không bị sửa và không dùng secrets của web.
