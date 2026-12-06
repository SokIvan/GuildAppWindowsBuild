import 'dart:convert';
import 'package:flutter/foundation.dart';
// Если хотите оставить диалог выбора дистрибьютора, добавьте пакет:
// unifiedpush_ui: ^0.1.0
// import 'package:unifiedpush_ui/unifiedpush_ui.dart';
import 'package:unifiedpush/unifiedpush.dart';
import '../../core/network/api_client.dart';

class PushService {
  static bool _initialized = false;

  static Future<void> init({required ApiClient api}) async {
    if (_initialized) return;
    _initialized = true;

    await UnifiedPush.initialize(
      onNewEndpoint: (PushEndpoint endpoint, String instance) async {
        debugPrint('[Push] New endpoint: ${endpoint.url}');
        try {
          await api.postJson('/user/push-endpoint', {
            'endpoint': endpoint.url,
          });
        } catch (e) {
          debugPrint('[Push] Failed to upload endpoint: $e');
        }
      },
      onRegistrationFailed: (FailedReason reason, String instance) {
        debugPrint('[Push] Registration failed: $reason');
      },
      onUnregistered: (String instance) {
        debugPrint('[Push] Unregistered');
      },
      onMessage: (PushMessage message, String instance) async {
        // message.content — это Uint8List, поэтому декодируем вручную
        final text = utf8.decode(message.content);
        debugPrint('[Push] Message: $text');
      },
    );
  }

  /// Регистрация. Вызывать после логина.
  static Future<void> register() async {
    try {
      // Пытаемся использовать дистрибьютор по умолчанию (ntfy)
      final success = await UnifiedPush.tryUseCurrentOrDefaultDistributor();
      if (success) {
        await UnifiedPush.register(); // актуальный метод
        debugPrint('[Push] Registered with default distributor');
        return;
      }

      // Если дистрибьютора по умолчанию нет — можно показать диалог
      // через пакет unifiedpush_ui (раскомментируйте, если добавили):
      // await UnifiedPushUi(
      //   context: navigatorKey.currentContext!, // нужен доступ к контексту
      //   instances: ['default'],
      //   unifiedPushFunctions: UPFunctions(),
      // ).registerAppWithDialog();
      debugPrint('[Push] No default distributor. Install ntfy and set it as default.');
    } catch (e) {
      debugPrint('[Push] register error: $e');
    }
  }

  /// Отмена регистрации при выходе из аккаунта.
  static Future<void> unregister() async {
    try {
      await UnifiedPush.unregister(); // актуальный метод
      debugPrint('[Push] Unregistered');
    } catch (e) {
      debugPrint('[Push] unregister error: $e');
    }
  }
}