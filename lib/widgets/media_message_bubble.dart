import 'package:flutter/material.dart';

class MediaMessageBubble extends StatelessWidget {
  final String url;
  final String fileName;
  final String mediaType; // 'image' or 'file'
  final bool isMe;

  const MediaMessageBubble({
    super.key,
    required this.url,
    required this.fileName,
    required this.mediaType,
    required this.isMe,
  });

  @override
  Widget build(BuildContext context) {
    if (mediaType == 'image') {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 220, maxHeight: 220),
          child: Image.network(
            url,
            fit: BoxFit.cover,
            loadingBuilder: (context, child, loadingProgress) {
              if (loadingProgress == null) return child;
              return Container(
                height: 150,
                alignment: Alignment.center,
                child: const CircularProgressIndicator(color: Color(0xFF10B981)),
              );
            },
            errorBuilder: (context, error, stackTrace) => const Padding(
              padding: EdgeInsets.all(8.0),
              child: Text('Failed to load image', style: TextStyle(color: Colors.redAccent, fontSize: 12)),
            ),
          ),
        ),
      );
    } else {
      // General File Attachment UI
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.insert_drive_file, color: Color(0xFF10B981), size: 28),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  fileName.isNotEmpty ? fileName : 'Attachment',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                const Text(
                  'Tap to view/download',
                  style: TextStyle(color: Colors.grey, fontSize: 10),
                ),
              ],
            ),
          ),
        ],
      );
    }
  }
}