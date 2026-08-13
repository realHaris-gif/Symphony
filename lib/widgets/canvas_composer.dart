import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import '../services/firebase_service.dart';

class CanvasComposerModal extends StatefulWidget {
  final VoidCallback onPosted;

  const CanvasComposerModal({super.key, required this.onPosted});

  @override
  State<CanvasComposerModal> createState() => _CanvasComposerModalState();
}

class _CanvasComposerModalState extends State<CanvasComposerModal> {
  final TextEditingController _textController = TextEditingController();
  final FirebaseService _service = FirebaseService();

  String _selectedType = 'text'; // text, voice, photo, futuredrop
  String _visibility = 'all_connections';
  String _expiration = '24 hours';
  File? _selectedFile;
  bool _isLoading = false;

  final List<String> _visibilityOptions = ['all_connections', 'close_connections', 'select_people', 'only_me'];
  final List<String> _expirationOptions = ['Never', '1 hour', 'Today', '24 hours', '3 days', '7 days'];

  Future<void> _pickMedia() async {
    try {
      final result = await FilePicker.pickFiles(type: FileType.media);
      if (result != null && result.files.single.path != null) {
        setState(() {
          _selectedFile = File(result.files.single.path!);
          _selectedType = 'photo';
        });
      }
    } catch (e) {
      debugPrint('Error picking media: $e');
    }
  }

  Future<void> _submit() async {
    if (_textController.text.trim().isEmpty && _selectedFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add some text or media first ✦'), backgroundColor: Colors.orangeAccent),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      String? mediaUrl;
      if (_selectedFile != null) {
        mediaUrl = await _service.uploadCanvasMedia(_selectedFile!, 'canvas_media');
      }

      await _service.createCanvasItem(
        itemType: _selectedType,
        content: _textController.text.trim().isEmpty ? 'Shared media ✦' : _textController.text.trim(),
        mediaUrl: mediaUrl,
        visibility: _visibility,
        expirationDuration: _expiration,
      );

      widget.onPosted();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to publish: $e'), backgroundColor: Colors.redAccent),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
        child: Container(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 20,
            bottom: MediaQuery.of(context).viewInsets.bottom + 28,
          ),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.85), // High visibility surface
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
            border: Border.all(color: Colors.white.withOpacity(0.95), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 30,
                offset: const Offset(0, -10),
              ),
            ],
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Handle bar
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFF111111).withOpacity(0.2),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Leave something behind ✦',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF111111),
                  ),
                ),
                const SizedBox(height: 16),

                // Text Input Card
                TextField(
                  controller: _textController,
                  maxLines: 4,
                  style: const TextStyle(fontSize: 16, color: Color(0xFF111111), fontWeight: FontWeight.w500),
                  decoration: InputDecoration(
                    hintText: 'What are you thinking?',
                    hintStyle: TextStyle(color: const Color(0xFF777277).withOpacity(0.7)),
                    filled: true,
                    fillColor: Colors.white.withOpacity(0.7),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: BorderSide(color: Colors.white.withOpacity(0.8), width: 1),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: BorderSide(color: Colors.white.withOpacity(0.8), width: 1),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: const BorderSide(color: Color(0xFFE8A7C4), width: 1.5),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Attachment Toolbar
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.6),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white.withOpacity(0.8)),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.image_outlined, color: Color(0xFF111111)),
                        onPressed: _pickMedia,
                        tooltip: 'Add Photo/Video',
                      ),
                      IconButton(
                        icon: const Icon(Icons.mic_none_outlined, color: Color(0xFF111111)),
                        onPressed: () => setState(() => _selectedType = 'voice'),
                        tooltip: 'Voice Note',
                      ),
                      IconButton(
                        icon: const Icon(Icons.lock_clock_outlined, color: Color(0xFF111111)),
                        onPressed: () => setState(() => _selectedType = 'futuredrop'),
                        tooltip: 'FutureDrop',
                      ),
                      const Spacer(),
                      if (_selectedFile != null)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE8A7C4).withOpacity(0.2),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text(
                            'Media Attached ✓',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF111111)),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Dropdowns for Visibility and Expiration
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.7),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.white.withOpacity(0.8)),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _visibility,
                            dropdownColor: Colors.white,
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF111111)),
                            items: _visibilityOptions.map((v) => DropdownMenuItem(
                              value: v,
                              child: Text(v.replaceAll('_', ' '), style: const TextStyle(color: Color(0xFF111111))),
                            )).toList(),
                            onChanged: (val) => setState(() => _visibility = val!),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.7),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.white.withOpacity(0.8)),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _expiration,
                            dropdownColor: Colors.white,
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF111111)),
                            items: _expirationOptions.map((e) => DropdownMenuItem(
                              value: e,
                              child: Text(e, style: const TextStyle(color: Color(0xFF111111))),
                            )).toList(),
                            onChanged: (val) => setState(() => _expiration = val!),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Publish Button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFE8A7C4),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      elevation: 0,
                    ),
                    onPressed: _isLoading ? null : _submit,
                    child: _isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : const Text(
                            'Publish to Canvas ✦',
                            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}