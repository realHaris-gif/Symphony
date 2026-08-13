import 'dart:convert';

class CanvasItem {
  final String id;
  final String creatorId;
  final String creatorName;
  final String? creatorAvatarUrl;
  final String itemType; 
  final String content;
  final String? mediaUrl;
  final Map<String, dynamic> payload;
  final String visibility; 
  final List<String> recipientIds;
  final DateTime createdAt;
  final DateTime? expiresAt;
  final Map<String, int> reactions; // e.g., {'heart': 3, 'spark': 5}

  CanvasItem({
    required this.id,
    required this.creatorId,
    required this.creatorName,
    this.creatorAvatarUrl,
    required this.itemType,
    required this.content,
    this.mediaUrl,
    required this.payload,
    required this.visibility,
    required this.recipientIds,
    required this.createdAt,
    this.expiresAt,
    required this.reactions,
  });

  factory CanvasItem.fromMap(String id, Map<String, dynamic> map) {
    return CanvasItem(
      id: id,
      creatorId: map['creator_id'] ?? '',
      creatorName: map['creator_name'] ?? 'Symphony User',
      creatorAvatarUrl: map['creator_avatar_url'],
      itemType: map['item_type'] ?? 'text',
      content: map['content'] ?? '',
      mediaUrl: map['media_url'],
      payload: map['payload'] is String ? jsonDecode(map['payload']) : (map['payload'] ?? {}),
      visibility: map['visibility'] ?? 'all_connections',
      recipientIds: List<String>.from(map['recipient_ids'] ?? []),
      createdAt: map['created_at'] != null ? DateTime.parse(map['created_at']) : DateTime.now(),
      expiresAt: map['expires_at'] != null ? DateTime.parse(map['expires_at']) : null,
      reactions: Map<String, int>.from(map['reactions'] ?? {}),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'creator_id': creatorId,
      'creator_name': creatorName,
      'creator_avatar_url': creatorAvatarUrl,
      'item_type': itemType,
      'content': content,
      'media_url': mediaUrl,
      'payload': payload,
      'visibility': visibility,
      'recipient_ids': recipientIds,
      'created_at': createdAt.toIso8601String(),
      'expires_at': expiresAt?.toIso8601String(),
      'reactions': reactions,
    };
  }
}