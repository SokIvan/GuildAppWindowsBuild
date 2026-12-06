import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/server/server_notifier.dart';
import '../../core/theme/app_theme.dart';

class ServerErrorPage extends ConsumerStatefulWidget {
  const ServerErrorPage({super.key});
  @override
  ConsumerState<ServerErrorPage> createState() => _ServerErrorPageState();
}

class _ServerErrorPageState extends ConsumerState<ServerErrorPage> {
  final _controller = TextEditingController();
  bool _showForm = false;
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final ok =
        await ref.read(serverProvider.notifier).setCustomUrl(_controller.text);
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (ok) _showForm = false;
    });
    if (ok) {
      _controller.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(serverProvider);

    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(Icons.cloud_off_rounded,
                          size: 96, color: AppTheme.primary),
                      const SizedBox(height: 24),
                      const Text(
                        'Технические неполадки на сервере',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        state.error ??
                            'Не удаётся связаться с сервером. Проверьте '
                                'подключение к интернету.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppTheme.textSecondary,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 32),
                      if (!_showForm) ...[
                        ElevatedButton.icon(
                          onPressed: state.isChecking
                              ? null
                              : () =>
                                  ref.read(serverProvider.notifier).retry(),
                          icon: state.isChecking
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.refresh),
                          label: const Text('Повторить'),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: () =>
                              setState(() => _showForm = true),
                          icon: const Icon(Icons.settings_ethernet),
                          label: const Text('Настроить адрес сервера'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppTheme.textPrimary,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: const BorderSide(
                                  color: AppTheme.surfaceHigh),
                            ),
                          ),
                        ),
                      ] else ...[
                        const Text(
                          'Введите адрес сервера',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Если сервер по этому адресу работает, приложение '
                          'запомнит его и будет использовать дальше.',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _controller,
                          keyboardType: TextInputType.url,
                          autocorrect: false,
                          decoration: const InputDecoration(
                            labelText: 'URL сервера',
                            hintText: 'http://192.168.1.50:8080',
                          ),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: _saving ? null : _save,
                          icon: _saving
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.check),
                          label: const Text('Проверить и сохранить'),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: _saving
                              ? null
                              : () => setState(() => _showForm = false),
                          child: const Text('Отмена'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                tooltip: 'Настройки сервера',
                icon: const Icon(Icons.settings_outlined),
                color: AppTheme.textSecondary,
                onPressed: () => setState(() => _showForm = !_showForm),
              ),
            ),
          ],
        ),
      ),
    );
  }
}