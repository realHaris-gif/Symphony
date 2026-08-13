import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/firebase_service.dart';
import '../theme/symphony_typography.dart';
import '../widgets/symphony_bottom_nav.dart';
import 'home_screen.dart';
import 'connections_screen.dart';
import 'shared_canvas_screen.dart';
import 'profile_screen.dart';

class FutureDropsVaultScreen extends StatefulWidget {
  const FutureDropsVaultScreen({super.key});

  @override
  State<FutureDropsVaultScreen> createState() => _FutureDropsVaultScreenState();
}

class _FutureDropsVaultScreenState extends State<FutureDropsVaultScreen> {
  final _service = FirebaseService();
  late Timer _countdownTimer;
  Map<String, Duration> _countdowns = {};
  List<Map<String, dynamic>> _futureDrops = [];
  bool _isLoading = true;

  // Palette Constants matching AuthScreen, ChatScreen, ConnectionsScreen & ProfileScreen
  static const Color colorMerino = Color(0xFFF5EEDD);
  static const Color colorRockBlue = Color(0xFF84B3CE);
  static const Color colorVeniceBlue = Color(0xFF16587B);

  @override
  void initState() {
    super.initState();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {
          _updateCountdowns();
        });
      }
    });

    _loadFutureDrops();
  }

  Future<void> _loadFutureDrops() async {
    try {
      _service.getFutureDrops().listen((drops) {
        if (mounted) {
          setState(() {
            _futureDrops = drops;
            _isLoading = false;
            _updateCountdowns();
          });
        }
      });
    } catch (e) {
      debugPrint('Error loading future drops: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _updateCountdowns() {
    for (final drop in _futureDrops) {
      final unlockTime = (drop['unlock_at'] as dynamic)?.toDate() ?? DateTime.now();
      final now = DateTime.now();
      final difference = unlockTime.difference(now);
      if (difference.isNegative) {
        _countdowns[drop['id']] = Duration.zero;
      } else {
        _countdowns[drop['id']] = difference;
      }
    }
  }

  String _formatCountdown(Duration duration) {
    if (duration == Duration.zero) return 'Unlocked ✦';
    final days = duration.inDays;
    final hours = duration.inHours % 24;
    final minutes = duration.inMinutes % 60;
    final seconds = duration.inSeconds % 60;
    return '${days.toString().padLeft(2, '0')} : ${hours.toString().padLeft(2, '0')} : ${minutes.toString().padLeft(2, '0')} : ${seconds.toString().padLeft(2, '0')}';
  }

  String _formatTimeLeftShort(Duration duration) {
    if (duration == Duration.zero) return 'Ready to unlock';
    final days = duration.inDays;
    final hours = duration.inHours % 24;
    final minutes = duration.inMinutes % 60;
    if (days > 0) return 'Unlocks in ${days}d ${hours}h';
    if (hours > 0) return 'Unlocks in ${hours}h ${minutes}m';
    return 'Unlocks in ${minutes}m ${duration.inSeconds % 60}s';
  }

  Duration? _getNextCountdown() {
    if (_futureDrops.isEmpty) return null;
    final nextDrop = _futureDrops.first;
    return _countdowns[nextDrop['id']];
  }

  @override
  void dispose() {
    _countdownTimer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      backgroundColor: colorMerino,
      body: Stack(
        children: [
          // Background Image asset (auth_screen.png)
          Container(
            decoration: const BoxDecoration(
              image: DecorationImage(
                image: AssetImage('auth_screen.png'),
                fit: BoxFit.cover,
              ),
            ),
          ),
          // Deep tinted gradient overlay for readability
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
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: colorMerino))
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 120),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header
                        _buildHeader(),
                        const SizedBox(height: 20),

                        // Countdown Card / Main Vault Banner
                        if (_futureDrops.isNotEmpty)
                          _buildCountdownCard()
                        else
                          _buildEmptyVaultCard(),
                        const SizedBox(height: 24),

                        // Upcoming Drops
                        if (_futureDrops.isNotEmpty) ...[
                          _buildUpcomingDropsSection(),
                          const SizedBox(height: 24),
                          _buildSharedWithSection(),
                        ],
                      ],
                    ),
                  ),
          ),
        ],
      ),
      bottomNavigationBar: SymphonyBottomNav(
        currentIndex: 0, // Treated as secondary view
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
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const ProfileScreen()));
          }
        },
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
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
                    border: Border.all(color: Colors.white.withOpacity(0.9)),
                  ),
                  child: const Icon(Icons.arrow_back, color: colorVeniceBlue, size: 20),
                ),
              ),
            ),
          ),
          Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    'Future Vault',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: colorMerino,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Text('✦', style: TextStyle(fontSize: 16, color: colorRockBlue)),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                'For you, later.',
                style: TextStyle(
                  fontSize: 12,
                  color: colorMerino.withOpacity(0.8),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: colorMerino.withOpacity(0.8),
                      border: Border.all(color: Colors.white.withOpacity(0.9)),
                    ),
                    child: const Icon(Icons.star, color: colorVeniceBlue, size: 18),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCountdownCard() {
    final nextCountdown = _getNextCountdown();
    final countdownString = nextCountdown != null ? _formatCountdown(nextCountdown) : '00 : 00 : 00 : 00';

    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: colorMerino.withOpacity(0.85),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Colors.white.withOpacity(0.9), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.15),
                blurRadius: 30,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: const [
                  Icon(Icons.lock_clock_outlined, size: 16, color: colorVeniceBlue),
                  SizedBox(width: 8),
                  Text(
                    'Next drops unlocks in',
                    style: TextStyle(
                      fontSize: 13,
                      color: colorVeniceBlue,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                countdownString,
                style: const TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  color: colorVeniceBlue,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: const [
                  Text('DAYS', style: TextStyle(fontSize: 10, color: colorVeniceBlue, fontWeight: FontWeight.w700)),
                  Text('HOURS', style: TextStyle(fontSize: 10, color: colorVeniceBlue, fontWeight: FontWeight.w700)),
                  Text('MINUTES', style: TextStyle(fontSize: 10, color: colorVeniceBlue, fontWeight: FontWeight.w700)),
                  Text('SECONDS', style: TextStyle(fontSize: 10, color: colorVeniceBlue, fontWeight: FontWeight.w700)),
                ],
              ),
              const SizedBox(height: 20),
              RichText(
                textAlign: TextAlign.center,
                text: TextSpan(
                  children: [
                    const TextSpan(
                      text: '"',
                      style: TextStyle(fontSize: 20, color: colorVeniceBlue, fontWeight: FontWeight.w800),
                    ),
                    TextSpan(
                      text: 'Some things are worth the wait.',
                      style: TextStyle(
                        fontSize: 14,
                        color: colorVeniceBlue.withOpacity(0.8),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const TextSpan(
                      text: '"',
                      style: TextStyle(fontSize: 20, color: colorVeniceBlue, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyVaultCard() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          padding: const EdgeInsets.all(36),
          decoration: BoxDecoration(
            color: colorMerino.withOpacity(0.85),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Colors.white.withOpacity(0.9), width: 1.5),
          ),
          child: Center(
            child: Column(
              children: [
                const Icon(Icons.card_giftcard, size: 48, color: colorVeniceBlue),
                const SizedBox(height: 16),
                const Text(
                  'Your Vault is empty.',
                  style: TextStyle(
                    fontSize: 16,
                    color: colorVeniceBlue,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Seal a message for the future.',
                  style: TextStyle(
                    fontSize: 12,
                    color: colorVeniceBlue.withOpacity(0.7),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildUpcomingDropsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Upcoming Drops',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: colorMerino,
              ),
            ),
            Text(
              '${_futureDrops.length} locked ✦',
              style: const TextStyle(
                fontSize: 13,
                color: colorRockBlue,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ..._futureDrops.map((drop) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _buildFutureDropCard(drop),
            )),
      ],
    );
  }

  Widget _buildFutureDropCard(Map<String, dynamic> drop) {
    final messageType = drop['message_type'] ?? 'text';
    final unlockTime = (drop['unlock_at'] as dynamic)?.toDate() ?? DateTime.now();
    final title = drop['content']?.toString().split('\n').first ?? 'Untitled Drop';
    final dropId = drop['id'] ?? '';
    final remainingDuration = _countdowns[dropId] ?? Duration.zero;

    IconData iconData = Icons.note;
    if (messageType == 'voice') iconData = Icons.mic;
    if (messageType == 'video') iconData = Icons.videocam;

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.all(16),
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
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: colorRockBlue.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colorRockBlue.withOpacity(0.5)),
                ),
                child: Icon(iconData, color: colorVeniceBlue, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title.length > 25 ? '${title.substring(0, 25)}...' : title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: colorVeniceBlue,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    // Live dynamic countdown per drop item
                    Text(
                      _formatTimeLeftShort(remainingDuration),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: remainingDuration == Duration.zero ? Colors.green.shade700 : colorRockBlue,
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
                    DateFormat('MMM dd, yyyy').format(unlockTime),
                    style: TextStyle(
                      fontSize: 11,
                      color: colorVeniceBlue.withOpacity(0.7),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    DateFormat('HH:mm').format(unlockTime),
                    style: TextStyle(
                      fontSize: 11,
                      color: colorVeniceBlue.withOpacity(0.5),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              const Icon(Icons.lock_outline, size: 16, color: colorVeniceBlue),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSharedWithSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Shared with',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: colorMerino,
              ),
            ),
            Text(
              '${_futureDrops.length} connections',
              style: const TextStyle(
                fontSize: 13,
                color: colorRockBlue,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ..._futureDrops.take(4).map((drop) {
                return Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Column(
                    children: [
                      Stack(
                        alignment: Alignment.bottomRight,
                        children: [
                          Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(
                                colors: [colorVeniceBlue, colorRockBlue],
                              ),
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                            child: const Center(
                              child: Icon(Icons.person, color: colorMerino, size: 28),
                            ),
                          ),
                          Container(
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: colorMerino,
                              border: Border.all(color: colorVeniceBlue, width: 1.5),
                            ),
                            child: const Icon(Icons.lock, size: 9, color: colorVeniceBlue),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'User ${_futureDrops.indexOf(drop) + 1}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: colorMerino,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ],
    );
  }
}