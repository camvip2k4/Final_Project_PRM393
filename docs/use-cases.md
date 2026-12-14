# HolaFood: phạm vi nghiệp vụ và kiểm chứng

## Nguồn và giới hạn
Ứng dụng Flutter độc lập cho PRM393. Web tham khảo nằm ở `../../Project/HolaFood/HolaFood_git/foodihola_src` tính từ thư mục docs này. Thiết kế luồng và mô hình dữ liệu được chuyển từ web; không tái sử dụng tài khoản, mật khẩu, cấu hình bí mật hoặc database web. Không mặc định coi các chức năng chỉ ghi trong tài liệu web là đã tồn tại.

## Khách hàng và khách vãng lai
- Danh sách và bản đồ quán công khai, chi tiết/giờ/giá/menu/ảnh/video.
- Tìm kiếm không dấu quán/món; danh mục, ngân sách, rating, giờ mở, bữa phục vụ; sắp xếp giá/rating/lượt xem/review/mới nhất/giá trị; định vị và khoảng cách khi được cấp quyền.
- Gọi quán, chỉ đường, sao chép thông tin.
- Email/password, đăng ký/xác thực, Google OAuth, quên/đặt lại mật khẩu, đăng xuất.
- Hồ sơ và avatar, thống kê và trạng thái đánh giá cá nhân.
- Review một lần mỗi tài khoản/quán, 5 tiêu chí, nội dung 20–5.000 ký tự, tối đa 5 ảnh và 1 video; chờ admin duyệt; lượt hữu ích bật/tắt.
- Gửi yêu cầu đăng ký quán và theo dõi kết quả.

## Chủ quán
- Tổng quan lượt xem/menu/rating/review, chọn quán đang quản lý.
- Tạo/cập nhật thông tin quán, tọa độ, giờ/ngày/bữa phục vụ, danh mục, mức giá.
- Avatar và ảnh phân loại, CRUD món/ảnh món/món đặc trưng.
- Video giới thiệu giới hạn dung lượng, thời lượng và chiều ngang.
- Xem review và phản hồi.

## Admin
- Tổng quan số quán/user/review/yêu cầu chờ và lượt truy cập.
- Tạo/sửa/xác minh/ẩn/khôi phục quán; gán chủ quán có sẵn hoặc mời chủ quán qua email thật.
- CRUD danh mục; không xóa danh mục đang dùng.
- Tìm user, đổi vai trò, khóa/mở khóa; bảo vệ admin cuối cùng.
- Duyệt/từ chối review và yêu cầu mở quán với lý do; phê duyệt yêu cầu trong transaction.

## AI mới
- Chat tiếng Việt, lịch sử từng người dùng, hội thoại nhiều lượt.
- Backend chọn dữ liệu quán/món công khai rồi gọi Gemini API; kiểm tra ID gợi ý và dựng thông tin quán từ dữ liệu thật.
- Key chỉ server, xác thực người dùng, giới hạn tần suất, báo lỗi thật khi timeout/hết hạn mức/mất mạng.
- Giá/giờ trong catalog không bảo đảm thực tế tức thời; không suy luận an toàn dị ứng khi không có dữ liệu.

## Khác biệt có chủ đích so với web
- Không giữ mật khẩu mặc định và email gmail tự sinh khi admin tạo chủ quán; dùng thư mời Supabase.
- Phân quyền nhạy cảm ở RLS/RPC thay vì tin vào giao diện; helpful và phê duyệt có tính nguyên tử.
- Media review private trước duyệt; thông tin liên lạc user không công khai qua profile.
- Video quán nằm ở bảng restaurant_videos thay cho một cột trên restaurants.
- Báo cáo review, thông báo, đặt hàng/thanh toán không có triển khai thực trong web đã khảo sát, không tự thêm.

## Trạng thái kiểm chứng
Source đang triển khai. Tính tương đương nghiệp vụ cần đối chiếu bằng các kịch bản ở `testing.md` sau khi tạo Supabase riêng và cấu hình Gemini API; không coi build APK hoặc màn hình thiếu cấu hình là bằng chứng chức năng live đã chạy.
