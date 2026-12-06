class ReplyRef {
  final String id;
  final String senderName;
  final String? text;
  final String? imageUrl;

  ReplyRef({
    required this.id,
    required this.senderName,
    this.text,
    this.imageUrl,
  });

  factory ReplyRef.fromJson(Map<String, dynamic> j) => ReplyRef(
        id: j['id'] as String,
        senderName: j['senderName'] as String,
        text: j['text'] as String?,
        imageUrl: j['imageUrl'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'senderName': senderName,
        'text': text,
        'imageUrl': imageUrl,
      };
}

class ChatMessage {
  final String id;
  final String senderId;
  final String senderName;
  final String? text;
  final String? imageUrl;
  final DateTime timestamp;
  final String channelId;
  final ReplyRef? replyTo;
  final String? forwardedFrom;
  final bool pinned;

  ChatMessage({
    required this.id,
    required this.senderId,
    required this.senderName,
    this.text,
    this.imageUrl,
    required this.timestamp,
    this.channelId = 'general',
    this.replyTo,
    this.forwardedFrom,
    this.pinned = false,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
        id: json['id'] as String,
        senderId: json['senderId'] as String,
        senderName: json['senderName'] as String,
        text: json['text'] as String?,
        imageUrl: json['imageUrl'] as String?,
        timestamp: DateTime.parse(json['timestamp'] as String).toLocal(),
        channelId: (json['channelId'] as String?) ?? 'general',
        replyTo: json['replyTo'] != null
            ? ReplyRef.fromJson(json['replyTo'] as Map<String, dynamic>)
            : null,
        forwardedFrom: json['forwardedFrom'] as String?,
        pinned: (json['pinned'] as bool?) ?? false,
      );

  ChatMessage copyWith({bool? pinned}) => ChatMessage(
        id: id,
        senderId: senderId,
        senderName: senderName,
        text: text,
        imageUrl: imageUrl,
        timestamp: timestamp,
        channelId: channelId,
        replyTo: replyTo,
        forwardedFrom: forwardedFrom,
        pinned: pinned ?? this.pinned,
      );
}