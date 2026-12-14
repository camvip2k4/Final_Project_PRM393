# Chạy HolaFood trên Android

## Source
Mở thư mục gốc `Final_Project_PRM393` bằng Android Studio, không chỉ mở thư mục android. Cài plugin Flutter/Dart. `lib/` chứa Flutter; `supabase/` chứa database, phân quyền và backend; `test/` và `integration_test/` chứa kiểm thử. [Nghiệp vụ](use-cases.md), [database và AI](backend-setup.md), [kiểm thử](testing.md).

## Môi trường đã kiểm tra
- Flutter 3.50.2 stable, Dart 3.14.2.
- Android SDK/build-tools 36, Android Studio JDK, licenses đã chấp nhận.
- AVD Pixel_7 có sẵn. Không cần Visual Studio C++ để build Android.
- Flutter phiên bản này tách Material thành package `material_ui`; giữ pubspec.lock, không đổi import sang package cũ tùy tiện.

## Cấu hình ứng dụng
1. Tạo Supabase project riêng và thực hiện [backend-setup.md](backend-setup.md). Không dùng database web cũ.
2. Sao chép `config/example.json` thành `config/local.json`, điền SUPABASE_URL và SUPABASE_PUBLISHABLE_KEY của project mới. Tệp local bị gitignore.
3. Chỉ dùng publishable/anon key ở Flutter; không thêm service-role hoặc Gemini API key. Publishable key sẽ có trong APK theo thiết kế Supabase; RLS mới là ranh giới bảo vệ dữ liệu.
4. Chạy từ thư mục gốc project:

```sh
flutter pub get
flutter run --dart-define-from-file=config/local.json
```

Trong Android Studio, thêm `--dart-define-from-file=config/local.json` vào Additional run args của cấu hình Flutter. Chọn emulator hoặc thiết bị Android có USB debugging.

Nếu chưa có cấu hình, app hiển thị màn hình yêu cầu cấu hình, không giả dữ liệu. APK build không có cấu hình cũng chỉ hiển thị màn hình này; cần build lại với cấu hình hợp lệ để dùng nghiệp vụ trực tuyến.

## Build APK

```sh
flutter analyze
flutter test
flutter build apk --release --dart-define-from-file=config/local.json
```

APK mặc định tại `build/app/outputs/flutter-apk/app-release.apk`. Cài bằng `adb install -r build/app/outputs/flutter-apk/app-release.apk` hoặc chép sang điện thoại. APK thử nghiệm dùng debug signing key của Flutter ở build type Release, không phải bộ ký phát hành Play Store. Dữ liệu database/ảnh/AI vẫn cần Internet.

## Các vị trí chỉnh sửa
- `lib/app/app.dart`: theme và điều hướng chính.
- `lib/core/models.dart`: model, lọc, validation dùng chung.
- `lib/core/repository.dart`: truy cập Supabase và RPC.
- `lib/core/session_controller.dart`: Provider auth và lưu phiên trong secure storage.
- `lib/features/auth`, `discovery`, `restaurants`, `reviews`, `profile`, `management`, `ai_chat`: chức năng độc lập.
- `supabase/migrations`: dựng database theo thứ tự tên file.
- `supabase/functions`: Gemini API chatbot và mời chủ quán.

## Lưu ý nộp bài
Nộp cả source cùng pubspec.lock, SQL/functions/tests và tài liệu; không chỉ APK. Không nén `.dart_tool`, `build`, `node_modules`, cấu hình local hoặc secrets vào source nộp. Báo cáo phải ghi nhận web tham khảo và mô tả Provider, database/API, Unit Test/Widget Test, bằng chứng Release Mode và đóng góp thực tế của các thành viên; không tự nhận toàn bộ code tham khảo là viết mới.
