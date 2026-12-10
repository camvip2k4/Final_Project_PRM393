import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/session_controller.dart';
import '../core/widgets.dart';
import '../features/auth/auth_screen.dart';
import '../features/discovery/discovery_screen.dart';
import '../features/ai_chat/chat_screen.dart';
import '../features/profile/profile_screen.dart';

class HolaFoodApp extends StatelessWidget {
  const HolaFoodApp({super.key, this.ready = false, this.startupError});
  final bool ready;
  final String? startupError;
  @override
  Widget build(BuildContext context) {
    const orange = Color(0xFFAC3D12);
    ThemeData theme(Brightness brightness) => ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: orange,
        brightness: brightness,
      ),
      scaffoldBackgroundColor: brightness == Brightness.light
          ? const Color(0xFFFFFBF6)
          : null,
      appBarTheme: const AppBarTheme(centerTitle: false),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
      ),
      cardTheme: const CardThemeData(
        elevation: 0,
        margin: EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
      ),
    );
    return MaterialApp(
      title: 'HolaFood',
      debugShowCheckedModeBanner: false,
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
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
      detail: error ?? 'Source đã sẵn sàng nhưng chưa kết nối Supabase riêng. Cấu hình SUPABASE_URL và SUPABASE_PUBLISHABLE_KEY bằng --dart-define hoặc tệp cấu hình chạy. Không đưa Groq key vào ứng dụng.',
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
    repo.rpc('track_app_visit', {}).catchError((_) => null);
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final user = session.repository.userId;
    if (user != previousUser || (session.recovering && !previousRecovery)) {
      previousUser = user;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
      });
    }
    previousRecovery = session.recovering;
    if (session.recovering) return const AuthScreen(recovery: true);
    final titles = [
      'Khám phá Hòa Lạc',
      'Bản đồ quán ăn',
      'Trợ lý ăn uống',
      'Tài khoản',
    ];
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'HolaFood',
              style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(titles[tab], style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
      body: IndexedStack(
        index: tab,
        children: const [
          DiscoveryScreen(),
          DiscoveryScreen(map: true),
          ChatScreen(),
          ProfileScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (value) => setState(() => tab = value),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore),
            label: 'Khám phá',
          ),
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map),
            label: 'Bản đồ',
          ),
          NavigationDestination(
            icon: Icon(Icons.forum_outlined),
            selectedIcon: Icon(Icons.forum),
            label: 'Trợ lý AI',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Tài khoản',
          ),
        ],
      ),
    );
  }
}
