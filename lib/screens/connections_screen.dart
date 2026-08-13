import 'dart:async';
import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/firebase_service.dart';
import '../widgets/skeleton_loading.dart';
import '../widgets/symphony_bottom_nav.dart';
import '../theme/symphony_typography.dart';
import 'chat_screen.dart';
import 'home_screen.dart';
import 'shared_canvas_screen.dart';
import 'future_drops_vault_screen.dart';
import 'memories_screen.dart';
import 'profile_screen.dart';

class ConnectionsScreen extends StatefulWidget {
  const ConnectionsScreen({super.key});

  @override
  State<ConnectionsScreen> createState() => _ConnectionsScreenState();
}

class _ConnectionsScreenState extends State<ConnectionsScreen> {
  final _service = FirebaseService();
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedCategory = 'All';

  List<Map<String, dynamic>> _connections = [];
  bool _isLoading = true;

  static const Color colorMerino = Color(0xFFF5EEDD);
  static const Color colorRockBlue = Color(0xFF84B3CE);
  static const Color colorVeniceBlue = Color(0xFF16587B);

  String get _connectionsCacheKey => 'cached_connections_screen_${_service.currentUser?.uid}';

  @override
  void initState() {
    super.initState();
    _loadCachedConnections();
    _fetchFreshConnections();
  }

