# Kiểm thử và bằng chứng

## Kiểm tra tự động
Chạy từ thư mục gốc. Chạy các lệnh Flutter tuần tự, không cùng lúc với build. Flutter 3.50.2 bỏ qua bước tái sinh GeneratedPluginRegistrant khi build có --no-pub; sau test/Debug, registrant còn chứa integration_test trong khi classpath Release loại dev plugin. Vì vậy dùng `flutter build apk --release` không có --no-pub, không sửa thủ công file sinh tự động và không chuyển integration_test vào production dependencies.

```sh
flutter analyze
flutter test
flutter test integration_test/app_test.dart -d emulator-5554
flutter build apk --release
```

Trên máy làm việc, các lệnh nặng được bọc bằng `ak host gate --` theo quy tắc host pressure. Máy khác không cần cài AgentKit để dùng Flutter.

### Backend không cần database thật
Deno có thể chạy tạm qua npm; các lệnh đầu có thể tải runtime/dependency công khai. PGlite được pin phiên bản trong file test, không kết nối Supabase web hoặc database live.

```sh
npm exec --yes --package=deno@2.9.9 -- deno check supabase/functions/food-chat/index.ts supabase/functions/admin-create-owner/index.ts supabase/functions/_shared/food-chat.test.ts
npm exec --yes --package=deno@2.9.9 -- deno lint supabase/functions supabase/tests/local-migrations.ts
npm exec --yes --package=deno@2.9.9 -- deno test supabase/functions/_shared/food-chat.test.ts
npm exec --yes --package=deno@2.9.9 -- deno run --allow-read --allow-write --allow-env --allow-net --allow-sys supabase/tests/local-migrations.ts
```

`local-migrations.ts` tạo PostgreSQL WASM tạm thời cùng auth/storage schemas phục vụ test, áp dụng toàn bộ migration rồi chạy policies.sql. Dữ liệu tổng hợp chỉ dùng làm fixture kiểm thử, không đưa vào catalog ứng dụng. Đây không phải bản thay thế Supabase Auth/Storage/REST thực.

## Kết quả đã quan sát ngày 2026-12-09
- Flutter analyze: không có lỗi/cảnh báo.
- Flutter Unit/Widget tests: 12/12 đạt.
- Android integration smoke: 1/1 đạt trên Pixel_7 emulator-5554; build và cài Debug thành công, app hiển thị đúng trạng thái thiếu cấu hình.
- Backend Deno typecheck/lint đạt; helper tests 6/6 đạt.
- 6 SQL migrations và policy/RPC transaction suite đạt trong PGlite: role escalation, owner isolation, account blocking, protected aggregates/status, review uniqueness, pending media, atomic submit rollback, approval, helpful, chat ownership và lượt truy cập.
- APK Release và bằng chứng cài/chạy Release: xem trạng thái cuối trong delivery-status.md; không suy ra thành công từ các dòng Debug ở trên.

## Kịch bản bắt buộc sau cấu hình Supabase/Gemini API
1. Khách chưa đăng nhập xem list/map/detail/menu/ảnh/video, search/filter/sort và mở chỉ đường; từ chối quyền định vị phải có thông báo, cấp quyền phải đưa camera đến vị trí.
2. Đăng ký và xác thực email; đăng nhập email và Google; mở recovery từ form quên mật khẩu và cold start, đặt mật khẩu rồi đăng nhập lại.
3. Customer sửa hồ sơ/ảnh; gửi review 5 tiêu chí với 5 ảnh/1video; kiểm tra private media trước duyệt. Gửi review trùng phải bị chặn ở database.
4. Admin duyệt/từ chối; review xuất hiện/ẩn đúng, rating/count cập nhật. Không thể tải byte mới vào đường dẫn media đã duyệt.
5. Chủ quán chỉ thấy/sửa quán mình; tạo quán, sửa giá/giờ/danh mục; thêm/sửa/xóa món, chọn món đặc trưng, thay video, phản hồi review.
6. Customer gửi đăng ký quán; admin duyệt một lần nguyên tử, tạo đủ dữ liệu và nâng đúng vai trò; từ chối có lý do.
7. Admin tạo/quản lý danh mục và quán, mời owner bằng email thật, khóa/đổi quyền; admin cuối không tự vô hiệu hóa. Dùng request trực tiếp với user sai quyền vẫn phải bị từ chối.
8. Chatbot với catalog thật: hỏi theo món/ngân sách, hỏi tiếp, mở quán gợi ý, tải lịch sử; kiểm tra quota/timeout, không có catalog, dữ liệu không đủ. Không nhập thông tin nhạy cảm vào chat.
9. Đổi tài khoản khi history/send đang chờ: không hiển thị lịch sử hoặc draft của người trước.
10. Cài APK Release có cấu hình, chạy lại các luồng trên bằng điện thoại thật; đo startup/scroll bằng Flutter DevTools, ghi máy/phiên bản và kết quả thay vì công bố số hiệu năng chưa đo.

## Giới hạn hiện tại
Chưa có Supabase/Gemini API cấu hình thật nên chưa kiểm chứng đăng nhập email/OAuth, SMTP invitation, HTTP/PostgREST, upload/signed URLs, AI trả lời thật hoặc concurrency nhiều kết nối. Chưa có điện thoại vật lý. Không được gọi các mục này là đã pass chỉ vì unit test hoặc APK build đạt.
