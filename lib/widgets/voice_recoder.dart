import 'dart:io';
import 'package:flutter/material.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';

class VoiceRecorderBar extends StatefulWidget {
  final Function(File audioFile, int durationSeconds) onSend;
  final VoidCallback onCancel;

  const VoiceRecorderBar({super.key, required this.onSend, required this.onCancel});

  @override
  State<VoiceRecorderBar> createState() => _VoiceRecorderBarState();
}

class _VoiceRecorderBarState extends State<VoiceRecorderBar> {
  late final AudioRecorder _audioRecorder;
  bool _isRecording = false;
  int _recordSeconds = 0;
  String? _recordedPath;

  @override
  void initState() {
    super.initState();
    _audioRecorder = AudioRecorder();
    _startRecording();
  }

  Future<void> _startRecording() async {
    try {
      if (await _audioRecorder.hasPermission()) {
        final dir = await getTemporaryDirectory();
        _recordedPath = '${dir.path}/voice_slice_${DateTime.now().millisecondsSinceEpoch}.m4a';
        
        await _audioRecorder.start(
          const RecordConfig(encoder: AudioEncoder.aacLc),
          path: _recordedPath!,
        );

        setState(() => _isRecording = true);
        
        // Timer simulation for duration
        _startTimer();
      }
    } catch (e) {
      debugPrint('Error starting record: $e');
    }
  }

  void _startTimer() {
    Future.delayed(const Duration(seconds: 1), () {
      if (_isRecording && mounted) {
        setState(() => _recordSeconds++);
        _startTimer();
      }
    });
  }

  Future<void> _stopAndSend() async {
    final path = await _audioRecorder.stop();
    setState(() => _isRecording = false);
    if (path != null) {
      widget.onSend(File(path), _recordSeconds);
    }
  }

  Future<void> _cancelRecord() async {
    await _audioRecorder.stop();
    setState(() => _isRecording = false);
    widget.onCancel();
  }

  @override
  void dispose() {
    _audioRecorder.dispose();
    super.dispose();
  }

  String _formatTime(int seconds) {
    final mins = (seconds ~/ 60).toString().padLeft(2, '0');
    final secs = (seconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF0F2F2F),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF10B981).withOpacity(0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.mic, color: Colors.redAccent, size: 20),
          const SizedBox(width: 8),
          Text(
            'Recording... ${_formatTime(_recordSeconds)}',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          const Spacer(),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.grey),
            onPressed: _cancelRecord,
            tooltip: 'Cancel',
          ),
          IconButton(
            icon: const Icon(Icons.send, color: Color(0xFF10B981)),
            onPressed: _stopAndSend,
            tooltip: 'Send Voice Slice',
          ),
        ],
      ),
    );
  }
}