import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/util/download.dart';
import '../models/message.dart';
import 'image_viewer.dart';

class MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final bool isOwn;
  final String baseUrl;
  final VoidCallback? onReplyTap;
  final void Function(ChatMessage)? onLongPress;

  const MessageBubble({
    super.key,
    required this.message,
    required this.isOwn,
    required this.baseUrl,
    this.onReplyTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final hasText = message.text != null && message.text!.isNotEmpty;
    final hasImage = message.imageUrl != null;

    return Align(
      alignment: isOwn ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: () => onLongPress?.call(message),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
          constraints: const BoxConstraints(maxWidth: 520),
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
          decoration: BoxDecoration(
            color: isOwn ? AppTheme.bubbleOwn : AppTheme.bubbleOther,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(14),
              topRight: const Radius.circular(14),
              bottomLeft: Radius.circular(isOwn ? 14 : 4),
              bottomRight: Radius.circular(isOwn ? 4 : 14),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!isOwn)
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text(
                    message.senderName,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.primary,
                    ),
                  ),
                ),
              if (message.forwardedFrom != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.forward,
                        size: 12,
                        color: isOwn
                            ? Colors.white70
                            : AppTheme.textSecondary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Переслано от ${message.forwardedFrom}',
                        style: TextStyle(
                          fontSize: 11,
                          fontStyle: FontStyle.italic,
                          color: isOwn
                              ? Colors.white70
                              : AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              if (message.replyTo != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: _replyPreview(context, isOwn),
                ),
              if (hasImage)
                Padding(
                  padding: EdgeInsets.only(bottom: hasText ? 6 : 0),
                  child: _image(context, hasImage: hasImage, hasText: hasText),
                ),
              if (hasText)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Flexible(
                      child: SelectableText(
                        message.text!,
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.35,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    _time(isOwn),
                  ],
                )
              else if (hasImage)
                const SizedBox.shrink()
              else
                _time(isOwn),
            ],
          ),
        ),
      ),
    );
  }

  Widget _time(bool isOwn) => Text(
        DateFormat.Hm().format(message.timestamp),
        style: TextStyle(
          fontSize: 10,
          color: isOwn ? Colors.white70 : AppTheme.textSecondary,
        ),
      );

  Widget _replyPreview(BuildContext context, bool isOwn) {
    return GestureDetector(
      onTap: onReplyTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.18),
          borderRadius: BorderRadius.circular(6),
          border: Border(
            left: BorderSide(
              color: isOwn ? Colors.white : AppTheme.primary,
              width: 3,
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              message.replyTo!.senderName,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isOwn ? Colors.white : AppTheme.primary,
              ),
            ),
            Text(
              message.replyTo!.text != null &&
                      (message.replyTo!.text as String).isNotEmpty
                  ? message.replyTo!.text as String
                  : '📷 Фото',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: isOwn ? Colors.white70 : AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _image(BuildContext context,
      {required bool hasImage, required bool hasText}) {
    final full = '$baseUrl${message.imageUrl}';
    final image = GestureDetector(
      onTap: () {
        showDialog(
          context: context,
          barrierColor: Colors.black87,
          builder: (_) => ImageViewerDialog(
            baseUrl: baseUrl,
            imageUrl: message.imageUrl!,
          ),
        );
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 300, maxHeight: 400),
          child: Stack(
            children: [
              Image.network(
                full,
                fit: BoxFit.cover,
                loadingBuilder: (_, child, p) => p == null
                    ? child
                    : Container(
                        width: 300,
                        height: 180,
                        color: AppTheme.surfaceHigh,
                        child: const Center(
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                errorBuilder: (_, __, ___) => Container(
                  width: 200,
                  height: 100,
                  color: AppTheme.surfaceHigh,
                  child: const Icon(Icons.broken_image_outlined),
                ),
              ),
              if (!hasText)
                Positioned(
                  right: 6,
                  bottom: 6,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      DateFormat.Hm().format(message.timestamp),
                      style:
                          const TextStyle(color: Colors.white, fontSize: 10),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    return Stack(
      children: [
        image,
        if (hasText)
          Positioned(
            top: 4,
            right: 4,
            child: GestureDetector(
              onTap: () => openDownload(
                  context, '$baseUrl${message.imageUrl}?download=1'),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                  color: Colors.black54,
                  shape: BoxShape.circle,
                ),
                child:
                    const Icon(Icons.download, size: 16, color: Colors.white),
              ),
            ),
          ),
      ],
    );
  }
}