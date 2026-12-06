import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../auth/auth_notifier.dart';

class AdminSettingsTab extends ConsumerStatefulWidget {
  const AdminSettingsTab({super.key});
  @override
  ConsumerState<AdminSettingsTab> createState() => _AdminSettingsTabState();
}

class _AdminSettingsTabState extends ConsumerState<AdminSettingsTab> {
  bool _loading = true;
  bool _saving = false;
  bool _privateMode = false;
  String? _customPublicKey;
  String? _effectivePublicKey;
  String? _error;
  final _keyController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _keyController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final s = await ref.read(apiClientProvider).getJson('/admin/settings');
      setState(() {
        _privateMode = (s['privateMode'] as bool?) ?? false;
        _customPublicKey = s['customPublicKey'] as String?;
        _effectivePublicKey = s['effectivePublicKey'] as String?;
        _keyController.text = _customPublicKey ?? '';
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _save({bool? privateMode, String? publicKey}) async {
    setState(() => _saving = true);
    try {
      final body = <String, dynamic>{};
      if (privateMode != null) body['privateMode'] = privateMode;
      if (publicKey != null) body['customPublicKey'] = publicKey;
      await ref.read(apiClientProvider).putJson('/admin/settings', body);
      await _load();
      _snack('Сохранено');
    } on ApiException catch (e) {
      _snack(e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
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

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Режим доступа',
          style: TextStyle(
            color: AppTheme.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Card(
          color: AppTheme.surface,
          child: SwitchListTile(
            title: const Text('Приватный режим'),
            subtitle: const Text(
              'Если включён — регистрация по публичному ключу закрыта. '
              'Новые пользователи могут зайти только по ключам админов.',
              style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
            ),
            value: _privateMode,
            onChanged: _saving
                ? null
                : (v) {
                    setState(() => _privateMode = v);
                    _save(privateMode: v);
                  },
          ),
        ),
        const SizedBox(height: 24),
        const Text(
          'Публичный ключ регистрации',
          style: TextStyle(
            color: AppTheme.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Card(
          color: AppTheme.surface,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Текущий: ${_effectivePublicKey ?? '—'}',
                  style: const TextStyle(
                      color: AppTheme.textSecondary, fontSize: 13),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _keyController,
                  decoration: const InputDecoration(
                    labelText: 'Новый публичный ключ',
                    hintText: 'Оставьте пустым, чтобы использовать из .env',
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: _saving
                      ? null
                      : () => _save(
                            publicKey: _keyController.text.trim().isEmpty
                                ? ''
                                : _keyController.text.trim(),
                          ),
                  icon: const Icon(Icons.save),
                  label: const Text('Сохранить ключ'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Публичный ключ меняется только для новых регистраций. '
          'Уже зарегистрированные пользователи входят по своим паролям.',
          style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
        ),
      ],
    );
  }
}