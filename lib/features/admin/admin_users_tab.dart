import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../auth/auth_notifier.dart';

class AdminUsersTab extends ConsumerStatefulWidget {
  const AdminUsersTab({super.key});
  @override
  ConsumerState<AdminUsersTab> createState() => _AdminUsersTabState();
}

class _AdminUsersTabState extends ConsumerState<AdminUsersTab> {
  List<Map<String, dynamic>> _users = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await ref.read(apiClientProvider).getList('/admin/users');
      setState(() {
        _users = list.cast<Map<String, dynamic>>();
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _ban(Map<String, dynamic> user) async {
    final hours = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        backgroundColor: AppTheme.surface,
        title: Text('Забанить ${user['username']}'),
        children: [
          for (final h in [1, 6, 24, 168])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, h),
              child: Text(h == 168 ? '7 дней' : '$h ч'),
            ),
        ],
      ),
    );
    if (hours == null) return;
    try {
      await ref.read(apiClientProvider).postJson(
        '/admin/users/${user['id']}/ban',
        {'hours': hours},
      );
      _load();
    } on ApiException catch (e) {
      _snack(e.message);
    }
  }

  Future<void> _unban(Map<String, dynamic> user) async {
    try {
      await ref
          .read(apiClientProvider)
          .postJson('/admin/users/${user['id']}/unban', {});
      _load();
    } on ApiException catch (e) {
      _snack(e.message);
    }
  }

  Future<void> _delete(Map<String, dynamic> user) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text('Удалить пользователя?'),
        content: Text(
          '${user['username']} будет удалён навсегда. '
          'Его токен перестанет действовать.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref
          .read(apiClientProvider)
          .deleteJson('/admin/users/${user['id']}');
      _load();
    } on ApiException catch (e) {
      _snack(e.message);
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, style: const TextStyle(color: Colors.redAccent)),
            const SizedBox(height: 12),
            ElevatedButton(onPressed: _load, child: const Text('Повторить')),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(12),
        itemCount: _users.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (_, i) {
          final u = _users[i];
          final role = u['role'] as String? ?? 'member';
          final banEndRaw = u['banEnd'] as String?;
          final banEnd =
              banEndRaw != null ? DateTime.parse(banEndRaw).toLocal() : null;
          final isBanned = banEnd != null && DateTime.now().isBefore(banEnd);

          return Card(
            color: AppTheme.surface,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: role == 'admin'
                            ? AppTheme.primary
                            : AppTheme.surfaceHigh,
                        child: Icon(
                          role == 'admin' ? Icons.shield : Icons.person,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              u['username'] as String,
                              style: const TextStyle(
                                color: AppTheme.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              role == 'admin' ? 'Администратор' : 'Участник',
                              style: const TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (isBanned)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.red.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'до ${DateFormat('dd.MM HH:mm').format(banEnd)}',
                            style: const TextStyle(
                                color: Colors.redAccent, fontSize: 11),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (isBanned)
                        TextButton.icon(
                          onPressed: () => _unban(u),
                          icon: const Icon(Icons.lock_open, size: 16),
                          label: const Text('Разбанить'),
                        )
                      else
                        TextButton.icon(
                          onPressed: role == 'admin' ? null : () => _ban(u),
                          icon: const Icon(Icons.block, size: 16),
                          label: const Text('Забанить'),
                        ),
                      TextButton.icon(
                        onPressed: () => _delete(u),
                        icon: const Icon(Icons.delete_outline,
                            color: Colors.redAccent, size: 16),
                        label: const Text('Удалить',
                            style: TextStyle(color: Colors.redAccent)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}