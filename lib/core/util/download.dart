import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

Future<void> openDownload(BuildContext context, String url) async {
  final uri = Uri.parse(url);
  try {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      _snack(context, 'Не удалось открыть ссылку');
    }
  } catch (e) {
    if (context.mounted) _snack(context, 'Ошибка: $e');
  }
}

void _snack(BuildContext context, String msg) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
}