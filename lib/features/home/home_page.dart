import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../auth/auth_notifier.dart';
import '../shell/app_drawer.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(authProvider.select((s) => s.user?.isAdmin)) == true;
    return Scaffold(
      drawer: const AppDrawer(),
      appBar: AppBar(title: const Text('Гильдия')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth > 600;
            final tiles = <Widget>[
              _MenuTile(
                icon: Icons.chat_bubble_outline,
                title: 'Чат',
                subtitle: 'Общение и объявления',
                color: const Color(0xFF6C5CE7),
                onTap: () => Navigator.of(context)
                    .pushNamedAndRemoveUntil('/chat', (_) => false),
              ),
              _MenuTile(
                icon: Icons.map_outlined,
                title: 'Карта',
                subtitle: 'Интерактивная карта мира',
                color: const Color(0xFF00B894),
                onTap: () => Navigator.of(context)
                    .pushNamedAndRemoveUntil('/maps', (_) => false),
              ),
              if (isAdmin)
                _MenuTile(
                  icon: Icons.admin_panel_settings_outlined,
                  title: 'Админ-панель',
                  subtitle: 'Пользователи, ключи, режим доступа',
                  color: const Color(0xFFE84393),
                  onTap: () => Navigator.of(context)
                      .pushNamedAndRemoveUntil('/admin', (_) => false),
                ),
              _MenuTile(
                icon: Icons.settings_outlined,
                title: 'Настройки',
                subtitle: 'Сервер, аккаунт',
                color: const Color(0xFF0984E3),
                onTap: () => Navigator.of(context)
                    .pushNamedAndRemoveUntil('/settings', (_) => false),
              ),
              _MenuTile(
                icon: Icons.logout,
                title: 'Выход',
                subtitle: 'Завершить сеанс',
                color: const Color(0xFFE17055),
                onTap: () async {
                  await ref.read(authProvider.notifier).logout();
                  if (context.mounted) {
                    Navigator.of(context)
                        .pushNamedAndRemoveUntil('/auth', (_) => false);
                  }
                },
              ),
            ];

            if (isWide) {
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: GridView.count(
                    crossAxisCount: 2,
                    mainAxisSpacing: 16,
                    crossAxisSpacing: 16,
                    childAspectRatio: 2.2,
                    children: tiles,
                  ),
                ),
              );
            }
            return ListView.separated(
              itemCount: tiles.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, i) => tiles[i],
            );
          },
        ),
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _MenuTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: color, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppTheme.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}