import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/server/server_notifier.dart';
import '../../core/theme/app_theme.dart';
import '../auth/auth_notifier.dart';
import '../shell/app_drawer.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});
  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  final _urlController = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _saveUrl() async {
    setState(() => _saving = true);
    final ok = await ref
        .read(serverProvider.notifier)
        .setCustomUrl(_urlController.text);
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      _urlController.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Адрес сервера сохранён')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final server = ref.watch(serverProvider);

    return Scaffold(
      drawer: const AppDrawer(),
      appBar: AppBar(title: const Text('Настройки')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const _SectionTitle('Аккаунт'),
          Card(
            color: AppTheme.surface,
            child: ListTile(
              leading: const Icon(Icons.person_outline),
              title: Text(auth.user?.username ?? 'Гость'),
              subtitle: Text(
                auth.user?.isAdmin == true
                    ? 'Администратор'
                    : 'Участник',
              ),
            ),
          ),
          const SizedBox(height: 24),
          const _SectionTitle('Сервер'),
          Card(
            color: AppTheme.surface,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Текущий адрес: ${server.activeUrl ?? 'не задан'}',
                    style: const TextStyle(
                        color: AppTheme.textSecondary, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _urlController,
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    decoration: const InputDecoration(
                      labelText: 'Новый адрес сервера',
                      hintText: 'http://192.168.1.50:8083',
                    ),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: _saving ? null : _saveUrl,
                    icon: _saving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.save),
                    label: const Text('Проверить и сохранить'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          const _SectionTitle('О приложении'),
          const Card(
            color: AppTheme.surface,
            child: ListTile(
              leading: Icon(Icons.info_outline),
              title: Text('Guild App'),
              subtitle: Text('v1.0.0'),
            ),
          ),
          const SizedBox(height: 24),
          const _SectionTitle('Карта'),
          Card(
            color: AppTheme.surface,
            child: ListTile(
              leading: const Icon(Icons.tune),
              title: const Text('Отображение карты'),
              subtitle: const Text(
                'Сетка, подписи, стиль городов',
                style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).pushNamed('/maps'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          color: AppTheme.textSecondary,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}