# HolaFood Mobile — PRM393

Ứng dụng Flutter Android độc lập cho HolaFood: khám phá quán ăn Hòa Lạc, bản đồ, menu, review, quản lý chủ quán/admin và chatbot AI đề xuất món/quán.

## Mở project

Mở **thư mục gốc `Final_Project_PRM393`** bằng Android Studio, không chỉ mở thư mục `android/`. Cài Flutter/Dart plugins, chạy `flutter pub get`, sau đó chọn emulator hoặc thiết bị Android.

## Tài liệu

- [Chạy và build Android](docs/getting-started.md)
- [Kiến trúc](docs/architecture.md)
- [Use case](docs/use-cases.md)
- [Database Supabase và Gemini AI](docs/backend-setup.md)
- [Kiểm thử](docs/testing.md)
- [Trạng thái bàn giao](docs/delivery-status.md)

## Cấu hình local

Sao chép `config/example.json` thành `config/local.json`, điền URL và publishable key của **Supabase project riêng** rồi chạy:

```sh
flutter pub get
flutter run --dart-define-from-file=config/local.json
```

Không đặt Gemini API key hoặc Supabase service-role key trong Flutter, `config/local.json` hoặc Git. Gemini API key chỉ nằm trong secrets của Edge Function.

## Kiểm tra và build

```sh
flutter analyze
flutter test
flutter test integration_test/app_test.dart -d emulator-5554
flutter build apk --release
```

APK Release được tạo tại `build/app/outputs/flutter-apk/app-release.apk` sau khi build. Bản hiện tại dùng debug signing cho cài thử, không dùng để phát hành Google Play.

## Cấu trúc

```text
lib/                 Flutter UI, Provider, model và Repository
supabase/migrations/ PostgreSQL schema, RLS, RPC, storage policies
supabase/functions/  Gemini food-chat và mời chủ quán
supabase/tests/      Kiểm thử migration/policy bằng PostgreSQL WASM
test/                Unit và Widget tests
integration_test/    Android smoke test
```

Web HolaFood trong thư mục `../Project/HolaFood` chỉ là nguồn tham khảo nghiệp vụ. Project này không sửa web và không dùng database/credential của web.
