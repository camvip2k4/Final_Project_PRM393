# Trạng thái bàn giao 2026-12-09

## Đã có
- Source Flutter độc lập trong project này, không sửa web tham khảo.
- Customer/owner/admin workflows, Provider/session, Supabase repository, AI chat UI (Gemini API).
- 6 SQL migrations với RLS/RPC/storage, 2 Edge Functions food-chat và admin-create-owner.
- Unit/Widget/Integration test và hướng dẫn dựng/chạy/test/build.
- APK Release build thành công bằng `flutter build apk --release`; log CLI báo 54,9 MB tại `build/app/outputs/flutter-apk/app-release.apk`.

## Bằng chứng kiểm tra
- `flutter analyze`: No issues found.
- `flutter test`: 12/12 đạt.
- Pixel_7 emulator-5554 Debug integration smoke: 1/1 đạt, cài và khởi động thành công.
- Deno typecheck/lint đạt, helper tests 6/6 đạt.
- PGlite chạy đủ 6 migration và policy/RPC suite đạt, bao gồm atomic submit_review rollback và regression bảo vệ dữ liệu.
- Independent source reviews đã phát hiện và sửa hợp đồng payload/quyền, timestamps, aggregate moderation, private media, chat isolation và OAuth/recovery route.

## Chưa kiểm chứng hoặc chưa hoàn tất
- Không có Supabase project/Gemini API cấu hình thật: chưa deploy, chưa đăng nhập/SMTP/OAuth/Storage/PostgREST/Gemini API end-to-end.
- APK hiện build không có SUPABASE_URL/publishable key nên chỉ hiển thị trạng thái cần cấu hình. Phải cấu hình backend riêng và build lại để dùng các nghiệp vụ trực tuyến.
- Cài và mở APK Release chưa thực hiện: hook scout-block từ chối truy cập `build/app/outputs/flutter-apk`. Không đổi ignore hoặc truy cập bằng đường khác để né chặn. Người dùng có thể mở APK bằng IDE/file manager hoặc cho phép thao tác đúng đường dẫn để tiếp tục.
- Chưa chạy trên điện thoại vật lý hoặc đo hiệu năng thực tế; không công bố số FPS/startup chưa đo.
- Có cảnh báo dependency package_info_plus dùng Kotlin Gradle Plugin; build vẫn đạt, nhưng cần theo dõi tương thích khi nâng Flutter. Java source8/deprecation warnings nằm trong dependency khi build Debug.

## Signing và bí mật
APK là Release Mode nhưng dùng debug signing cho cài thử, không dùng cho Play Store. Không có Gemini/service-role key trong Dart/APK/source. Không có tài khoản hoặc dữ liệu quán giả trong app. Supabase publishable key là cấu hình client được phép công khai, bảo vệ dữ liệu bằng RLS.

## Bước tiếp theo
1. Tạo Supabase project riêng và backup/kiểm tra target trước khi áp dụng migrations.
2. Cấu hình email/OAuth redirect và Gemini API secrets/model ở backend.
3. Điền `config/local.json`, chạy Flutter/Android Studio rồi kiểm thử các kịch bản trong testing.md.
4. Build APK có cấu hình và cài thử trên Android thật. Không gửi secret vào chat.

Chưa đánh dấu hoàn tất nghiệm thu end-to-end. Source và bản build đã có; phần cấu hình và kiểm thử dịch vụ thật còn phụ thuộc môi trường riêng của người dùng.
