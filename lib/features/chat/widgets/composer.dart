import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/theme/app_theme.dart';
import '../chat_notifier.dart';

class Composer extends ConsumerStatefulWidget {
  const Composer({super.key});

  @override
  ConsumerState<Composer> createState() => _ComposerState();
}

class _ComposerState extends ConsumerState<Composer> {
  final _controller = TextEditingController();
  final _picker = ImagePicker();
  XFile? _pendingImage;
  bool _sending = false;
  DateTime? _lastTypingSent;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    if (text.isEmpty) return;
    final now = DateTime.now();
    if (_lastTypingSent == null ||
        now.difference(_lastTypingSent!) > const Duration(seconds: 2)) {
      _lastTypingSent = now;
      ref.read(chatProvider.notifier).sendTyping();
    }
  }

  Future<void> _pick() async {
    final f = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (f != null) setState(() => _pendingImage = f);
  }

  Future<void> _send() async {
    final text = _controller.text;
    final hasImage = _pendingImage != null;
    if (text.trim().isEmpty && !hasImage) return;

    setState(() => _sending = true);
    try {
      final bytes = hasImage ? await _pendingImage!.readAsBytes() : null;
      final name = hasImage ? _pendingImage!.name : null;
      await ref.read(chatProvider.notifier).sendMessage(
            text: text,
            imageBytes: bytes,
            imageName: name,
          );
      _controller.clear();
      setState(() => _pendingImage = null);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final chat = ref.watch(chatProvider);
    final reply = chat.replyTo;

    if (!chat.canWriteInCurrent) {
      return Container(
        color: AppTheme.surface,
        padding: const EdgeInsets.all(12),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              const Icon(Icons.lock_outline,
                  color: AppTheme.textSecondary, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  chat.currentChannel?.adminOnlyWrite == true
                      ? 'Писать в этот канал могут только администраторы'
                      : 'Нет доступа к каналу',
                  style: const TextStyle(
                      color: AppTheme.textSecondary, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      color: AppTheme.surface,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (reply != null) _replyPreview(reply),
            if (_pendingImage != null) _imagePreview(_pendingImage!),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  IconButton(
                    onPressed: _sending ? null : _pick,
                    icon: const Icon(Icons.image_outlined),
                    color: AppTheme.textSecondary,
                  ),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      minLines: 1,
                      maxLines: 5,
                      textCapitalization: TextCapitalization.sentences,
                      onChanged: _onChanged,
                      decoration: const InputDecoration(
                        hintText: 'Сообщение...',
                        isDense: true,
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    decoration: const BoxDecoration(
                      color: AppTheme.primary,
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      onPressed: _sending ? null : _send,
                      icon: _sending
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.send_rounded,
                              color: Colors.white, size: 20),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _replyPreview(dynamic reply) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: const BoxDecoration(
        color: AppTheme.surfaceHigh,
        border: Border(left: BorderSide(color: AppTheme.primary, width: 3)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  reply.senderName,
                  style: const TextStyle(
                    color: AppTheme.primary,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
                Text(
                  (reply.text != null && (reply.text as String).isNotEmpty)
                      ? reply.text as String
                      : '📷 Фото',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: AppTheme.textSecondary, fontSize: 13),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 18),
            color: AppTheme.textSecondary,
            onPressed: () =>
                ref.read(chatProvider.notifier).setReplyTo(null),
          ),
        ],
      ),
    );
  }

  Widget _imagePreview(XFile file) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 0),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.network(
              file.path,
              width: 60,
              height: 60,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                width: 60,
                height: 60,
                color: AppTheme.surfaceHigh,
                child: const Icon(Icons.image, color: AppTheme.textSecondary),
              ),
            ),
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Фото прикреплено',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 18),
            color: AppTheme.textSecondary,
            onPressed: () => setState(() => _pendingImage = null),
          ),
        ],
      ),
    );
  }
}