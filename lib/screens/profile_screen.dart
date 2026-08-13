import 'dart:async';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import '../services/firebase_service.dart';
import '../theme/symphony_typography.dart';
import '../widgets/symphony_bottom_nav.dart';
import 'home_screen.dart';
import 'connections_screen.dart';
import 'shared_canvas_screen.dart';
import 'memories_screen.dart';
import 'dart:math';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with TickerProviderStateMixin {
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;
  final _service = FirebaseService();

  Map<String, dynamic>? _userProfile;
  int _connectionsCount = 0;
  bool _isLoading = true;
  bool _isUploadingAvatar = false;
  String? _errorMessage;
  String _selectedResonance = 'Cycling';

  // Debounce timer to update database only when the user finishes scrolling fast
  Timer? _resonanceDebounceTimer;

  static const Color colorMerino = Color(0xFFF5EEDD);
  static const Color colorRockBlue = Color(0xFF84B3CE);
  static const Color colorVeniceBlue = Color(0xFF16587B);

  late AnimationController _flipController;
  late Animation<double> _flipAnimation;
  bool _isFront = true;

  bool _showCopiedCard = false;
  Timer? _copiedCardTimer;

  late FixedExtentScrollController _resonanceController;
  late AnimationController _contentFadeController;

  final List<Map<String, dynamic>> _resonanceStates = [
    {'name': 'Sleep', 'icon': Icons.nights_stay},
    {'name': 'Skipping', 'icon': Icons.directions_run},
    {'name': 'Power Training', 'icon': Icons.fitness_center},
    {'name': 'Cycling', 'icon': Icons.directions_bike},
    {'name': 'Swimming', 'icon': Icons.pool},
    {'name': 'Tennis', 'icon': Icons.sports_tennis},
    {'name': 'Basketball', 'icon': Icons.sports_basketball},
    {'name': 'Available', 'icon': Icons.sentiment_satisfied},
    {'name': 'Deep Focus', 'icon': Icons.psychology},
    {'name': 'Studying', 'icon': Icons.school},
    {'name': 'Working', 'icon': Icons.work},
    {'name': 'Walking', 'icon': Icons.directions_walk},
    {'name': 'Busy', 'icon': Icons.schedule},
    {'name': 'Winding Down', 'icon': Icons.self_improvement},
  ];

  @override
  void initState() {
    super.initState();
    _flipController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _flipAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _flipController, curve: Curves.easeInOut),
    );

    _contentFadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    int initialIndex = _resonanceStates.indexWhere((r) => r['name'] == _selectedResonance);
    if (initialIndex == -1) initialIndex = 3;
    _resonanceController = FixedExtentScrollController(initialItem: initialIndex);

    _loadUserProfile();
  }

  @override
  void dispose() {
    _flipController.dispose();
    _contentFadeController.dispose();
    _resonanceController.dispose();
    _copiedCardTimer?.cancel();
    _resonanceDebounceTimer?.cancel();
    super.dispose();
  }

  void _toggleCard() {
    HapticFeedback.mediumImpact();
    if (_isFront) {
      _flipController.forward();
    } else {
      _flipController.reverse();
    }
    setState(() {
      _isFront = !_isFront;
    });
  }

  Future<void> _loadUserProfile() async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) {
        throw Exception('No authenticated user');
      }

      final doc = await _db.collection('users').doc(currentUser.uid).get();
      if (!doc.exists) {
        throw Exception('User profile not found');
      }

      final data = doc.data() as Map<String, dynamic>;
      
      int connCount = 0;
      try {
        final conns = await _service.getConnections();
        connCount = conns.length;
      } catch (_) {}

      final resonance = data['resonance_state'] ?? 'Cycling';
      
      int resIndex = _resonanceStates.indexWhere((r) => r['name'].toString().toLowerCase() == resonance.toString().toLowerCase());
      if (resIndex == -1) resIndex = 3;

      if (_resonanceController.hasClients) {
        _resonanceController.jumpToItem(resIndex);
      } else {
        _resonanceController.dispose();
        _resonanceController = FixedExtentScrollController(initialItem: resIndex);
      }

      if (mounted) {
        setState(() {
          _userProfile = data;
          _connectionsCount = connCount;
          _selectedResonance = _resonanceStates[resIndex]['name'];
          _isLoading = false;
        });
        _contentFadeController.forward();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Failed to load profile: $e';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _updateResonanceState(String newState) async {
    try {
      HapticFeedback.lightImpact();
      final currentUser = _auth.currentUser;
      if (currentUser == null) return;

      await _db.collection('users').doc(currentUser.uid).update({
        'resonance_state': newState,
        'resonance_updated_at': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        setState(() {
          _selectedResonance = newState;
        });
      }
    } catch (e) {
      debugPrint('Error updating resonance: $e');
    }
  }

  // Pick image and save locally to device cache instead of Firebase Storage
  Future<void> _pickAndUploadAvatar() async {
    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
      if (pickedFile == null) return;

      setState(() => _isUploadingAvatar = true);
      HapticFeedback.mediumImpact();

      final currentUser = _auth.currentUser;
      if (currentUser == null) throw Exception('No authenticated user');

      final file = File(pickedFile.path);
      final directory = await getApplicationDocumentsDirectory();
      final fileName = 'avatar_${currentUser.uid}_${DateTime.now().millisecondsSinceEpoch}.${pickedFile.path.split('.').last}';
      final savedFile = await file.copy('${directory.path}/$fileName');
      final localPath = savedFile.path;

      await _db.collection('users').doc(currentUser.uid).update({
        'avatar_asset': localPath,
      });

      if (mounted) {
        setState(() {
          if (_userProfile != null) {
            _userProfile!['avatar_asset'] = localPath;
          }
          _isUploadingAvatar = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile picture updated successfully! ✦'),
            backgroundColor: colorVeniceBlue,
          ),
        );
      }
    } catch (e) {
      debugPrint('Error updating avatar: $e');
      if (mounted) {
        setState(() => _isUploadingAvatar = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update profile picture: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Widget _buildAvatarWidget(String? assetPath, {double size = 90}) {
    if (assetPath == null || assetPath.isEmpty) {
      return GestureDetector(
        onTap: _isUploadingAvatar ? null : _pickAndUploadAvatar,
        child: SizedBox(
          width: size,
          height: size,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(size / 4),
            child: Container(
              color: colorVeniceBlue.withOpacity(0.15),
              child: Icon(Icons.person, color: colorVeniceBlue, size: size * 0.6),
            ),
          ),
        ),
      );
    }

    final isNetworkUrl = assetPath.startsWith('http://') || assetPath.startsWith('https://');
    final isLocalFile = !isNetworkUrl && !assetPath.startsWith('assets/');

    return GestureDetector(
      onTap: _isUploadingAvatar ? null : _pickAndUploadAvatar,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: size,
            height: size,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(size / 4),
              child: _isUploadingAvatar
                  ? Container(
                      color: colorVeniceBlue.withOpacity(0.15),
                      child: const Center(
                        child: SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2.5, color: colorVeniceBlue),
                        ),
                      ),
                    )
                  : isNetworkUrl
                      ? Image.network(
                          assetPath,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => Icon(Icons.person, color: colorVeniceBlue, size: size * 0.6),
                        )
                      : isLocalFile
                          ? Image.file(
                              File(assetPath),
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) => Icon(Icons.person, color: colorVeniceBlue, size: size * 0.6),
                            )
                          : Image.asset(
                              assetPath,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) => Icon(Icons.person, color: colorVeniceBlue, size: size * 0.6),
                            ),
            ),
          ),
          Positioned(
            bottom: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colorVeniceBlue,
                border: Border.all(color: colorMerino, width: 2),
              ),
              child: const Icon(Icons.camera_alt, size: 12, color: colorMerino),
            ),
          ),
        ],
      ),
    );
  }

  void _triggerCopiedPopup(String text) {
    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.lightImpact();
    setState(() {
      _showCopiedCard = true;
    });
    _copiedCardTimer?.cancel();
    _copiedCardTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() {
          _showCopiedCard = false;
        });
      }
    });
  }

  Future<void> _handleLogout() async {
    try {
      await _auth.signOut();
      if (mounted) {
        Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
      }
    } catch (e) {
      debugPrint('Error signing out: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      extendBody: true,
      backgroundColor: colorMerino,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: colorMerino),
          onPressed: () {
            // Fixed: Safely fallback to HomeScreen if there's no route to pop to prevent black screen
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const HomeScreen()),
              );
            }
          },
        ),
        actions: [
          TextButton.icon(
            onPressed: _pickAndUploadAvatar,
            icon: const Icon(Icons.edit_outlined, size: 16, color: colorMerino),
            label: const Text(
              'Edit',
              style: TextStyle(color: colorMerino, fontSize: 12, fontWeight: FontWeight.w700),
            ),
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
            child: _isLoading
                ? _buildProfileSkeleton()
                : _errorMessage != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Text(
                            _errorMessage!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.redAccent, fontSize: 14, fontWeight: FontWeight.w700),
                          ),
                        ),
                      )
                    : FadeTransition(
                        opacity: _contentFadeController,
                        child: CustomScrollView(
                          physics: const BouncingScrollPhysics(
                            parent: AlwaysScrollableScrollPhysics(),
                          ),
                          slivers: [
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: const EdgeInsets.only(top: 20, left: 16, right: 16),
                                child: _buildAnimatedCard(),
                              ),
                            ),
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 28),
                                child: _buildResonanceSection(),
                              ),
                            ),
                            SliverToBoxAdapter(
                              child: SizedBox(
                                height: 100 + MediaQuery.of(context).viewPadding.bottom,
                              ),
                            ),
                          ],
                        ),
                      ),
          ),
        ],
      ),
      bottomNavigationBar: SymphonyBottomNav(
        currentIndex: 4,
        onItemSelected: (index) {
          if (index == 0) {
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const HomeScreen()));
          } else if (index == 1) {
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const ConnectionsScreen()));
          } else if (index == 2) {
            _service.getConnections().then((conns) {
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
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MemoriesScreen()));
          } else if (index == 4) {
            // Already Profile
          }
        },
      ),
    );
  }

  // Custom Tailored Skeleton Loader for Profile Screen
  Widget _buildProfileSkeleton() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 25, sigmaY: 25),
              child: Container(
                height: 380,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: colorMerino.withOpacity(0.9),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: Colors.white.withOpacity(0.95), width: 1.5),
                ),
                child: Column(
                  children: [
                    Container(
                      width: 90,
                      height: 90,
                      decoration: BoxDecoration(
                        color: colorVeniceBlue.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(22.5),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      width: 140,
                      height: 22,
                      decoration: BoxDecoration(
                        color: colorVeniceBlue.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: 90,
                      height: 14,
                      decoration: BoxDecoration(
                        color: colorVeniceBlue.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: List.generate(3, (index) => Column(
                        children: [
                          Container(
                            width: 50,
                            height: 16,
                            decoration: BoxDecoration(
                              color: colorVeniceBlue.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            width: 60,
                            height: 10,
                            decoration: BoxDecoration(
                              color: colorVeniceBlue.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ],
                      )),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 36),
          Container(
            width: 130,
            height: 18,
            decoration: BoxDecoration(
              color: colorMerino.withOpacity(0.4),
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            width: 180,
            height: 12,
            decoration: BoxDecoration(
              color: colorMerino.withOpacity(0.3),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(height: 24),
          Expanded(
            child: ListView.builder(
              itemCount: 4,
              physics: const NeverScrollableScrollPhysics(),
              itemBuilder: (context, index) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      width: 110 - (index * 10).toDouble(),
                      height: 14,
                      decoration: BoxDecoration(
                        color: colorMerino.withOpacity(0.3 - (index * 0.05)),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colorMerino.withOpacity(0.25),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnimatedCard() {
    return GestureDetector(
      onTap: _toggleCard,
      child: AnimatedBuilder(
        animation: _flipAnimation,
        builder: (context, child) {
          final angle = _flipAnimation.value * pi;
          final isBack = angle > pi / 2;

          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.001)
              ..rotateY(angle),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.12),
                    blurRadius: 24,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: isBack
                  ? Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()..rotateY(pi),
                      child: _buildCardBack(),
                    )
                  : _buildCardFront(),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCardFront() {
    final profileMap = _userProfile ?? {};
    final displayName = profileMap['display_name']?.toString() ?? 'Olivia Rhye';
    final handle = '@${displayName.toLowerCase().replaceAll(' ', '')}';
    final avatarAsset = profileMap['avatar_asset']?.toString().isNotEmpty == true
        ? profileMap['avatar_asset'].toString()
        : 'assets/male_1.png';

    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 25, sigmaY: 25),
        child: Container(
          height: 380,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: colorMerino.withOpacity(0.9),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Colors.white.withOpacity(0.95), width: 1.5),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildAvatarWidget(avatarAsset, size: 90),
              const SizedBox(height: 16),
              Text(
                displayName,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: colorVeniceBlue,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                handle,
                style: TextStyle(
                  fontSize: 13,
                  color: colorVeniceBlue.withOpacity(0.7),
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildStatItem(Icons.link, '$_connectionsCount', 'Connections'),
                  _buildStatItem(Icons.check_circle, '12', 'Verified'),
                  _buildStatItem(Icons.star, '8.5', 'Rating'),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCardBack() {
    final profileMap = _userProfile ?? {};
    final symphonyId = profileMap['symphony_id']?.toString() ?? 'sym://oliviar_';

    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 25, sigmaY: 25),
        child: Container(
          height: 380,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: colorMerino.withOpacity(0.9),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Colors.white.withOpacity(0.95), width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'QR Code',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: colorVeniceBlue.withOpacity(0.8),
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Center(
                    child: SizedBox(
                      height: 130,
                      child: AspectRatio(
                        aspectRatio: 1.0,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: colorRockBlue.withOpacity(0.5),
                              width: 1,
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: CustomPaint(
                              painter: _SymphonyQRPainter(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Symphony ID',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: colorVeniceBlue.withOpacity(0.8),
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  GestureDetector(
                    onTap: () => _triggerCopiedPopup(symphonyId),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.7),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: colorRockBlue.withOpacity(0.5),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              symphonyId,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: colorVeniceBlue,
                                fontFamily: 'Courier',
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            _showCopiedCard ? Icons.check : Icons.copy,
                            size: 15,
                            color: colorVeniceBlue,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _handleLogout,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: colorVeniceBlue,
                    elevation: 0,
                    side: BorderSide(color: colorRockBlue.withOpacity(0.5)),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text(
                    'Logout',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResonanceSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Resonance State',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: colorMerino,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Rotate to select your current state',
          style: TextStyle(
            fontSize: 13,
            color: colorMerino.withOpacity(0.8),
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 20),
        SizedBox(
          height: 280,
          child: Stack(
            alignment: Alignment.center,
            children: [
              ListWheelScrollView.useDelegate(
                controller: _resonanceController,
                itemExtent: 56,
                perspective: 0.003,
                diameterRatio: 1.4,
                physics: const FixedExtentScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                onSelectedItemChanged: _onResonanceChanged,
                childDelegate: ListWheelChildBuilderDelegate(
                  childCount: _resonanceStates.length,
                  builder: (context, index) {
                    final state = _resonanceStates[index];
                    final isSelected = state['name'] == _selectedResonance;

                    return AnimatedOpacity(
                      opacity: isSelected ? 1.0 : 0.5,
                      duration: const Duration(milliseconds: 150),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: AnimatedDefaultTextStyle(
                                duration: const Duration(milliseconds: 150),
                                style: TextStyle(
                                  fontSize: isSelected ? 16 : 14,
                                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                                  color: isSelected
                                      ? colorMerino
                                      : colorMerino.withOpacity(0.6),
                                  letterSpacing: -0.3,
                                ),
                                child: Text(state['name']),
                              ),
                            ),
                            AnimatedScale(
                              duration: const Duration(milliseconds: 150),
                              scale: isSelected ? 1.15 : 0.9,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 150),
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: isSelected
                                      ? colorMerino
                                      : colorMerino.withOpacity(0.2),
                                  border: Border.all(
                                    color: isSelected
                                        ? Colors.white
                                        : colorRockBlue.withOpacity(0.5),
                                    width: isSelected ? 2 : 1.2,
                                  ),
                                  boxShadow: isSelected
                                      ? [
                                          BoxShadow(
                                            color: Colors.black.withOpacity(0.15),
                                            blurRadius: 14,
                                            offset: const Offset(0, 6),
                                          ),
                                        ]
                                      : [],
                                ),
                                child: Center(
                                  child: Icon(
                                    state['icon'],
                                    size: 20,
                                    color: isSelected
                                        ? colorVeniceBlue
                                        : colorMerino.withOpacity(0.7),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                child: Center(
                  child: CustomPaint(
                    size: const Size(20, 280),
                    painter: _ResonanceIndicatorPainter(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _onResonanceChanged(int index) {
    final newState = _resonanceStates[index]['name'];
    setState(() {
      _selectedResonance = newState;
    });
    HapticFeedback.selectionClick();

    _resonanceDebounceTimer?.cancel();
    _resonanceDebounceTimer = Timer(const Duration(milliseconds: 400), () {
      _updateResonanceStateInDB(newState);
    });
  }

  Future<void> _updateResonanceStateInDB(String newState) async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) return;

      await _db.collection('users').doc(currentUser.uid).update({
        'resonance_state': newState,
        'resonance_updated_at': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Error updating resonance: $e');
    }
  }

  Widget _buildStatItem(IconData icon, String value, String label) {
    return Column(
      children: [
        Row(
          children: [
            Icon(icon, size: 14, color: colorVeniceBlue),
            const SizedBox(width: 4),
            Text(
              value,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: colorVeniceBlue,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: colorVeniceBlue.withOpacity(0.7),
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _ResonanceIndicatorPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFF5EEDD).withOpacity(0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    final path = Path();
    path.moveTo(size.width * 0.2, 0);
    path.quadraticBezierTo(size.width * 0.8, size.height / 2, size.width * 0.2, size.height);
    canvas.drawPath(path, paint);

    final dotPaint = Paint()
      ..color = const Color(0xFFF5EEDD)
      ..style = PaintingStyle.fill;

    final centerPoint = Offset(size.width * 0.5, size.height / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: centerPoint, width: 14, height: 7),
        const Radius.circular(3.5),
      ),
      dotPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _SymphonyQRPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width, size.height));

    final paint = Paint()
      ..color = const Color(0xFF16587B)
      ..style = PaintingStyle.fill;

    final rockBluePaint = Paint()
      ..color = const Color(0xFF84B3CE)
      ..style = PaintingStyle.fill;

    final cell = size.width / 7;

    _drawFinderPattern(canvas, 0, 0, cell, paint);
    _drawFinderPattern(canvas, size.width - 2 * cell, 0, cell, paint);
    _drawFinderPattern(canvas, 0, size.height - 2 * cell, cell, paint);

    final random = Random(42);
    for (int i = 0; i < 7; i++) {
      for (int j = 0; j < 7; j++) {
        if ((i < 2 && j < 2) || (i > 4 && j < 2) || (i < 2 && j > 4)) continue;
        if (random.nextBool()) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(i * cell + cell * 0.15, j * cell + cell * 0.15, cell * 0.7, cell * 0.7),
              const Radius.circular(2),
            ),
            random.nextInt(3) == 0 ? rockBluePaint : paint,
          );
        }
      }
    }

    final center = Offset(size.width / 2, size.height / 2);
    _drawMiniStar(canvas, center.dx, center.dy, 8, rockBluePaint);
  }

  void _drawFinderPattern(Canvas canvas, double x, double y, double cell, Paint paint) {
    final outerRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(x, y, cell * 2, cell * 2),
      const Radius.circular(4),
    );
    canvas.drawRRect(outerRect, paint);

    final innerRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(x + cell * 0.4, y + cell * 0.4, cell * 1.2, cell * 1.2),
      const Radius.circular(2),
    );
    final whitePaint = Paint()..color = const Color(0xFFF5EEDD);
    canvas.drawRRect(innerRect, whitePaint);

    final centerRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(x + cell * 0.7, y + cell * 0.7, cell * 0.6, cell * 0.6),
      const Radius.circular(1),
    );
    canvas.drawRRect(centerRect, paint);
  }

  void _drawMiniStar(Canvas canvas, double x, double y, double size, Paint paint) {
    final path = Path();
    const points = 4;
    const angle = 2 * pi / (points * 2);

    for (int i = 0; i < points * 2; i++) {
      final radius = i.isEven ? size : size / 2.5;
      final currentAngle = angle * i - pi / 2;
      final px = x + radius * cos(currentAngle);
      final py = y + radius * sin(currentAngle);

      if (i == 0) {
        path.moveTo(px, py); 
      } else {
        path.lineTo(px, py);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}