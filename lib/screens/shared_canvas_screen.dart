import 'dart:io';
import 'dart:ui';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import '../services/firebase_service.dart';
import '../models/canvas_item_model.dart';
import '../widgets/symphony_bottom_nav.dart';
import 'home_screen.dart';
import 'connections_screen.dart';
import 'memories_screen.dart';
import 'profile_screen.dart';

class SharedCanvasScreen extends StatefulWidget {
  final String? chatId;
  final String? peerName;

  const SharedCanvasScreen({
    super.key,
    this.chatId,
    this.peerName,
  });

  @override
  State<SharedCanvasScreen> createState() => _SharedCanvasScreenState();
}

class _SharedCanvasScreenState extends State<SharedCanvasScreen> {
  final _service = FirebaseService();
  final _auth = FirebaseAuth.instance;

  String? _selectedPeerId;
  List<Map<String, dynamic>> _connections = [];
  bool _isLoadingConnections = true;

  // Palette Constants matching Home, Connections, Auth & Profile
  static const Color colorMerino = Color(0xFFF5EEDD);
  static const Color colorRockBlue = Color(0xFF84B3CE);
  static const Color colorVeniceBlue = Color(0xFF16587B);

  @override
  void initState() {
    super.initState();
    _loadConnections();
  }

  Future<void> _loadConnections() async {
    try {
      final connections = await _service.fetchUserConnections();
      if (mounted) {
        setState(() {
          _connections = connections;
          _isLoadingConnections = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingConnections = false);
    }
  }

  void _showComposerModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _CanvasComposerModal(
        onPosted: () {
          setState(() {});
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = _auth.currentUser?.uid;

    return Scaffold(
      extendBody: true,
      backgroundColor: colorMerino,
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              image: DecorationImage(
                image: AssetImage('auth_bg.jpeg'),
                fit: BoxFit.cover,
              ),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  colorVeniceBlue.withOpacity(0.35),
                  colorVeniceBlue.withOpacity(0.65),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Bar & Title
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text(
                            'Canvas ✦',
                            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: colorMerino),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Ambient connection space',
                            style: TextStyle(fontSize: 13, color: colorMerino),
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.add_circle_outline, size: 28, color: colorMerino),
                        onPressed: _showComposerModal,
                      ),
                    ],
                  ),
                ),

