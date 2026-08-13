import 'package:flutter/material.dart';
// Note: You can add video_player package if you want inline playback, 
// or launch/preview using a video dialog.

class VideoSliceBubble extends StatelessWidget {
  final String videoUrl;
  final int durationSeconds;
  final bool isMe;

  const VideoSliceBubble({
    super.key,
    required this.videoUrl,
    required this.durationSeconds,
    required this.isMe,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 200, maxHeight: 200),
      decoration: BoxDecoration(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF10B981).withOpacity(0.3)),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          const ClipRRect(
            borderRadius: BorderRadius.all(Radius.circular(12)),
            child: Icon(Icons.videocam, size: 48, color: Colors.white24),
          ),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.black45,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.play_arrow, color: Color(0xFF10B981), size: 32),
          ),
          Positioned(
            bottom: 8,
            left: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.black87,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                '0:${durationSeconds.toString().padLeft(2, '0')}',
                style: const TextStyle(color: Colors.white, fontSize: 10),
              ),
            ),
          ),
        ],
      ),
    );
  }
}