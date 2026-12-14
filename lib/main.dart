import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'core/app_preferences.dart';
import 'core/catalog_controller.dart';
import 'core/repository.dart';
import 'core/session_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const url = String.fromEnvironment('SUPABASE_URL');
  const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  final uri = Uri.tryParse(url);
  if (uri == null || uri.scheme != 'https' || uri.host.isEmpty || key.isEmpty) {
    runApp(const HolaFoodApp());
    return;
  }
  try {
    await Supabase.initialize(
      url: url,
      publishableKey: key,
      authOptions: const FlutterAuthClientOptions(
        localStorage: SecureSessionStorage(),
      ),
    );
    final preferences = await AppPreferences.create(
      initialUserId: Supabase.instance.client.auth.currentUser?.id,
    );
    final repository = Repository(Supabase.instance.client);
    runApp(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AppPreferences>.value(value: preferences),
          Provider<Repository>.value(value: repository),
          ChangeNotifierProvider(create: (_) => SessionController(repository)),
          ChangeNotifierProvider(
            create: (_) => CatalogController(repository)..ensureLoaded(),
          ),
        ],
        child: const HolaFoodApp(ready: true),
      ),
    );
  } catch (_) {
    runApp(
      const HolaFoodApp(
        startupError:
            'Kiểm tra cấu hình Supabase và bộ nhớ bảo mật của thiết bị.',
      ),
    );
  }
}