                // Connection Strip (Instagram Notes style)
                SizedBox(
                  height: 96,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: _connections.length + 1,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 14),
                          child: GestureDetector(
                            onTap: _showComposerModal,
                            child: Column(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(30),
                                  child: BackdropFilter(
                                    filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                                    child: Container(
                                      width: 60,
                                      height: 60,
                                      decoration: BoxDecoration(
                                        color: colorMerino.withOpacity(0.8),
                                        borderRadius: BorderRadius.circular(30),
                                        border: Border.all(color: Colors.white.withOpacity(0.9), width: 1.5),
                                      ),
                                      child: const Icon(Icons.add, color: colorVeniceBlue, size: 24),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                const Text('Your Note', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: colorMerino)),
                              ],
                            ),
                          ),
                        );
                      }

                      final conn = _connections[index - 1];
                      final peerId = conn['id'];
                      final peerName = conn['full_name'];
                      final avatarUrl = conn['avatar_url'];
                      final isSelected = _selectedPeerId == peerId;

                      return Padding(
                        padding: const EdgeInsets.only(right: 14),
                        child: GestureDetector(
                          onTap: () => setState(() => _selectedPeerId = isSelected ? null : peerId),
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(2.5),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: isSelected ? const LinearGradient(colors: [colorVeniceBlue, colorRockBlue]) : null,
                                  border: !isSelected ? Border.all(color: Colors.white.withOpacity(0.8), width: 1.5) : null,
                                ),
                                child: CircleAvatar(
                                  radius: 28,
                                  backgroundColor: colorMerino.withOpacity(0.8),
                                  backgroundImage: (avatarUrl != null && (avatarUrl.startsWith('http://') || avatarUrl.startsWith('https://')))
                                      ? NetworkImage(avatarUrl)
                                      : null,
                                  child: avatarUrl == null
                                      ? Text(peerName.isNotEmpty ? peerName[0].toUpperCase() : '?', style: const TextStyle(fontWeight: FontWeight.w800, color: colorVeniceBlue))
                                      : ((!avatarUrl.startsWith('http://') && !avatarUrl.startsWith('https://'))
                                          ? ClipRRect(
                                              borderRadius: BorderRadius.circular(28),
                                              child: Image.file(File(avatarUrl), fit: BoxFit.cover, width: 56, height: 56, errorBuilder: (_, __, ___) => Text(peerName.isNotEmpty ? peerName[0].toUpperCase() : '?', style: const TextStyle(fontWeight: FontWeight.w800, color: colorVeniceBlue))),
                                            )
                                          : null),
                                ),
                              ),
                              const SizedBox(height: 6),
                              SizedBox(
                                width: 64,
                                child: Text(
                                  peerName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 12, fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600, color: colorMerino),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),

                const SizedBox(height: 8),

                // Canvas Feed Stream
                Expanded(
                  child: StreamBuilder<List<CanvasItem>>(
                    stream: _service.streamCanvasFeed(),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator(color: colorMerino));
                      }

                      var items = snapshot.data ?? [];
                      if (_selectedPeerId != null) {
                        items = items.where((item) => item.creatorId == _selectedPeerId).toList();
                      }

                      if (items.isEmpty) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Text('✦', style: TextStyle(fontSize: 36, color: colorRockBlue)),
                                const SizedBox(height: 12),
                                const Text(
                                  'Nothing has been left here yet.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: colorMerino),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Leave something for someone.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 13, color: colorMerino.withOpacity(0.8)),
                                ),
                                const SizedBox(height: 20),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: colorMerino,
                                    foregroundColor: colorVeniceBlue,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                                    elevation: 0,
                                  ),
                                  onPressed: _showComposerModal,
                                  child: const Text('+ Create something', style: TextStyle(fontWeight: FontWeight.w800)),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      return ListView.builder(
                        padding: const EdgeInsets.only(bottom: 100),
                        itemCount: items.length,
                        itemBuilder: (context, index) {
                          final item = items[index];
                          final isMe = item.creatorId == currentUserId;

                          return _CanvasCardItem(
                            item: item,
                            isMe: isMe,
                            onDelete: () => _service.deleteCanvasItemDoc(item.id),
                            onReaction: (reactionType) => _service.addCanvasReaction(item.id, reactionType, item.reactions),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SymphonyBottomNav(
        currentIndex: 2,
        onItemSelected: (index) {
          if (index == 0) {
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const HomeScreen()));
          } else if (index == 1) {
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const ConnectionsScreen()));
          } else if (index == 2) {
            // Already on Canvas
          } else if (index == 3) {
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MemoriesScreen()));
          } else if (index == 4) {
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const ProfileScreen()));
          }
        },
      ),
    );
  }
}

// Canvas Note Card Widget with Glassmorphism
class _CanvasCardItem extends StatelessWidget {
  final CanvasItem item;
  final bool isMe;
  final VoidCallback onDelete;
  final Function(String) onReaction;

  const _CanvasCardItem({
    required this.item,
    required this.isMe,
    required this.onDelete,
    required this.onReaction,
  });