  // 1. Instantly load local cache for stale-while-revalidate behavior
  Future<void> _loadCachedConnections() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedString = prefs.getString(_connectionsCacheKey);
      if (cachedString != null) {
        final decoded = jsonDecode(cachedString) as List;
        final localConnections = decoded.map((e) => Map<String, dynamic>.from(e)).toList();
        
        if (mounted && _connections.isEmpty) {
          setState(() {
            _connections = localConnections;
            _isLoading = false; // Show cached content instantly!
          });
        }
      }
    } catch (e) {
      debugPrint('Error loading connections cache: $e');
    }
  }

  // 2. Fetch fresh network data, cache it, and update UI seamlessly
  Future<void> _fetchFreshConnections() async {
    try {
      final freshConnections = await _service.getConnections();
      
      // Save locally
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_connectionsCacheKey, jsonEncode(freshConnections));

      if (mounted) {
        setState(() {
          _connections = freshConnections;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error fetching fresh connections: $e');
      if (mounted && _connections.isEmpty) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // Dialog to send connection request via Symphony ID
  void _showAddConnectionDialog() {
    final TextEditingController symphonyIdController = TextEditingController();
    bool isSubmitting = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog(
          backgroundColor: Colors.transparent,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: colorMerino.withOpacity(0.95),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.2),
                      blurRadius: 30,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: colorVeniceBlue.withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.person_add_alt_1_outlined, color: colorVeniceBlue, size: 22),
                        ),
                        const SizedBox(width: 12),
                        const Text(
                          'Add Connection',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: colorVeniceBlue,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Enter your friend\'s Symphony ID (e.g., SY-123456) to send a connection request.',
                      style: TextStyle(
                        fontSize: 13,
                        color: colorVeniceBlue.withOpacity(0.8),
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: symphonyIdController,
                      style: const TextStyle(color: colorVeniceBlue, fontWeight: FontWeight.w600),
                      decoration: InputDecoration(
                        hintText: 'SY-XXXXXX',
                        hintStyle: TextStyle(color: colorVeniceBlue.withOpacity(0.4)),
                        filled: true,
                        fillColor: Colors.white.withOpacity(0.8),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: colorRockBlue.withOpacity(0.5))),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: colorRockBlue.withOpacity(0.5))),
                        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: colorVeniceBlue, width: 1.5)),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: Text('Cancel', style: TextStyle(color: colorVeniceBlue.withOpacity(0.7), fontWeight: FontWeight.w700)),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: colorVeniceBlue,
                              foregroundColor: colorMerino,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              elevation: 0,
                            ),
                            onPressed: isSubmitting ? null : () async {
                              final idText = symphonyIdController.text.trim();
                              if (idText.isEmpty) return;

                              setDialogState(() => isSubmitting = true);
                              try {
                                await _service.sendConnectionRequest(idText);
                                if (mounted) {
                                  Navigator.pop(context);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Connection request sent successfully! ✦')),
                                  );
                                }
                              } catch (e) {
                                setDialogState(() => isSubmitting = false);
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Error: ${e.toString().replaceAll('Exception: ', '')}'), backgroundColor: Colors.redAccent),
                                  );
                                }
                              }
                            },
                            child: isSubmitting
                                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: colorMerino, strokeWidth: 2))
                                : const Text('Connect', style: TextStyle(fontWeight: FontWeight.w800)),
                          ),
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
    );
  }

  Widget _buildPeerAvatar(String name, String? avatarAsset, {double size = 52}) {
    final isNetworkUrl = avatarAsset != null && (avatarAsset.startsWith('http://') || avatarAsset.startsWith('https://'));

    if (isNetworkUrl) {
      return SizedBox(
        width: size,
        height: size,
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
      return SizedBox(
        width: size,
        height: size,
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

  Widget _buildMinimalPlaceholder(String name, {double size = 52}) {
    String initials = '';
    if (name.isNotEmpty) {
      final parts = name.trim().split(' ');
      if (parts.length > 1) {
        initials = '${parts[0][0]} ${parts[1][0]}'.toUpperCase();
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
      ),
      child: Center(
        child: Text(
          initials,
          style: TextStyle(
            fontSize: size * 0.35,
            fontWeight: FontWeight.w800,
            color: colorMerino,
          ),
        ),
      ),
    );
  }

  Color _getResonanceColor(String state) {
    switch (state.toLowerCase()) {
      case 'available':
        return colorVeniceBlue;
      case 'deep focus':
        return colorRockBlue;
      case 'creative flow':
        return colorVeniceBlue;
      case 'wind down':
      case 'winding down':
        return colorRockBlue;
      case 'open heart':
        return colorVeniceBlue;
      case 'working':
        return colorRockBlue;
      default:
        return colorVeniceBlue;
    }
  }

  // Harmonic Sync Banner to highlight connections sharing the same resonance state
  Widget _buildHarmonicSyncBanner() {
    final currentUserProfile = _service.currentUser;
    if (currentUserProfile == null || _connections.isEmpty) return const SizedBox.shrink();

    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _service.getHarmonicMatches(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.isEmpty) return const SizedBox.shrink();

        final matches = snapshot.data!;
        final matchNames = matches.map((m) => m['peer']['display_name'] ?? 'Someone').join(', ');

        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      colorRockBlue.withOpacity(0.4),
                      colorVeniceBlue.withOpacity(0.3),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white.withOpacity(0.9), width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: colorRockBlue.withOpacity(0.2),
                      blurRadius: 15,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withOpacity(0.7),
                      ),
                      child: const Text('✦', style: TextStyle(fontSize: 16, color: colorVeniceBlue)),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Harmonic Sync Active',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: colorMerino,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'You and $matchNames are in the same zone right now.',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: colorMerino.withOpacity(0.85),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalCount = _connections.length;

    final filteredConnections = _connections.where((conn) {
      final peer = conn['peer'] ?? {};
      final name = (peer['display_name'] ?? '').toString().toLowerCase();
      return name.contains(_searchQuery);
    }).toList();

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
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: colorMerino.withOpacity(0.8),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.white.withOpacity(0.9), width: 1),
                              ),
                              child: const Icon(Icons.arrow_back_ios_new, color: colorVeniceBlue, size: 16),
                            ),
                          ),
                        ),
                      ),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: colorMerino.withOpacity(0.8),
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(color: Colors.white.withOpacity(0.9), width: 1),
                            ),
                            child: IconButton(
                              icon: const Icon(Icons.person_add_alt_1_outlined, color: colorVeniceBlue, size: 18),
                              onPressed: _showAddConnectionDialog, // Fixed: Wired up add button to open modal dialog
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    children: [
                      const Text(
                        'My Connections',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: colorMerino,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text('✦', style: TextStyle(fontSize: 18, color: colorRockBlue)),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    'The people who make Symphony special.',
                    style: TextStyle(
                      fontSize: 13,
                      color: colorMerino.withOpacity(0.8),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                
                // Integrated Harmonic Sync Banner
                _buildHarmonicSyncBanner(),

                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(22),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                            child: Container(
                              height: 44,
                              decoration: BoxDecoration(
                                color: colorMerino.withOpacity(0.9),
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(color: Colors.white.withOpacity(0.8), width: 1.2),
                              ),
                              child: TextField(
                                controller: _searchController,
                                onChanged: (value) => setState(() => _searchQuery = value.toLowerCase()),
                                style: SymphonyTypography.body(color: colorVeniceBlue, fontSize: 14),
                                decoration: InputDecoration(
                                  prefixIcon: const Icon(Icons.search, color: colorVeniceBlue, size: 20),
                                  hintText: 'Search connections...',
                                  hintStyle: SymphonyTypography.body(color: colorVeniceBlue.withOpacity(0.5), fontSize: 14),
                                  border: InputBorder.none,
                                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: colorMerino.withOpacity(0.9),
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(color: Colors.white.withOpacity(0.8), width: 1.2),
                            ),
                            child: const Icon(Icons.filter_list_rounded, color: colorVeniceBlue, size: 20),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: colorMerino.withOpacity(0.8),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.white.withOpacity(0.8), width: 1),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _buildCategoryTab('All', totalCount),
                            _buildCategoryTab('Close', totalCount > 3 ? 3 : totalCount),
                            _buildCategoryTab('Constellations', totalCount > 5 ? 5 : totalCount),
                            _buildCategoryTab('Recently Added', totalCount),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'All Connections ($totalCount)',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: colorMerino,
                        ),
                      ),
                      Row(
                        children: [
                          Text('Sort by ', style: TextStyle(fontSize: 12, color: colorMerino.withOpacity(0.8))),
                          const Text('Recent ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: colorRockBlue)),
                          const Icon(Icons.keyboard_arrow_down, size: 16, color: colorRockBlue),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: (_isLoading && _connections.isEmpty)
                      ? ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          itemCount: 4,
                          itemBuilder: (context, index) => const SymphonyListSkeletonItem(),
                        )
                      : filteredConnections.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.group_outlined, size: 48, color: colorMerino),
                                  const SizedBox(height: 12),
                                  Text(
                                    _connections.isEmpty ? 'Your constellation is waiting.' : 'No one found',
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: colorMerino),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _connections.isEmpty ? 'Connect with someone and let the constellation begin.' : 'Try searching for a different name.',
                                    style: TextStyle(fontSize: 12, color: colorMerino.withOpacity(0.8)),
                                  ),
                                ],
                              ),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.fromLTRB(24, 0, 24, 100),
                              itemCount: filteredConnections.length + 1,
                              itemBuilder: (context, index) {
                                if (index == filteredConnections.length) {
                                  return Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 24),
                                    child: Center(
                                      child: Text(
                                        '✦ Your constellation grows brighter together. ✦',
                                        style: TextStyle(fontSize: 11, color: colorMerino.withOpacity(0.8), fontStyle: FontStyle.italic),
                                      ),
                                    ),
                                  );
                                }

                                final conn = filteredConnections[index];
                                final peer = conn['peer'] ?? {};
                                final name = peer['display_name'] ?? 'User';
                                final state = peer['resonance_state'] ?? 'Available';
                                final symphonyId = peer['symphony_id'] ?? 'sym://${name.toLowerCase().replaceAll(' ', '')}';
                                final connectionId = conn['id']?.toString() ?? index.toString();
                                final chatId = conn['chat_id'];
                                final peerAvatar = peer['avatar_asset'];

                                return Dismissible(
                                  key: Key('dismiss_conn_${connectionId}_$index'),
                                  direction: DismissDirection.endToStart,
                                  background: Container(
                                    alignment: Alignment.centerRight,
                                    padding: const EdgeInsets.only(right: 20),
                                    margin: const EdgeInsets.only(bottom: 12),
                                    decoration: BoxDecoration(
                                      color: colorVeniceBlue.withOpacity(0.9),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: const Icon(Icons.delete_outline, color: colorMerino),
                                  ),
                                  confirmDismiss: (direction) async {
                                    final result = await showDialog<bool>(
                                      context: context,
                                      builder: (context) => Dialog(
                                        backgroundColor: Colors.transparent,
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(20),
                                          child: BackdropFilter(
                                            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                                            child: Container(
                                              padding: const EdgeInsets.all(24),
                                              decoration: BoxDecoration(
                                                color: colorMerino.withOpacity(0.95),
                                                borderRadius: BorderRadius.circular(20),
                                                border: Border.all(color: Colors.white, width: 1.5),
                                              ),
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text('HIDE CHAT', style: SymphonyTypography.sectionTitle(fontSize: 14, color: colorVeniceBlue)),
                                                  const SizedBox(height: 12),
                                                  Text(
                                                    'Do you want to hide this chat with $name?',
                                                    style: SymphonyTypography.body(color: colorVeniceBlue),
                                                  ),
                                                  const SizedBox(height: 20),
                                                  Row(
                                                    mainAxisAlignment: MainAxisAlignment.end,
                                                    children: [
                                                      TextButton(
                                                        onPressed: () => Navigator.of(context).pop(false),
                                                        child: Text('Cancel', style: SymphonyTypography.body(color: colorVeniceBlue.withOpacity(0.7))),
                                                      ),
                                                      const SizedBox(width: 8),
                                                      ElevatedButton(
                                                        style: ElevatedButton.styleFrom(
                                                          backgroundColor: colorVeniceBlue,
                                                          foregroundColor: colorMerino,
                                                        ),
                                                        onPressed: () => Navigator.of(context).pop(true),
                                                        child: Text('HIDE', style: SymphonyTypography.buttonPixel(fontSize: 10)),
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
                                    return result ?? false;
                                  },
                                  onDismissed: (direction) async {
                                    await _service.hideChatLocally(connectionId);
                                    setState(() {
                                      _connections.removeWhere((c) => c['id'] == connectionId);
                                    });
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(20),
                                      child: BackdropFilter(
                                        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                                        child: Container(
                                          padding: const EdgeInsets.all(14),
                                          decoration: BoxDecoration(
                                            color: colorMerino.withOpacity(0.85),
                                            borderRadius: BorderRadius.circular(20),
                                            border: Border.all(color: Colors.white.withOpacity(0.9), width: 1.2),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black.withOpacity(0.08),
                                                blurRadius: 10,
                                                offset: const Offset(0, 4),
                                              ),
                                            ],
                                          ),
                                          child: Row(
                                            children: [
                                              Stack(
                                                alignment: Alignment.bottomRight,
                                                children: [
                                                  Container(
                                                    width: 52,
                                                    height: 52,
                                                    decoration: BoxDecoration(
                                                      shape: BoxShape.circle,
                                                      border: Border.all(color: Colors.white, width: 1.5),
                                                    ),
                                                    child: _buildPeerAvatar(name, peerAvatar, size: 52),
                                                  ),
                                                  Container(
                                                    width: 14,
                                                    height: 14,
                                                    decoration: BoxDecoration(
                                                      shape: BoxShape.circle,
                                                      color: _getResonanceColor(state),
                                                      border: Border.all(color: Colors.white, width: 2),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(width: 14),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      name,
                                                      style: const TextStyle(
                                                        fontSize: 15,
                                                        fontWeight: FontWeight.w800,
                                                        color: colorVeniceBlue,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      symphonyId,
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color: colorVeniceBlue.withOpacity(0.7),
                                                      ),
                                                    ),
                                                    const SizedBox(height: 6),
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                                      decoration: BoxDecoration(
                                                        color: colorRockBlue.withOpacity(0.25),
                                                        borderRadius: BorderRadius.circular(10),
                                                        border: Border.all(
                                                          color: colorRockBlue.withOpacity(0.5),
                                                          width: 1,
                                                        ),
                                                      ),
                                                      child: Row(
                                                        mainAxisSize: MainAxisSize.min,
                                                        children: [
                                                          const Text('✦ ', style: TextStyle(fontSize: 8, color: colorVeniceBlue)),
                                                          Text(
                                                            state,
                                                            style: const TextStyle(
                                                              fontSize: 10,
                                                              fontWeight: FontWeight.w700,
                                                              color: colorVeniceBlue,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Column(
                                                crossAxisAlignment: CrossAxisAlignment.end,
                                                children: [
                                                  Text(
                                                    '2m ago',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      color: colorVeniceBlue.withOpacity(0.6),
                                                    ),
                                                  ),
                                                  const SizedBox(height: 8),
                                                  Row(
                                                    children: [
                                                      GestureDetector(
                                                        onTap: () {
                                                          if (chatId != null && chatId is String) {
                                                            Navigator.push(
                                                              context,
                                                              MaterialPageRoute(
                                                                builder: (_) => ChatScreen(chatId: chatId, peerName: name),
                                                              ),
                                                            );
                                                          }
                                                        },
                                                        child: Container(
                                                          width: 34,
                                                          height: 34,
                                                          decoration: BoxDecoration(
                                                            shape: BoxShape.circle,
                                                            color: Colors.white,
                                                            border: Border.all(color: colorRockBlue.withOpacity(0.5), width: 1),
                                                          ),
                                                          child: const Icon(Icons.chat_bubble_outline_rounded, size: 16, color: colorVeniceBlue),
                                                        ),
                                                      ),
                                                      const SizedBox(width: 6),
                                                      PopupMenuButton<String>(
                                                        icon: const Icon(Icons.more_vert, size: 18, color: colorVeniceBlue),
                                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                                        color: colorMerino,
                                                        onSelected: (value) async {
                                                          if (value == 'hide') {
                                                            await _service.hideChatLocally(connectionId);
                                                            setState(() {
                                                              _connections.removeWhere((c) => c['id'] == connectionId);
                                                            });
                                                          }
                                                        },
                                                        itemBuilder: (context) => [
                                                          const PopupMenuItem(value: 'profile', child: Text('Open profile', style: TextStyle(color: colorVeniceBlue, fontWeight: FontWeight.w600))),
                                                          const PopupMenuItem(value: 'hide', child: Text('Hide connection', style: TextStyle(color: colorVeniceBlue, fontWeight: FontWeight.w600))),
                                                        ],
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
        currentIndex: 1,
        onItemSelected: (index) {
          if (index == 0) {
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const HomeScreen()));
          } else if (index == 1) {
            // Already Connections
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
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => const MemoriesScreen()),
            );
          } else if (index == 4) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => const ProfileScreen()),
            );
          }
        },
      ),
    );
  }

  Widget _buildCategoryTab(String title, int count) {
    final isSelected = _selectedCategory == title;
    return GestureDetector(
      onTap: () => setState(() => _selectedCategory = title),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: colorVeniceBlue.withOpacity(0.15),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  )
                ]
              : [],
        ),
        child: Column(
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected ? colorVeniceBlue : colorVeniceBlue.withOpacity(0.7),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: isSelected ? colorVeniceBlue : colorVeniceBlue.withOpacity(0.6),
              ),
            ),
          ],
        ),
      ),
    );
  }
}