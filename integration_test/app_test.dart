import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:holafood_mobile/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Android startup without backend configuration is explicit', (
    tester,
  ) async {
    await app.main();
    await tester.pumpAndSettle();
    expect(find.text('HolaFood'), findsOneWidget);
    expect(find.text('Cần cấu hình kết nối'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