  static const Color colorMerino = Color(0xFFF5EEDD);
  static const Color colorRockBlue = Color(0xFF84B3CE);
  static const Color colorVeniceBlue = Color(0xFF16587B);

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: colorMerino.withOpacity(0.85),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withOpacity(0.9), width: 1.2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: colorMerino,
                    backgroundImage: (item.creatorAvatarUrl != null && (item.creatorAvatarUrl!.startsWith('http://') || item.creatorAvatarUrl!.startsWith('https://')))
                        ? NetworkImage(item.creatorAvatarUrl!)
                        : null,
                    child: item.creatorAvatarUrl == null
                        ? Text(item.creatorName.isNotEmpty ? item.creatorName[0].toUpperCase() : '?', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: colorVeniceBlue))
                        : ((!item.creatorAvatarUrl!.startsWith('http://') && !item.creatorAvatarUrl!.startsWith('https://'))
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(18),
                                child: Image.file(File(item.creatorAvatarUrl!), fit: BoxFit.cover, width: 36, height: 36, errorBuilder: (_, __, ___) => Text(item.creatorName.isNotEmpty ? item.creatorName[0].toUpperCase() : '?', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: colorVeniceBlue))),
                              )
                            : null),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.creatorName, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: colorVeniceBlue)),
                        const SizedBox(height: 1),
                        Text(_formatTimeAgo(item.createdAt), style: TextStyle(fontSize: 11, color: colorVeniceBlue.withOpacity(0.7))),
                      ],
                    ),
                  ),
                  if (isMe)
                    IconButton(
                      icon: Icon(Icons.more_horiz, size: 18, color: colorVeniceBlue.withOpacity(0.7)),
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        onDelete();
                      },
                    ),
                ],
              ),
              const SizedBox(height: 14),
              _buildContent(),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      _buildReactionButton('❤️', 'heart'),
                      const SizedBox(width: 8),
                      _buildReactionButton('✨', 'spark'),
                      const SizedBox(width: 8),
                      _buildReactionButton('🌊', 'wave'),
                    ],
                  ),
                  if (item.expiresAt != null)
                    Row(
                      children: [
                        Icon(Icons.timer_outlined, size: 12, color: colorVeniceBlue.withOpacity(0.7)),
                        const SizedBox(width: 4),
                        Text('Expires soon', style: TextStyle(fontSize: 11, color: colorVeniceBlue.withOpacity(0.7))),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent() {
    switch (item.itemType) {
      case 'voice':
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colorRockBlue.withOpacity(0.2),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colorRockBlue.withOpacity(0.5)),
          ),
          child: Row(
            children: [
              const Icon(Icons.play_arrow_rounded, color: colorVeniceBlue, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: List.generate(
                    24,
                    (index) => Container(
                      width: 3,
                      height: (10.0 + (index % 5) * 6).toDouble(),
                      decoration: BoxDecoration(
                        color: index % 3 == 0 ? colorRockBlue : colorVeniceBlue.withOpacity(0.4),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      case 'photo':
      case 'media':
      case 'doodle':
        if (item.mediaUrl != null && item.mediaUrl!.isNotEmpty) {
          final isNetwork = item.mediaUrl!.startsWith('http://') || item.mediaUrl!.startsWith('https://');
          return ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: isNetwork
                ? Image.network(item.mediaUrl!, height: 200, width: double.infinity, fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                          height: 200,
                          color: colorRockBlue.withOpacity(0.2),
                          child: const Center(child: Icon(Icons.broken_image_outlined, color: colorVeniceBlue)),
                        ))
                : Image.file(File(item.mediaUrl!), height: 200, width: double.infinity, fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                          height: 200,
                          color: colorRockBlue.withOpacity(0.2),
                          child: const Center(child: Icon(Icons.broken_image_outlined, color: colorVeniceBlue)),
                        )),
          );
        }
        return Text(item.content, style: const TextStyle(fontSize: 15, color: colorVeniceBlue, height: 1.4, fontWeight: FontWeight.w600));
      case 'futuredrop':
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [colorRockBlue.withOpacity(0.4), colorVeniceBlue.withOpacity(0.2)]),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(0.8)),
          ),
          child: Row(
            children: [
              const Icon(Icons.lock_clock_outlined, color: colorVeniceBlue, size: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('FutureDrop ✦', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: colorVeniceBlue)),
                    const SizedBox(height: 2),
                    Text(item.content, style: const TextStyle(fontSize: 14, color: colorVeniceBlue, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ],
          ),
        );
      default:
        return Text(item.content, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: colorVeniceBlue, height: 1.4));
    }
  }

  Widget _buildReactionButton(String emoji, String type) {
    final count = item.reactions[type] ?? 0;
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onReaction(type);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colorRockBlue.withOpacity(0.5)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 13)),
            if (count > 0) ...[
              const SizedBox(width: 4),
              Text('$count', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: colorVeniceBlue)),
            ],
          ],
        ),
      ),
    );
  }

  String _formatTimeAgo(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }
}

