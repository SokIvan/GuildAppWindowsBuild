import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../auth/auth_notifier.dart';
import '../shell/app_drawer.dart';
import 'admin_settings_tab.dart';
import 'admin_keys_tab.dart';
import 'admin_users_tab.dart';

class AdminPage extends ConsumerWidget {
  const AdminPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(authProvider.select((s) => s.user?.isAdmin));
    if (isAdmin != true) {
      return Scaffold(
        drawer: const AppDrawer(),
        appBar: AppBar(title: const Text('Админ-панель')),
        body: const Center(
          child: Text('Доступ только для администраторов',
              style: TextStyle(color: AppTheme.textSecondary)),
        ),
      );
    }
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        drawer: const AppDrawer(),
        appBar: AppBar(
          title: const Text('Админ-панель'),
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.people_outline), text: 'Пользователи'),
              Tab(icon: Icon(Icons.vpn_key_outlined), text: 'Ключи'),
              Tab(icon: Icon(Icons.settings_outlined), text: 'Настройки'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            AdminUsersTab(),
            AdminKeysTab(),
            AdminSettingsTab(),
          ],
        ),
      ),
    );
  }
}