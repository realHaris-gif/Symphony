import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/firebase_service.dart';
import '../theme/symphony_typography.dart';
import '../widgets/symphony_bottom_nav.dart';
import 'chat_screen.dart';
import 'future_drops_vault_screen.dart';
import 'connections_screen.dart';
import 'shared_canvas_screen.dart';
import 'memories_screen.dart';
import 'profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  final _service = FirebaseService();
  Map<String, dynamic>? _myProfile;
  bool _loadingProfile = true;
  int _currentIndex = 0;
  List<Map<String, dynamic>> _connections = [];
  List<Map<String, dynamic>> _chats = [];
  bool _loadingConnections = true;
  bool _loadingChats = true;

  // Palette Constants
  static const Color colorMerino = Color(0xFFF5EEDD);
  static const Color colorRockBlue = Color(0xFF84B3CE);
  static const Color colorVeniceBlue = Color(0xFF16587B);

  @override
  void initState() {
    super.initState();
    _loadProfile();
    _loadConnections();
    _loadChats();
  }

  Future<void> _loadProfile() async {
    try {
      final profile = await _service.getCurrentProfile();
      if (mounted) {
        setState(() {
          _myProfile = profile;
          _loadingProfile = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading profile: $e');
      if (mounted) setState(() => _loadingProfile = false);
    }
  }

  Future<void> _loadConnections() async {
    try {
      final conns = await _service.getConnections();
      if (mounted) {
        setState(() {
          _connections = conns;
          _loadingConnections = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading connections: $e');
      if (mounted) setState(() => _loadingConnections = false);
    }
  }

  Future<void> _loadChats() async {
    try {
      await Future.delayed(const Duration(milliseconds: 800));
      if (mounted) {
        setState(() {
          _loadingChats = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading chats: $e');
      if (mounted) setState(() => _loadingChats = false);
    }
  }

  Widget _buildUserAvatar(String name, String? avatarAsset, {double size = 50}) {
    final isNetworkUrl = avatarAsset != null && (avatarAsset.startsWith('http://') || avatarAsset.startsWith('https://'));

    if (isNetworkUrl) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: colorVeniceBlue.withOpacity(0.3),
            width: 1.5,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(size / 2),
          child: Image.network(
            avatarAsset,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => _buildMinimalPlaceholder(name, size: size),
          ),
        ),
      );
    }

    if (avatarAsset != null && avatarAsset.isNotEmpty) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: colorVeniceBlue.withOpacity(0.3),
            width: 1.5,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(size / 2),
          child: Image.asset(
            avatarAsset,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => _buildMinimalPlaceholder(name, size: size),
          ),
        ),
      );
    }

    return _buildMinimalPlaceholder(name, size: size);
  }

  Widget _buildMinimalPlaceholder(String name, {double size = 42}) {
    String initials = '';
    if (name.isNotEmpty) {
      final parts = name.trim().split(' ');
      if (parts.length > 1) {
        initials = '${parts[0][0]}${parts[1][0]}'.toUpperCase();
      } else {
        initials = parts[0].substring(0, parts[0].length >= 2 ? 2 : 1).toUpperCase();
      }
    } else {
      initials = 'U';
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colorRockBlue.withOpacity(0.35),
        border: Border.all(
          color: colorVeniceBlue.withOpacity(0.3),
          width: 1.5,
        ),
      ),
      child: Center(
        child: Text(
          initials,
          style: TextStyle(
            fontSize: size * 0.35,
            fontWeight: FontWeight.w700,
            color: colorVeniceBlue,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final myName = _myProfile?['display_name'] ?? 'there';
    final myAvatar = _myProfile?['avatar_asset'];

    return Scaffold(
      extendBody: true,
      backgroundColor: colorMerino,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              colorMerino,
              colorRockBlue.withOpacity(0.15),
              colorMerino,
            ],
          ),
        ),
        child: Stack(
          children: [
            SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // --- TOP APP BAR HEADER ---
                  SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              GestureDetector(
                                onTap: () async {
                                  await Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => const ProfileScreen(),
                                    ),
                                  );
                                  _loadProfile();
                                },
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(25),
                                  child: BackdropFilter(
                                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                                    child: _buildUserAvatar(myName, myAvatar, size: 50),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Welcome back,',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: colorVeniceBlue.withOpacity(0.7),
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    myName,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      color: colorVeniceBlue,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: colorRockBlue.withOpacity(0.25),
                              shape: BoxShape.circle,
                              border: Border.all(color: colorRockBlue.withOpacity(0.5)),
                            ),
                            child: const Icon(
                              Icons.spa_outlined,
                              color: colorVeniceBlue,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // --- HERO BANNER CARD ---
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                        child: Container(
                          padding: const EdgeInsets.all(28),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                colorVeniceBlue,
                                colorVeniceBlue.withOpacity(0.85),
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: [
                              BoxShadow(
                                color: colorVeniceBlue.withOpacity(0.2),
                                blurRadius: 20,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: colorRockBlue.withOpacity(0.3),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text(
                                  '✦ SYMPHONY AMBIENT',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: colorMerino,
                                    letterSpacing: 1.0,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'Stay close,\neven from afar.',
                                style: TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800,
                                  color: colorMerino,
                                  height: 1.25,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'Your constellation is active and waiting for your notes.',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: colorMerino.withOpacity(0.8),
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 28),

                  // --- CONSTELLATION SECTION ---
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Your Constellation',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: colorVeniceBlue,
                          ),
                        ),
                        GestureDetector(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const ConnectionsScreen()),
                            );
                          },
                          child: Text(
                            'View all',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: colorVeniceBlue.withOpacity(0.7),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 105,
                    child: _loadingConnections
                        ? ListView.builder(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            itemCount: 4,
                            itemBuilder: (_, __) => Padding(
                              padding: const EdgeInsets.only(right: 16),
                              child: Column(
                                children: [
                                  Container(
                                    width: 70,
                                    height: 70,
                                    decoration: BoxDecoration(
                                      color: colorRockBlue.withOpacity(0.2),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Container(
                                    width: 50,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      color: colorRockBlue.withOpacity(0.2),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : _connections.isEmpty
                            ? Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 24),
                                child: Text(
                                  'No connections yet. Tap View all to add someone.',
                                  style: TextStyle(fontSize: 12, color: colorVeniceBlue.withOpacity(0.6)),
                                ),
                              )
                            : ListView.builder(
                                scrollDirection: Axis.horizontal,
                                padding: const EdgeInsets.symmetric(horizontal: 24),
                                itemCount: _connections.length,
                                itemBuilder: (context, index) {
                                  final conn = _connections[index];
                                  final peer = conn['peer'] ?? {};
                                  final name = peer['display_name'] ?? 'User';
                                  final state = peer['resonance_state'] ?? 'Available';

                                  return Padding(
                                    padding: const EdgeInsets.only(right: 16),
                                    child: GestureDetector(
                                      onTap: () {
                                        final chatId = conn['chat_id'];
                                        if (chatId != null && chatId is String) {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => ChatScreen(
                                                chatId: chatId,
                                                peerName: name,
                                                peerAvatarAsset: peer['avatar_asset'],
                                                peerResonanceState: state,
                                              ),
                                            ),
                                          );
                                        }
                                      },
                                      child: Column(
                                        children: [
                                          Stack(
                                            alignment: Alignment.bottomRight,
                                            children: [
                                              Container(
                                                padding: const EdgeInsets.all(3),
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  border: Border.all(color: colorRockBlue, width: 2),
                                                ),
                                                child: ClipRRect(
                                                  borderRadius: BorderRadius.circular(35),
                                                  child: BackdropFilter(
                                                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                                                    child: _buildUserAvatar(name, peer['avatar_asset'], size: 64),
                                                  ),
                                                ),
                                              ),
                                              Container(
                                                width: 16,
                                                height: 16,
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color: _getResonanceColor(state),
                                                  border: Border.all(
                                                    color: colorMerino,
                                                    width: 2,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          SizedBox(
                                            width: 70,
                                            child: Text(
                                              name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color: colorVeniceBlue,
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

                  const SizedBox(height: 24),

                  // --- RECENT CONVERSATIONS SECTION ---
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: const Text(
                      'Recent Conversations',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: colorVeniceBlue,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                            color: colorRockBlue.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: colorRockBlue.withOpacity(0.5),
                              width: 1,
                            ),
                          ),
                          child: _loadingChats
                              ? Column(
                                  children: List.generate(
                                    2,
                                    (index) => Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 12),
                                      child: Row(
                                        children: [
                                          Container(width: 48, height: 48, decoration: BoxDecoration(color: colorRockBlue.withOpacity(0.3), shape: BoxShape.circle)),
                                          const SizedBox(width: 14),
                                          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                            Container(width: 120, height: 10, color: colorRockBlue.withOpacity(0.3)),
                                            const SizedBox(height: 6),
                                            Container(width: 180, height: 8, color: colorRockBlue.withOpacity(0.3)),
                                          ]),
                                        ],
                                      ),
                                    ),
                                  ),
                                )
                              : _connections.isEmpty
                                  ? Padding(
                                      padding: const EdgeInsets.all(20),
                                      child: Center(
                                        child: Text(
                                          'Start a conversation with someone in your constellation.',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(fontSize: 13, color: colorVeniceBlue.withOpacity(0.7)),
                                        ),
                                      ),
                                    )
                                  : Column(
                                      children: _connections.asMap().entries.map((entry) {
                                        final conn = entry.value;
                                        final peer = conn['peer'] ?? {};
                                        final name = peer['display_name'] ?? 'User';

                                        return GestureDetector(
                                          onTap: () {
                                            final chatId = conn['chat_id'];
                                            if (chatId != null && chatId is String) {
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (_) => ChatScreen(
                                                    chatId: chatId,
                                                    peerName: name,
                                                    peerAvatarAsset: peer['avatar_asset'],
                                                    peerResonanceState: peer['resonance_state'] ?? 'Available',
                                                  ),
                                                ),
                                              );
                                            }
                                          },
                                          child: Column(
                                            children: [
                                              Padding(
                                                padding: const EdgeInsets.symmetric(vertical: 12),
                                                child: Row(
                                                  children: [
                                                    _buildUserAvatar(name, peer['avatar_asset'], size: 48),
                                                    const SizedBox(width: 14),
                                                    Expanded(
                                                      child: Column(
                                                        crossAxisAlignment: CrossAxisAlignment.start,
                                                        children: [
                                                          Text(
                                                            name,
                                                            style: const TextStyle(
                                                              fontSize: 14,
                                                              fontWeight: FontWeight.w700,
                                                              color: colorVeniceBlue,
                                                            ),
                                                          ),
                                                          const SizedBox(height: 3),
                                                          Text(
                                                            'Tap to open chat session...',
                                                            maxLines: 1,
                                                            overflow: TextOverflow.ellipsis,
                                                            style: TextStyle(
                                                              fontSize: 12,
                                                              color: colorVeniceBlue.withOpacity(0.6),
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                    Icon(
                                                      Icons.chevron_right_rounded,
                                                      color: colorVeniceBlue.withOpacity(0.5),
                                                      size: 20,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              if (entry.key < _connections.length - 1)
                                                Divider(
                                                  color: colorVeniceBlue.withOpacity(0.1),
                                                  height: 1,
                                                ),
                                            ],
                                          ),
                                        );
                                      }).toList(),
                                    ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // --- BENTO GRID: FUTUREDROPS & CANVAS ---
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Row(
                      children: [
                        // FutureDrops Card
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => const FutureDropsVaultScreen()),
                              );
                            },
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(20),
                              child: BackdropFilter(
                                filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                                child: Container(
                                  padding: const EdgeInsets.all(20),
                                  decoration: BoxDecoration(
                                    color: colorRockBlue.withOpacity(0.25),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: colorRockBlue.withOpacity(0.6), width: 1),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: const [
                                          Text(
                                            'FutureDrops',
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w800,
                                              color: colorVeniceBlue,
                                            ),
                                          ),
                                          Icon(Icons.lock_clock_outlined, color: colorVeniceBlue, size: 16),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      const Text(
                                        '2 locked',
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: colorVeniceBlue,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Opens tomorrow',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: colorVeniceBlue.withOpacity(0.6),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        // Canvas Card
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              if (_connections.isNotEmpty) {
                                final chatId = _connections.first['chat_id'];
                                final peerName = _connections.first['peer']?['display_name'] ?? 'Canvas';
                                if (chatId != null && chatId is String) {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => SharedCanvasScreen(chatId: chatId, peerName: peerName),
                                    ),
                                  );
                                }
                              }
                            },
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(20),
                              child: BackdropFilter(
                                filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                                child: Container(
                                  padding: const EdgeInsets.all(20),
                                  decoration: BoxDecoration(
                                    color: colorVeniceBlue.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: colorVeniceBlue.withOpacity(0.3), width: 1),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: const [
                                          Text(
                                            'OUR CANVAS',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color: colorVeniceBlue,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                          Text('✦', style: TextStyle(color: colorVeniceBlue, fontSize: 14)),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      const Text(
                                        'Shared space',
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: colorVeniceBlue,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '3 notes updated',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: colorVeniceBlue.withOpacity(0.6),
                                        ),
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
                  ),

                  const SizedBox(height: 120),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SymphonyBottomNav(
        currentIndex: _currentIndex,
        onItemSelected: (index) async {
          setState(() => _currentIndex = index);
          if (index == 0) {
            // Already home
          } else if (index == 1) {
            await Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => const ConnectionsScreen()),
            );
          } else if (index == 2) {
            if (_connections.isNotEmpty) {
              final chatId = _connections.first['chat_id'];
              final peerName = _connections.first['peer']?['display_name'] ?? 'Canvas';
              if (chatId != null && chatId is String) {
                await Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SharedCanvasScreen(chatId: chatId, peerName: peerName),
                  ),
                );
              }
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('No active connection chat available for Canvas.')),
              );
            }
          } else if (index == 3) {
            await Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => const MemoriesScreen()),
            );
          } else if (index == 4) {
            await Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => const ProfileScreen()),
            );
            _loadProfile();
          }
        },
      ),
    );
  }

  Color _getResonanceColor(String state) {
    switch (state.toLowerCase()) {
      case 'available':
        return colorVeniceBlue;
      case 'deep focus':
        return colorRockBlue;
      case 'studying':
        return colorVeniceBlue;
      case 'working':
        return colorRockBlue;
      case 'walking':
        return colorVeniceBlue;
      case 'busy':
        return Colors.orangeAccent;
      case 'winding down':
        return colorRockBlue;
      case 'sleeping':
        return colorRockBlue;
      default:
        return colorVeniceBlue;
    }
  }
}