// Redesigned High-Visibility Glassmorphic Composer Modal with Drawing feature
class _CanvasComposerModal extends StatefulWidget {
  final VoidCallback onPosted;

  const _CanvasComposerModal({required this.onPosted});

  @override
  State<_CanvasComposerModal> createState() => _CanvasComposerModalState();
}

class _CanvasComposerModalState extends State<_CanvasComposerModal> {
  final TextEditingController _textController = TextEditingController();
  final FirebaseService _service = FirebaseService();

  String _selectedType = 'text';
  String _visibility = 'all_connections';
  String _expiration = '24 hours';
  File? _selectedFile;
  bool _isLoading = false;

  // Drawing state
  bool _isDrawingMode = false;
  final List<Offset?> _drawingPoints = [];
  final GlobalKey _drawingBoundaryKey = GlobalKey();

  final List<String> _visibilityOptions = ['all_connections', 'close_connections', 'select_people', 'only_me'];
  final List<String> _expirationOptions = ['Never', '1 hour', 'Today', '24 hours', '3 days', '7 days'];

  static const Color colorMerino = Color(0xFFF5EEDD);
  static const Color colorRockBlue = Color(0xFF84B3CE);
  static const Color colorVeniceBlue = Color(0xFF16587B);

  Future<void> _pickMedia() async {
    try {
      final result = await FilePicker.pickFiles(type: FileType.media);
      if (result != null && result.files.single.path != null) {
        setState(() {
          _selectedFile = File(result.files.single.path!);
          _selectedType = 'photo';
          _isDrawingMode = false;
        });
      }
    } catch (e) {
      debugPrint('Error picking media: $e');
    }
  }

