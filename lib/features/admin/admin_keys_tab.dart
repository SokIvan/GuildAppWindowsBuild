import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../auth/auth_notifier.dart';

class AdminKeysTab extends ConsumerStatefulWidget {
  const AdminKeysTab({super.key});
  @override
  ConsumerState<AdminKeysTab> createState() => _AdminKeysTabState();
}

class _AdminKeysTabState extends ConsumerState<AdminKeysTab> {
  List<Map<String, dynamic>> _keys = [];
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
      final list = await ref.read(apiClientProvider).getList('/admin/keys');
      setState(() {
        _keys = list.cast<Map<String, dynamic>>();
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Map<String, dynamic>? get _activeKey {
    for (final k in _keys) {
      if (k['usedBy'] == null) return k;
    }
    return null;
  }

  Future<void> _generate(String role) async {
    try {
      final res = await ref.read(apiClientProvider).postJson(
        '/admin/keys/generate',
        {'role': role},
      );
      if (!mounted) return;
      _showKeyDialog(res['key'] as String, role);
      _load();
    } on ApiException catch (e) {
      _snack(e.message);
    }
  }

  Future<void> _revoke(String key) async {
    try {
      await ref
          .read(apiClientProvider)
          .deleteJson('/admin/keys/$key');
      _load();
    } on ApiException catch (e) {
      _snack(e.message);
    }
  }

  void _showKeyDialog(String key, String role) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: Text('Ключ для ${role == 'admin' ? 'админа' : 'участника'}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Передайте этот ключ новому пользователю. После регистрации '
              'он станет недоступен.',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 12),
            SelectableText(
              key,
              style: const TextStyle(
                color: AppTheme.textPrimary,
                fontFamily: 'monospace',
                fontSize: 15,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: key));
              Navigator.pop(ctx);
              _snack('Ключ скопирован');
            },
            child: const Text('Копировать'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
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

    final active = _activeKey;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (active == null) ...[
            const Text(
              'У вас нет активного ключа. Создайте ключ и передайте его '
              'новому пользователю.',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () => _generate('member'),
              icon: const Icon(Icons.vpn_key),
              label: const Text('Ключ для участника'),
            ),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              onPressed: () => _generate('admin'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFF57C00),
              ),
              icon: const Icon(Icons.shield),
              label: const Text('Ключ для администратора'),
            ),
          ] else ...[
            Card(
              color: AppTheme.surface,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.vpn_key,
                            color: AppTheme.primary, size: 18),
                        const SizedBox(width: 8),
                        Text(
                          active['role'] == 'admin'
                              ? 'Ключ администратора'
                              : 'Ключ участника',
                          style: const TextStyle(
                            color: AppTheme.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SelectableText(
                      active['key'] as String,
                      style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontFamily: 'monospace',
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton.icon(
                          onPressed: () {
                            Clipboard.setData(
                                ClipboardData(text: active['key'] as String));
                            _snack('Ключ скопирован');
                          },
                          icon: const Icon(Icons.copy, size: 16),
                          label: const Text('Копировать'),
                        ),
                        TextButton.icon(
                          onPressed: () => _revoke(active['key'] as String),
                          icon: const Icon(Icons.delete_outline,
                              color: Colors.redAccent, size: 16),
                          label: const Text('Отозвать',
                              style: TextStyle(color: Colors.redAccent)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 24),
          const Text('История ключей',
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              )),
          const SizedBox(height: 8),
          if (_keys.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('Ключей пока не выдавали',
                  style: TextStyle(color: AppTheme.textSecondary)),
            )
          else
            ..._keys.map((k) => Card(
                  color: AppTheme.surface,
                  child: ListTile(
                    leading: Icon(
                      k['usedBy'] != null ? Icons.check_circle : Icons.hourglass_empty,
                      color: k['usedBy'] != null
                          ? Colors.greenAccent
                          : AppTheme.textSecondary,
                    ),
                    title: Text(
                      k['key'] as String,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 13,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      k['usedBy'] != null
                          ? 'Использован ${DateFormat('dd.MM HH:mm').format(DateTime.parse(k['usedAt'] as String).toLocal())}'
                          : 'Не использован',
                      style: const TextStyle(
                          color: AppTheme.textSecondary, fontSize: 11),
                    ),
                  ),
                )),
        ],
      ),
    );
  }
}