import 'dart:io';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../services/firebase_service.dart';
import '../widgets/symphony_bottom_nav.dart';
import '../widgets/skeleton_loading.dart';
import 'home_screen.dart';
import 'connections_screen.dart';
import 'shared_canvas_screen.dart';
import 'profile_screen.dart';

class MemoriesScreen extends StatefulWidget {
  const MemoriesScreen({super.key});

  @override
  State<MemoriesScreen> createState() => _MemoriesScreenState();
}

class _MemoriesScreenState extends State<MemoriesScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseService _firebaseService = FirebaseService();
  
  bool _isLoading = true;
  List<Map<String, dynamic>> _memories = [];
  String? _errorMessage;

  static const Color colorMerino = Color(0xFFF5EEDD);
  static const Color colorRockBlue = Color(0xFF84B3CE);
  static const Color colorVeniceBlue = Color(0xFF16587B);

  @override
  void initState() {
    super.initState();
    _fetchMemories();
  }

  Future<void> _fetchMemories() async {
    try {
      setState(() => _isLoading = true);
      final currentUser = _auth.currentUser;
      if (currentUser == null) throw Exception('No authenticated Firebase user');

      final snapshot = await _db
          .collection('memories')
          .where('participants', arrayContains: currentUser.uid)
          .get();

      final loadedList = snapshot.docs.map((doc) {
        return {
          'id': doc.id,
          ...doc.data(),
        };
      }).toList();

      loadedList.sort((a, b) {
        final timeA = (a['created_at'] as Timestamp?)?.toDate() ?? DateTime.now();
        final timeB = (b['created_at'] as Timestamp?)?.toDate() ?? DateTime.now();
        return timeB.compareTo(timeA);
      });

      if (mounted) {
        setState(() {
          _memories = loadedList;
          _isLoading = false;
          _errorMessage = null;
        });
      }
    } catch (e) {
      debugPrint('Error fetching memories: $e');
      if (mounted) {
        setState(() {
          _errorMessage = 'Failed to load memories: $e';
          _isLoading = false;
        });
      }
    }
  }

  void _openAddMemoryModal() {
    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.3),
      builder: (context) => const _AddMemoryDialog(),
    ).then((_) => _fetchMemories());
  }

  Widget _buildMemoryImage(String mediaUrl) {
    if (mediaUrl.isEmpty) {
      return Container(
        height: 260,
        color: Colors.grey.shade200,
        child: const Center(child: Icon(Icons.broken_image)),
      );
    }

    final isNetwork = mediaUrl.startsWith('http://') || mediaUrl.startsWith('https://');

    if (isNetwork) {
      return Image.network(
        mediaUrl,
        height: 260,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Container(
          height: 260,
          color: Colors.grey.shade200,
          child: const Center(child: Icon(Icons.broken_image)),
        ),
      );
    } else {
      return Image.file(
        File(mediaUrl),
        height: 260,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Container(
          height: 260,
          color: Colors.grey.shade200,
          child: const Center(child: Icon(Icons.broken_image)),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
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
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Text(
                                'MEMORIES',
                                style: TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800,
                                  color: colorMerino,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Text('✦', style: TextStyle(fontSize: 18, color: colorRockBlue)),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'The little moments worth keeping.',
                            style: TextStyle(
                              fontSize: 13,
                              color: colorMerino.withOpacity(0.8),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      GestureDetector(
                        onTap: _openAddMemoryModal,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 25, sigmaY: 25),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                              decoration: BoxDecoration(
                                color: colorMerino.withOpacity(0.85),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: Colors.white.withOpacity(0.9), width: 1.5),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.12),
                                    blurRadius: 20,
                                    offset: const Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: Row(
                                children: const [
                                  Icon(Icons.add_a_photo_outlined, size: 16, color: colorVeniceBlue),
                                  SizedBox(width: 6),
                                  Text(
                                    'Add',
                                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: colorVeniceBlue),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // Memory Wall Body with Custom Tailored Skeleton Loader
                Expanded(
                  child: _isLoading
                      ? _buildMemoriesSkeleton()
                      : _errorMessage != null
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24.0),
                                child: Text(
                                  _errorMessage!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Colors.redAccent, fontSize: 13),
                                ),
                              ),
                            )
                          : _memories.isEmpty
                              ? Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(32.0),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        const Icon(Icons.photo_album_outlined, size: 56, color: colorMerino),
                                        const SizedBox(height: 16),
                                        const Text(
                                          'Your wall is empty.',
                                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: colorMerino),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          'Start keeping the moments you\'ll want to remember.',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(fontSize: 13, color: colorMerino.withOpacity(0.8)),
                                        ),
                                        const SizedBox(height: 24),
                                        ElevatedButton(
                                          onPressed: _openAddMemoryModal,
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: colorMerino,
                                            foregroundColor: colorVeniceBlue,
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                                            elevation: 0,
                                          ),
                                          child: const Text('+ Add your first memory', style: TextStyle(fontWeight: FontWeight.w800)),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                              : ListView.builder(
                                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 110),
                                  itemCount: _memories.length,
                                  itemBuilder: (context, index) {
                                    final memory = _memories[index];
                                    final rotations = [-0.035, 0.017, -0.017, 0.035];
                                    final rotationAngle = rotations[index % rotations.length];

                                    DateTime? createdAt;
                                    final rawTime = memory['created_at'];
                                    if (rawTime is Timestamp) {
                                      createdAt = rawTime.toDate();
                                    } else {
                                      createdAt = DateTime.tryParse(rawTime?.toString() ?? '') ?? DateTime.now();
                                    }

                                    return Transform.rotate(
                                      angle: rotationAngle,
                                      child: GestureDetector(
                                        onTap: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => MemoryDetailScreen(memory: memory),
                                            ),
                                          ).then((_) => _fetchMemories());
                                        },
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(16),
                                          child: BackdropFilter(
                                            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                                            child: Container(
                                              margin: const EdgeInsets.symmetric(vertical: 14),
                                              padding: const EdgeInsets.all(12),
                                              decoration: BoxDecoration(
                                                color: colorMerino.withOpacity(0.9),
                                                borderRadius: BorderRadius.circular(16),
                                                border: Border.all(color: Colors.white.withOpacity(0.95), width: 1.5),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color: Colors.black.withOpacity(0.12),
                                                    blurRadius: 20,
                                                    offset: const Offset(0, 10),
                                                  ),
                                                ],
                                              ),
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  ClipRRect(
                                                    borderRadius: BorderRadius.circular(12),
                                                    child: _buildMemoryImage(memory['media_url'] ?? ''),
                                                  ),
                                                  const SizedBox(height: 12),
                                                  if (memory['caption'] != null && memory['caption'].toString().isNotEmpty) ...[
                                                    Text(
                                                      '"${memory['caption']}"',
                                                      style: const TextStyle(
                                                        fontSize: 15,
                                                        fontStyle: FontStyle.italic,
                                                        fontWeight: FontWeight.w700,
                                                        color: colorVeniceBlue,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 8),
                                                  ],
                                                  Row(
                                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                    children: [
                                                      Text(
                                                        DateFormat('MMM d, yyyy').format(createdAt.toLocal()),
                                                        style: TextStyle(
                                                          fontSize: 11,
                                                          color: colorVeniceBlue.withOpacity(0.7),
                                                          fontWeight: FontWeight.w600,
                                                        ),
                                                      ),
                                                      if (memory['location'] != null && memory['location'].toString().isNotEmpty)
                                                        Row(
                                                          children: [
                                                            Icon(Icons.location_on_outlined, size: 12, color: colorVeniceBlue.withOpacity(0.7)),
                                                            const SizedBox(width: 2),
                                                            Text(
                                                              memory['location'],
                                                              style: TextStyle(fontSize: 11, color: colorVeniceBlue.withOpacity(0.7), fontWeight: FontWeight.w600),
                                                            ),
                                                          ],
                                                        ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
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
        currentIndex: 3,
        onItemSelected: (index) {
          if (index == 0) {
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const HomeScreen()));
          } else if (index == 1) {
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const ConnectionsScreen()));
          } else if (index == 2) {
            _firebaseService.getConnections().then((conns) {
              if (conns.isNotEmpty) {
                final chatId = conns.first['chat_id'];
                final peerName = conns.first['peer']?['display_name'] ?? 'Canvas';
                if (chatId != null && chatId is String) {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (_) => SharedCanvasScreen(chatId: chatId, peerName: peerName)),
                  );
                }
              }
            });
          } else if (index == 3) {
            // Already on Memories
          } else if (index == 4) {
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const ProfileScreen()));
          }
        },
      ),
    );
  }

  // Tailored Skeleton Loader for Memories Screen
  Widget _buildMemoriesSkeleton() {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 110),
      itemCount: 2,
      physics: const NeverScrollableScrollPhysics(),
      itemBuilder: (context, index) {
        return Container(
          margin: const EdgeInsets.symmetric(vertical: 14),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colorMerino.withOpacity(0.9),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(0.95), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.08),
                blurRadius: 15,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SymphonySkeletonLoader(
                width: double.infinity,
                height: 240,
                borderRadius: 12,
              ),
              const SizedBox(height: 12),
              const SymphonySkeletonLoader(
                width: 180,
                height: 16,
                borderRadius: 4,
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: const [
                  SymphonySkeletonLoader(
                    width: 90,
                    height: 12,
                    borderRadius: 4,
                  ),
                  SymphonySkeletonLoader(
                    width: 70,
                    height: 12,
                    borderRadius: 4,
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AddMemoryDialog extends StatefulWidget {
  const _AddMemoryDialog();

  @override
  State<_AddMemoryDialog> createState() => _AddMemoryDialogState();
}

class _AddMemoryDialogState extends State<_AddMemoryDialog> {
  final FirebaseService _firebaseService = FirebaseService();

  final TextEditingController _captionController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();

  File? _selectedImage;
  bool _isUploading = false;
  List<Map<String, dynamic>> _connections = [];
  final List<String> _selectedParticipantIds = [];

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
      final conns = await _firebaseService.getConnections();
      if (mounted) setState(() => _connections = conns);
    } catch (_) {}
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (pickedFile != null) {
      setState(() => _selectedImage = File(pickedFile.path));
    }
  }

  Future<void> _saveMemory() async {
    if (_selectedImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select a photo')));
      return;
    }

    try {
      setState(() => _isUploading = true);

      await _firebaseService.createMemory(
        imageFile: _selectedImage!,
        caption: _captionController.text,
        location: _locationController.text,
        participantIds: _selectedParticipantIds,
      );

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Memory pinned to your wall!')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error saving memory: $e')));
        setState(() => _isUploading = false);
      }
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
            constraints: const BoxConstraints(maxWidth: 420),
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: colorMerino.withOpacity(0.85),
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
                        'Capture a Memory ✦',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: colorVeniceBlue),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: colorVeniceBlue),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: GestureDetector(
                      onTap: _pickImage,
                      child: Container(
                        height: 180,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.6),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: colorRockBlue.withOpacity(0.6), width: 1.5),
                        ),
                        child: _selectedImage != null
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(24),
                                child: Image.file(_selectedImage!, fit: BoxFit.cover),
                              )
                            : Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: colorRockBlue.withOpacity(0.25),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.add, size: 28, color: colorVeniceBlue),
                                  ),
                                  const SizedBox(height: 8),
                                  const Text('Add photo', style: TextStyle(color: colorVeniceBlue, fontSize: 13, fontWeight: FontWeight.w800)),
                                ],
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _captionController,
                    style: const TextStyle(color: colorVeniceBlue, fontWeight: FontWeight.w600),
                    decoration: InputDecoration(
                      hintText: 'Add a caption or story...',
                      hintStyle: TextStyle(color: colorVeniceBlue.withOpacity(0.5)),
                      filled: true,
                      fillColor: Colors.white.withOpacity(0.7),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide(color: colorRockBlue.withOpacity(0.5))),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide(color: colorRockBlue.withOpacity(0.5))),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: const BorderSide(color: colorVeniceBlue, width: 1.5)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _locationController,
                    style: const TextStyle(color: colorVeniceBlue, fontWeight: FontWeight.w600),
                    decoration: InputDecoration(
                      hintText: 'Location (optional)',
                      hintStyle: TextStyle(color: colorVeniceBlue.withOpacity(0.5)),
                      filled: true,
                      fillColor: Colors.white.withOpacity(0.7),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide(color: colorRockBlue.withOpacity(0.5))),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide(color: colorRockBlue.withOpacity(0.5))),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: const BorderSide(color: colorVeniceBlue, width: 1.5)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('Who should remember this?', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: colorVeniceBlue)),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 44,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: _connections.length,
                      itemBuilder: (context, index) {
                        final conn = _connections[index];
                        final peer = conn['peer'] ?? {};
                        final peerId = peer['id'] ?? conn['peer_id'] ?? conn['id'];
                        final peerName = peer['display_name'] ?? conn['full_name'] ?? 'User';
                        final isSelected = _selectedParticipantIds.contains(peerId);

                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            label: Text(peerName, style: TextStyle(color: isSelected ? colorMerino : colorVeniceBlue, fontWeight: FontWeight.w700)),
                            selected: isSelected,
                            selectedColor: colorVeniceBlue,
                            backgroundColor: Colors.white.withOpacity(0.7),
                            side: BorderSide(color: colorRockBlue.withOpacity(0.5)),
                            onSelected: (selected) {
                              setState(() {
                                if (selected) {
                                  _selectedParticipantIds.add(peerId);
                                } else {
                                  _selectedParticipantIds.remove(peerId);
                                }
                              });
                            },
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colorVeniceBlue,
                        foregroundColor: colorMerino,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        elevation: 0,
                      ),
                      onPressed: _isUploading ? null : _saveMemory,
                      child: _isUploading
                          ? const CircularProgressIndicator(color: colorMerino)
                          : const Text('Pin to Wall', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    ),
                  ),
                ],
              ),
            ),
          ),
         ) ,
      ),
    );
  }
}