  // Fixed: Save doodle capture to app document directory using path_provider securely
  Future<File?> _captureDrawing() async {
    try {
      RenderRepaintBoundary boundary = _drawingBoundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      var image = await boundary.toImage(pixelRatio: 3.0);
      ByteData? byteData = await image.toByteData(format: ImageByteFormat.png);
      Uint8List pngBytes = byteData!.buffer.asUint8List();

      final directory = await getApplicationDocumentsDirectory();
      final file = File('${directory.path}/doodle_${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(pngBytes);
      return file;
    } catch (e) {
      debugPrint('Error capturing drawing: $e');
      return null;
    }
  }

  Future<void> _submit() async {
    if (_textController.text.trim().isEmpty && _selectedFile == null && _drawingPoints.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add some text, media, or drawing first ✦'), backgroundColor: colorVeniceBlue),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      String? mediaUrl;
      if (_isDrawingMode && _drawingPoints.isNotEmpty) {
        final drawnFile = await _captureDrawing();
        if (drawnFile != null) {
          mediaUrl = await _service.uploadCanvasMedia(drawnFile, 'canvas_media');
          _selectedType = 'doodle';
        }
      } else if (_selectedFile != null) {
        mediaUrl = await _service.uploadCanvasMedia(_selectedFile!, 'canvas_media');
      }

      await _service.createCanvasItem(
        itemType: _selectedType,
        content: _textController.text.trim().isEmpty ? 'Shared creation ✦' : _textController.text.trim(),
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
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 35, sigmaY: 35),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 440),
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: colorMerino.withOpacity(0.95),
              borderRadius: BorderRadius.circular(32),
              border: Border.all(color: Colors.white.withOpacity(0.95), width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.18),
                  blurRadius: 35,
                  offset: const Offset(0, 15),
                ),
              ],
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Leave something behind ✦',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: colorVeniceBlue),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: colorVeniceBlue),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  
                  // Content area: Switching between Drawing Canvas or Standard Input
                  if (_isDrawingMode) ...[
                    RepaintBoundary(
                      key: _drawingBoundaryKey,
                      child: Container(
                        height: 220,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.9),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: colorRockBlue.withOpacity(0.6), width: 1.5),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: Stack(
                            children: [
                              GestureDetector(
                                onPanUpdate: (details) {
                                  setState(() {
                                    RenderBox renderBox = context.findRenderObject() as RenderBox;
                                    _drawingPoints.add(details.localPosition);
                                  });
                                },
                                onPanEnd: (details) {
                                  setState(() {
                                    _drawingPoints.add(null);
                                  });
                                },
                                child: CustomPaint(
                                  painter: _DoodlePainter(points: _drawingPoints),
                                  size: Size.infinite,
                                ),
                              ),
                              Positioned(
                                right: 10,
                                top: 10,
                                child: IconButton(
                                  icon: const Icon(Icons.refresh, color: colorVeniceBlue),
                                  onPressed: () => setState(() => _drawingPoints.clear()),
                                  tooltip: 'Clear Drawing',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ] else ...[
                    TextField(
                      controller: _textController,
                      maxLines: 4,
                      style: const TextStyle(fontSize: 16, color: colorVeniceBlue, fontWeight: FontWeight.w600),
                      decoration: InputDecoration(
                        hintText: 'What are you thinking?',
                        hintStyle: TextStyle(color: colorVeniceBlue.withOpacity(0.5)),
                        filled: true,
                        fillColor: Colors.white.withOpacity(0.7),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide(color: colorRockBlue.withOpacity(0.5))),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide(color: colorRockBlue.withOpacity(0.5))),
                        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: const BorderSide(color: colorVeniceBlue, width: 1.5)),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.7),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: colorRockBlue.withOpacity(0.5)),
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          icon: Icon(Icons.image_outlined, color: _selectedFile != null ? colorVeniceBlue : colorVeniceBlue),
                          onPressed: _pickMedia,
                          tooltip: 'Add Photo/Video',
                        ),
                        IconButton(
                          icon: Icon(Icons.brush, color: _isDrawingMode ? colorVeniceBlue : colorVeniceBlue.withOpacity(0.6)),
                          onPressed: () {
                            setState(() {
                              _isDrawingMode = !_isDrawingMode;
                              if (_isDrawingMode) _selectedFile = null;
                            });
                          },
                          tooltip: 'Draw Doodle',
                        ),
                        const Spacer(),
                        if (_selectedFile != null)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: colorRockBlue.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Text(
                              'Photo Attached ✓',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: colorVeniceBlue),
                            ),
                          )
                        else if (_isDrawingMode)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: colorRockBlue.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Text(
                              'Drawing Mode Active ✦',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: colorVeniceBlue),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.7),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: colorRockBlue.withOpacity(0.5)),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _visibility,
                              dropdownColor: colorMerino,
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: colorVeniceBlue),
                              items: _visibilityOptions.map((v) => DropdownMenuItem(
                                value: v,
                                child: Text(v.replaceAll('_', ' '), style: const TextStyle(color: colorVeniceBlue)),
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
                            border: Border.all(color: colorRockBlue.withOpacity(0.5)),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _expiration,
                              dropdownColor: colorMerino,
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: colorVeniceBlue),
                              items: _expirationOptions.map((e) => DropdownMenuItem(
                                value: e,
                                child: Text(e, style: const TextStyle(color: colorVeniceBlue)),
                              )).toList(),
                              onChanged: (val) => setState(() => _expiration = val!),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colorVeniceBlue,
                        foregroundColor: colorMerino,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        elevation: 0,
                      ),
                      onPressed: _isLoading ? null : _submit,
                      child: _isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(color: colorMerino, strokeWidth: 2),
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
      ),
    );
  }
}

class _DoodlePainter extends CustomPainter {
  final List<Offset?> points;

  _DoodlePainter({required this.points});

  @override
  void paint(Canvas canvas, Size size) {
    Paint paint = Paint()
      ..color = const Color(0xFF16587B)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 4.0;

    for (int i = 0; i < points.length - 1; i++) {
      if (points[i] != null && points[i + 1] != null) {
        canvas.drawLine(points[i]!, points[i + 1]!, paint);
      } else if (points[i] != null && points[i + 1] == null) {
        canvas.drawPoints(PointMode.points, [points[i]!], paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}