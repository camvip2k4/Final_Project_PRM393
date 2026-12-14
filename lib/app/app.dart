import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/app_preferences.dart';
import '../core/session_controller.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../features/ai_chat/chat_screen.dart';
import '../features/auth/auth_screen.dart';
import '../features/discovery/discovery_screen.dart';
import '../features/discovery/map_screen.dart';
import '../features/profile/profile_screen.dart';

class HolaFoodApp extends StatelessWidget {
  const HolaFoodApp({super.key, this.ready = false, this.startupError});
  final bool ready;
  final String? startupError;

  @override
  Widget build(BuildContext context) {
    AppPreferences? prefs;
    try {
      prefs = context.watch<AppPreferences?>();
    } catch (_) {
      prefs = null;
    }
    return MaterialApp(
      title: 'HolaFood',
      debugShowCheckedModeBanner: false,
      theme: HolaTheme.light(),
      darkTheme: HolaTheme.dark(),
      themeMode: prefs?.themeMode ?? ThemeMode.system,
      home: ready ? const AppShell() : SetupScreen(error: startupError),
    );
  }
}

class SetupScreen extends StatelessWidget {
  const SetupScreen({super.key, this.error});
  final String? error;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('HolaFood')),
    body: EmptyState(
      icon: Icons.settings_outlined,
      title: error == null
          ? 'Cần cấu hình kết nối'
          : 'Chưa khởi tạo được ứng dụng',
      detail:
          error ??
          'Source đã sẵn sàng nhưng chưa kết nối Supabase riêng. Cấu hình SUPABASE_URL và SUPABASE_PUBLISHABLE_KEY bằng --dart-define hoặc tệp cấu hình chạy.',
    ),
  );
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int tab = 0;
  String? previousUser;
  bool previousRecovery = false;

  @override
  void initState() {
    super.initState();
    final repo = context.read<SessionController>().repository;
    previousUser = repo.userId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<AppPreferences>().setUser(previousUser);
    });
    repo.rpc('track_app_visit', {}).catchError((_) => null);
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final user = session.repository.userId;
    if (user != previousUser || (session.recovering && !previousRecovery)) {
      previousUser = user;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.read<AppPreferences>().setUser(user);
        Navigator.of(context).popUntil((route) => route.isFirst);
      });
    }
    previousRecovery = session.recovering;
    if (session.recovering) return const AuthScreen(recovery: true);

    return Scaffold(
      body: IndexedStack(
        index: tab,
        children: [
          DiscoveryScreen(onOpenMap: () => setState(() => tab = 1)),
          const MapScreen(),
          const ChatScreen(),
          const ProfileScreen(),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
          ),
        ),
        child: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (value) => setState(() => tab = value),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.explore_outlined),
              selectedIcon: Icon(Icons.explore_rounded),
              label: 'Khám phá',
            ),
            NavigationDestination(
              icon: Icon(Icons.map_outlined),
              selectedIcon: Icon(Icons.map_rounded),
              label: 'Bản đồ',
            ),
            NavigationDestination(
              icon: Icon(Icons.forum_outlined),
              selectedIcon: Icon(Icons.forum_rounded),
              label: 'Trợ lý AI',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'Tài khoản',
            ),
          ],
        ),
      ),
    );
  }
}