class MemoryDetailScreen extends StatefulWidget {
  final Map<String, dynamic> memory;

  const MemoryDetailScreen({super.key, required this.memory});

  @override
  State<MemoryDetailScreen> createState() => _MemoryDetailScreenState();
}

class _MemoryDetailScreenState extends State<MemoryDetailScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  bool _isDeleting = false;

  static const Color colorMerino = Color(0xFFF5EEDD);
  static const Color colorRockBlue = Color(0xFF84B3CE);
  static const Color colorVeniceBlue = Color(0xFF16587B);

  Future<void> _deleteMemory() async {
    try {
      setState(() => _isDeleting = true);
      await _db.collection('memories').doc(widget.memory['id']).delete();
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Memory removed from wall')));
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isDeleting = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error deleting memory: $e')));
      }
    }
  }

  Widget _buildDetailImage(String mediaUrl) {
    if (mediaUrl.isEmpty) {
      return Container(
        height: 250,
        color: Colors.grey.shade200,
        child: const Center(child: Icon(Icons.broken_image)),
      );
    }

    final isNetwork = mediaUrl.startsWith('http://') || mediaUrl.startsWith('https://');

    if (isNetwork) {
      return Image.network(
        mediaUrl,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Container(
          height: 250,
          color: Colors.grey.shade200,
          child: const Center(child: Icon(Icons.broken_image)),
        ),
      );
    } else {
      return Image.file(
        File(mediaUrl),
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Container(
          height: 250,
          color: Colors.grey.shade200,
          child: const Center(child: Icon(Icons.broken_image)),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final memory = widget.memory;
    final currentUserId = _auth.currentUser?.uid;
    final isCreator = memory['created_by'] == currentUserId;

    DateTime? createdAt;
    final rawTime = memory['created_at'];
    if (rawTime is Timestamp) {
      createdAt = rawTime.toDate();
    } else {
      createdAt = DateTime.tryParse(rawTime?.toString() ?? '') ?? DateTime.now();
    }

    return Scaffold(
      backgroundColor: colorMerino,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: colorMerino),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (isCreator)
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              onPressed: _isDeleting ? null : _deleteMemory,
            ),
        ],
      ),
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
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: colorMerino.withOpacity(0.9),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: Colors.white.withOpacity(0.95), width: 1.5),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.15),
                          blurRadius: 25,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: _buildDetailImage(memory['media_url'] ?? ''),
                        ),
                        const SizedBox(height: 16),
                        if (memory['caption'] != null) ...[
                          Text(
                            '"${memory['caption']}"',
                            style: const TextStyle(fontSize: 18, fontStyle: FontStyle.italic, fontWeight: FontWeight.w700, color: colorVeniceBlue),
                          ),
                          const SizedBox(height: 12),
                        ],
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              DateFormat('MMMM d, yyyy').format(createdAt.toLocal()),
                              style: TextStyle(fontSize: 12, color: colorVeniceBlue.withOpacity(0.7), fontWeight: FontWeight.w600),
                            ),
                            if (memory['location'] != null)
                              Row(
                                children: [
                                  Icon(Icons.location_on_outlined, size: 14, color: colorVeniceBlue.withOpacity(0.7)),
                                  const SizedBox(width: 4),
                                  Text(memory['location'], style: TextStyle(fontSize: 12, color: colorVeniceBlue.withOpacity(0.7), fontWeight: FontWeight.w600)),
                                ],
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}