import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'core/notifications/notification_service.dart';
import 'core/push/push_service.dart';
import 'core/theme/app_theme.dart';
import 'features/admin/admin_page.dart';
import 'features/auth/auth_notifier.dart';
import 'features/auth/auth_page.dart';
import 'features/chat/chat_page.dart';
import 'features/home/home_page.dart';
import 'features/maps/maps_list_page.dart';
import 'features/settings/settings_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ru', null);
  await NotificationService.instance.init();
  runApp(const ProviderScope(child: GuildApp()));
}

class GuildApp extends ConsumerWidget {
  const GuildApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Инициализируем PushService при первом построении,
    // с доступом к apiClientProvider (он с токеном).
    ref.listen(authProvider.select((s) => s.isAuthenticated), (prev, next) {
      if (next && prev != true) {
        PushService.init(api: ref.read(apiClientProvider))
            .then((_) => PushService.register());
      }
    });

    return MaterialApp(
      title: 'Guild',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      home: const SplashPage(),
      routes: {
        '/auth': (_) => const AuthPage(),
        '/home': (_) => const HomePage(),
        '/chat': (_) => const ChatPage(),
        '/maps': (_) => const MapsListPage(),
        '/admin': (_) => const AdminPage(),
        '/settings': (_) => const SettingsPage(),
      },
    );
  }
}

class SplashPage extends ConsumerStatefulWidget {
  const SplashPage({super.key});
  @override
  ConsumerState<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends ConsumerState<SplashPage> {
  bool _navigated = false;

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    if (!auth.loading && !_navigated) {
      _navigated = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).pushReplacementNamed(
          auth.isAuthenticated ? '/home' : '/auth',
        );
      });
    }
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}