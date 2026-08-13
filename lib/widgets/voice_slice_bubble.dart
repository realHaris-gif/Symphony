import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';

class VoiceSliceBubble extends StatefulWidget {
  final String audioUrl;
  final int durationSeconds;
  final bool isMe;

  const VoiceSliceBubble({
    super.key,
    required this.audioUrl,
    required this.durationSeconds,
    required this.isMe,
  });

  @override
  State<VoiceSliceBubble> createState() => _VoiceSliceBubbleState();
}

class _VoiceSliceBubbleState extends State<VoiceSliceBubble> {
  late final AudioPlayer _audioPlayer;
  bool _isPlaying = false;
  Duration _position = Duration.zero;

  static const Color colorMerino = Color(0xFFF5EEDD);
  static const Color colorRockBlue = Color(0xFF84B3CE);
  static const Color colorVeniceBlue = Color(0xFF16587B);

  @override
  void initState() {
    super.initState();
    _audioPlayer = AudioPlayer();

    _audioPlayer.onPlayerStateChanged.listen((state) {
      if (mounted) {
        setState(() => _isPlaying = state == PlayerState.playing);
      }
    });

    _audioPlayer.onPositionChanged.listen((pos) {
      if (mounted) setState(() => _position = pos);
    });

    _audioPlayer.onPlayerComplete.listen((_) {
      if (mounted) {
        setState(() {
          _isPlaying = false;
          _position = Duration.zero;
        });
      }
    });
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _togglePlay() async {
    if (_isPlaying) {
      await _audioPlayer.pause();
    } else {
      final isNetwork = widget.audioUrl.startsWith('http://') || widget.audioUrl.startsWith('https://');
      if (isNetwork) {
        await _audioPlayer.play(UrlSource(widget.audioUrl));
      } else {
        await _audioPlayer.play(DeviceFileSource(widget.audioUrl));
      }
    }
  }

  String _formatDuration(Duration d) {
    final mins = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final secs = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final textColor = widget.isMe ? colorVeniceBlue : colorMerino;
    final waveColor = widget.isMe ? colorVeniceBlue : colorRockBlue;

    return Container(
      constraints: const BoxConstraints(minWidth: 200, maxWidth: 260),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: _togglePlay,
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: textColor.withOpacity(0.15),
              ),
              child: Icon(
                _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                color: textColor,
                size: 22,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 32,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: _AnalogSineWavePainter(
                      color: waveColor,
                      progress: widget.durationSeconds > 0
                          ? (_position.inSeconds / widget.durationSeconds).clamp(0.0, 1.0)
                          : 0.0,
                      isPlaying: _isPlaying,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _isPlaying
                      ? _formatDuration(_position)
                      : '0:${widget.durationSeconds.toString().padLeft(2, '0')}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: textColor.withOpacity(0.7),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AnalogSineWavePainter extends CustomPainter {
  final Color color;
  final double progress;
  final bool isPlaying;

  _AnalogSineWavePainter({
    required this.color,
    required this.progress,
    required this.isPlaying,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withOpacity(0.4)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final activePaint = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path();
    final activePath = Path();
    final centerY = size.height / 2;
    final width = size.width;
    
    const frequency = 3.0;
    final amplitude = size.height * 0.35;

    path.moveTo(0, centerY);
    activePath.moveTo(0, centerY);

    final progressX = width * progress;

    for (double x = 0; x <= width; x += 1.0) {
      final normalization = x / width;
      final envelope = math.sin(normalization * math.pi);
      final y = centerY + math.sin((normalization * frequency * 2 * math.pi)) * amplitude * envelope;

      path.lineTo(x, y);
      if (x <= progressX) {
        activePath.lineTo(x, y);
      }
    }

    canvas.drawPath(path, paint);
    canvas.drawPath(activePath, activePaint);

    final gridPaint = Paint()
      ..color = color.withOpacity(0.2)
      ..strokeWidth = 0.5
      ..style = PaintingStyle.stroke;
    
    canvas.drawLine(Offset(0, centerY), Offset(width, centerY), gridPaint);
  }

  @override
  bool shouldRepaint(covariant _AnalogSineWavePainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.isPlaying != isPlaying;
  }
}