import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holafood_mobile/app/app.dart';
import 'package:holafood_mobile/features/auth/auth_screen.dart';

void main() {
  testWidgets('unconfigured build clearly explains setup, never fake catalog', (
    tester,
  ) async {
    await tester.pumpWidget(const HolaFoodApp());
    expect(find.text('HolaFood'), findsOneWidget);
    expect(find.text('Cần cấu hình kết nối'), findsOneWidget);
    expect(find.textContaining('SUPABASE_URL'), findsOneWidget);
    expect(find.text('Bún bò Hòa Lạc'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('login validates input without contacting backend', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: AuthScreen()));
    await tester.tap(find.widgetWithText(FilledButton, 'Đăng nhập'));
    await tester.pump();
    expect(find.text('Email không hợp lệ.'), findsOneWidget);
    expect(find.text('Mật khẩu cần ít nhất 8 ký tự.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('registration requires full name and matching password', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: AuthScreen()));
    await tester.tap(find.text('Chưa có tài khoản? Đăng ký'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).at(2),
      'name@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(3), 'password123');
    await tester.enterText(find.byType(TextFormField).at(4), 'different123');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Đăng ký'));
    await tester.tap(find.widgetWithText(FilledButton, 'Đăng ký'));
    await tester.pump();
    expect(find.text('Vui lòng nhập thông tin.'), findsOneWidget);
    expect(find.text('Mật khẩu chưa khớp.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('forgot password switches to OTP reset flow', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: AuthScreen()));
    await tester.ensureVisible(find.text('Quên mật khẩu?'));
    await tester.tap(find.text('Quên mật khẩu?'));
    await tester.pumpAndSettle();
    expect(find.text('Khôi phục mật khẩu'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Gửi mã xác nhận'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('recovery screen shows new password fields and sign out action', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: AuthScreen(recovery: true)));
    expect(find.text('Đặt mật khẩu mới'), findsOneWidget);
    expect(find.text('Mật khẩu mới'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Lưu mật khẩu'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Hủy và đăng xuất'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
