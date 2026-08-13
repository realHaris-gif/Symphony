import 'dart:async';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../services/firebase_service.dart';
import '../widgets/voice_slice_bubble.dart';
import '../widgets/media_message_bubble.dart';
import '../widgets/video_slice_bubble.dart';
import '../theme/symphony_typography.dart';
import 'shared_canvas_screen.dart';

class ChatScreen extends StatefulWidget {
  final String chatId;
  final String peerName;
  final String? peerAvatarAsset;
  final String? peerResonanceState;

  const ChatScreen({
    super.key,
    required this.chatId,
    required this.peerName,
    this.peerAvatarAsset,
    this.peerResonanceState,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with TickerProviderStateMixin {
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;
  final _service = FirebaseService();
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  
  List<Map<String, dynamic>> _messages = [];
  final Map<String, AnimationController> _messageAnimations = {};
  final Map<String, bool> _failedMessages = {};
  StreamSubscription<QuerySnapshot>? _messageSubscription;
  late StreamSubscription<List<ConnectivityResult>> _connectivitySubscription;
  bool _isLoading = true;
  bool _isRecordingVoice = false;
  String? _errorMessage;
  
  // Voice recording state
  late AudioRecorder _audioRecorder;
  String? _recordingPath;
  Duration _recordingDuration = Duration.zero;
  Timer? _recordingTimer;
  double _amplitude = 0.0;
  final List<double> _waveformData = [];

  late final String _activeChatId;

  // Palette Constants matching AuthScreen
  static const Color colorMerino = Color(0xFFF5EEDD);
  static const Color colorRockBlue = Color(0xFF84B3CE);
  static const Color colorVeniceBlue = Color(0xFF16587B);

  // Local cache key for chat messages
  String get _chatCacheKey => 'cached_messages_${widget.chatId}_${_auth.currentUser?.uid}';

  @override
  void initState() {
    super.initState();
    _activeChatId = widget.chatId;
    _audioRecorder = AudioRecorder();
    _controller.addListener(() {
      if (mounted) setState(() {});
    });

    // Listen for network state changes to auto-sync offline messages
    _connectivitySubscription = Connectivity().onConnectivityChanged.listen((List<ConnectivityResult> results) {
      if (!results.contains(ConnectivityResult.none)) {
        _service.syncPendingMessages();
      }
    });

    // 1. Instantly load local cache for stale-while-revalidate behavior
    _loadCachedMessages();

    _init();
  }

  // Load cached messages instantly on startup
  Future<void> _loadCachedMessages() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedString = prefs.getString(_chatCacheKey);
      if (cachedString != null) {
        final decoded = jsonDecode(cachedString) as List;
        final localMessages = decoded.map((e) => Map<String, dynamic>.from(e)).toList();
        
        if (mounted && _messages.isEmpty) {
          setState(() {
            _messages = localMessages;
            _isLoading = false; // Show cached content instantly
          });
        }
      }
    } catch (e) {
      debugPrint('Error loading chat cache: $e');
    }
  }

  // Save incoming messages to local cache
  Future<void> _cacheMessagesLocally(List<Map<String, dynamic>> messages) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final serializable = messages.map((m) {
        final copy = Map<String, dynamic>.from(m);
        if (copy['created_at'] is Timestamp) {
          copy['created_at'] = (copy['created_at'] as Timestamp).millisecondsSinceEpoch;
        }
        return copy;
      }).toList();
      await prefs.setString(_chatCacheKey, jsonEncode(serializable));
    } catch (e) {
      debugPrint('Error saving chat cache: $e');
    }
  }

  Future<void> _init() async {
    try {
      if (_activeChatId.isEmpty) {
        throw Exception('Missing chat_id. Open chat from a valid connection.');
      }

      final chatDoc = await _db.collection('chats').doc(_activeChatId).get();

      if (!chatDoc.exists) {
        throw Exception('Chat room $_activeChatId was not found in Firestore.');
      }

      await _service.markMessagesAsSeen(_activeChatId);

      _subscribeToMessages();
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Failed to load chat: $e';
          _isLoading = false;
        });
      }
    }
  }

  void _subscribeToMessages() {
    _messageSubscription = _db
        .collection('chats')
        .doc(_activeChatId)
        .collection('messages')
        .orderBy('created_at', descending: false)
        .snapshots()
        .listen((snapshot) {
          final loadedMessages = snapshot.docs.map((doc) {
            return {
              'id': doc.id,
              ...doc.data(),
            };
          }).toList();

          // Cache fresh data locally for stale-while-revalidate
          _cacheMessagesLocally(loadedMessages);

          if (mounted) {
            setState(() {
              _messages = loadedMessages;
              _isLoading = false;
            });
            _scrollToBottom();
          }
        }, onError: (err) {
          debugPrint('❌ Firestore stream error: $err');
        });
  }

  @override
  void dispose() {
    _messageSubscription?.cancel();
    _connectivitySubscription.cancel();
    _controller.dispose();
    _scrollController.dispose();
    _recordingTimer?.cancel();
    _audioRecorder.dispose();
    for (final controller in _messageAnimations.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage() async {
    if (_controller.text.trim().isEmpty) return;

    final text = _controller.text.trim();
    _controller.clear();
    final currentUserId = _auth.currentUser!.uid;
    final tempId = DateTime.now().millisecondsSinceEpoch.toString();

    final animController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _messageAnimations[tempId] = animController;

    final tempMessage = {
      'id': tempId,
      'sender_id': currentUserId,
      'content': text,
      'message_type': 'text',
      'status': 'sending',
      'created_at': DateTime.now(),
      'temp': true,
    };

    if (mounted) {
      setState(() {
        _messages.add(tempMessage);
        _failedMessages[tempId] = false;
      });
      animController.forward();
      _scrollToBottom();
    }

    try {
      await _service.sendMessageOfflineSafe(_activeChatId, text);

      if (mounted) {
        setState(() {
          if (_messages.indexWhere((m) => m['id'] == tempId) != -1) {
            _messages.removeWhere((m) => m['id'] == tempId);
            _failedMessages.remove(tempId);
          }
        });
      }
    } catch (e) {
      debugPrint('Error sending message: $e');
      if (mounted) {
        setState(() {
          _failedMessages[tempId] = true;
          final idx = _messages.indexWhere((m) => m['id'] == tempId);
          if (idx != -1) {
            _messages[idx]['status'] = 'failed';
          }
        });
      }

      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.symmetric(horizontal: 20),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 25, sigmaY: 25),
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: colorMerino.withOpacity(0.95),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: Colors.white.withOpacity(0.9), width: 1.5),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'You are offline ✦',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: colorVeniceBlue,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'No internet connection. Message saved locally and will send automatically when reconnected.',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: colorVeniceBlue.withOpacity(0.8),
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: colorVeniceBlue,
                            foregroundColor: colorMerino,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            elevation: 0,
                          ),
                          onPressed: () => Navigator.pop(context),
                          child: const Text(
                            'OK',
                            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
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
  }

  void _openFutureDropPicker() {
    final textContent = _controller.text.trim();
    if (textContent.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Type a message first to seal a FutureDrop ✦',
            style: SymphonyTypography.body(color: Colors.white),
          ),
          backgroundColor: colorVeniceBlue,
        ),
      );
      return;
    }

    HapticFeedback.mediumImpact();
    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.4),
      builder: (context) => _FutureDropDatePickerDialog(
        onConfirm: (unlockDate) async {
          try {
            final chatDoc = await _db.collection('chats').doc(_activeChatId).get();
            final usersList = List<String>.from(chatDoc.data()?['users'] ?? []);
            final currentUserId = _auth.currentUser!.uid;
            final peerId = usersList.firstWhere((id) => id != currentUserId, orElse: () => '');

            if (peerId.isEmpty) throw Exception('Recipient not found in chat.');

            final peerDoc = await _db.collection('users').doc(peerId).get();
            final recipientSymphonyId = peerDoc.data()?['symphony_id'];

            if (recipientSymphonyId == null) throw Exception('Recipient Symphony ID not found.');

            await _service.createFutureDrop(
              recipientSymphonyId: recipientSymphonyId,
              content: textContent,
              unlockAt: unlockDate,
            );

            _controller.clear();

            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'FutureDrop sealed successfully! ✦',
                    style: SymphonyTypography.body(color: colorMerino),
                  ),
                  backgroundColor: colorVeniceBlue,
                ),
              );
            }
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Failed to seal FutureDrop: $e'),
                  backgroundColor: Colors.redAccent,
                ),
              );
            }
          }
        },
      ),
    );
  }

  Future<void> _startRecording() async {
    try {
      if (_isRecordingVoice) return;

      final hasPermission = await _audioRecorder.hasPermission();
      if (!hasPermission) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Microphone permission is required to record voice messages.'),
              backgroundColor: colorVeniceBlue,
            ),
          );
        }
        return;
      }

      if (await _audioRecorder.isRecording()) {
        await _audioRecorder.stop();
      }

      final dir = await getTemporaryDirectory();
      final filePath = '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';

      await _audioRecorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          numChannels: 1,
          bitRate: 128000,
        ),
        path: filePath,
      );

      if (!mounted) return;

      setState(() {
        _isRecordingVoice = true;
        _recordingPath = filePath;
        _recordingDuration = Duration.zero;
        _waveformData.clear();
        _amplitude = 0.0;
      });

      _recordingTimer?.cancel();
      _recordingTimer = Timer.periodic(const Duration(milliseconds: 50), (_) async {
        if (!mounted || !_isRecordingVoice) return;
        try {
          final amplitude = await _audioRecorder.getAmplitude();
          if (!mounted || !_isRecordingVoice) return;
          setState(() {
            _recordingDuration += const Duration(milliseconds: 50);
            _amplitude = amplitude.current;
            _waveformData.add(_amplitude);
            if (_waveformData.length > 200) {
              _waveformData.removeAt(0);
            }
          });
        } catch (_) {}
      });
    } catch (e) {
      debugPrint('Error starting recording: $e');
      _recordingTimer?.cancel();
      if (mounted) {
        setState(() {
          _isRecordingVoice = false;
          _recordingPath = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not start recording: $e'),
            backgroundColor: colorVeniceBlue,
          ),
        );
      }
    }
  }

  Future<void> _stopRecording({bool cancel = false}) async {
    try {
      _recordingTimer?.cancel();
      _recordingTimer = null;

      final path = await _audioRecorder.stop();

      if (!mounted) return;

      setState(() {
        _isRecordingVoice = false;
      });

      if (!cancel && path != null) {
        _showVoicePreview(path);
      } else {
        final toDelete = path ?? _recordingPath;
        if (toDelete != null) {
          final file = File(toDelete);
          if (await file.exists()) {
            await file.delete();
          }
        }
        _recordingPath = null;
        _waveformData.clear();
        _recordingDuration = Duration.zero;
      }
    } catch (e) {
      debugPrint('Error stopping recording: $e');
      if (mounted) {
        setState(() {
          _isRecordingVoice = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not stop recording: $e'),
            backgroundColor: colorVeniceBlue,
          ),
        );
      }
    }
  }

  void _showVoicePreview(String filePath) {
    showModalBottomSheet(
      context: context,
      builder: (context) => _VoicePreviewSheet(
        filePath: filePath,
        duration: _recordingDuration,
        waveformData: _waveformData,
        onSend: () async {
          try {
            await _service.sendVoiceSlice(
              chatId: _activeChatId,
              audioFile: File(filePath),
              durationSeconds: _recordingDuration.inSeconds,
            );
            if (mounted) {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Voice message sent!'),
                  backgroundColor: colorVeniceBlue,
                  duration: Duration(seconds: 2),
                ),
              );
            }
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Error sending voice: $e'),
                  backgroundColor: colorVeniceBlue,
                ),
              );
            }
          }
        },
      ),
    );
  }

  Future<void> _pickAndSendMedia() async {
    try {
      final result = await FilePicker.pickFiles(
        withData: true,
        type: FileType.any,
      );

      if (result != null && result.files.single.path != null) {
        final file = File(result.files.single.path!);
        final fileName = result.files.single.name;
        final extension = result.files.single.extension?.toLowerCase() ?? '';

        final isImage = ['jpg', 'jpeg', 'png', 'gif', 'webp'].contains(extension);
        final mediaType = isImage ? 'image' : 'file';

        await _service.sendMediaSlice(
          chatId: _activeChatId,
          file: file,
          fileName: fileName,
          mediaType: mediaType,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error uploading file: $e'),
            backgroundColor: colorVeniceBlue,
          ),
        );
      }
    }
  }

  // Show delete confirmation dialog when holding a message
  void _showDeleteMessageDialog(String messageId) {
    HapticFeedback.mediumImpact();
    showDialog(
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
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.15),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Delete Message',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: colorVeniceBlue,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Are you sure you want to delete this message?',
                    style: TextStyle(
                      fontSize: 14,
                      color: colorVeniceBlue.withOpacity(0.8),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(
                          'Cancel',
                          style: TextStyle(
                            color: colorVeniceBlue.withOpacity(0.7),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.redAccent,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        ),
                        onPressed: () async {
                          Navigator.pop(context);
                          await _deleteMessage(messageId);
                        },
                        child: const Text(
                          'Delete',
                          style: TextStyle(fontWeight: FontWeight.w800),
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
    );
  }

  // Delete message from Firestore
  Future<void> _deleteMessage(String messageId) async {
    try {
      await _db
          .collection('chats')
          .doc(_activeChatId)
          .collection('messages')
          .doc(messageId)
          .delete();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Message deleted ✦'),
            backgroundColor: colorVeniceBlue,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      debugPrint('Error deleting message: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to delete message'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  // Updated to support local file paths and network URLs seamlessly
  Widget _buildRawAvatar(String? assetPath, {double size = 36}) {
    if (assetPath == null || assetPath.isEmpty) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: colorVeniceBlue.withOpacity(0.15),
          shape: BoxShape.circle,
        ),
        child: Icon(Icons.person, color: colorVeniceBlue, size: size * 0.6),
      );
    }

    final isNetworkUrl = assetPath.startsWith('http://') || assetPath.startsWith('https://');
    final isLocalFile = !isNetworkUrl && !assetPath.startsWith('assets/');

    return SizedBox(
      width: size,
      height: size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size / 4),
        child: isNetworkUrl
            ? Image.network(
                assetPath,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) =>
                    Icon(Icons.person, color: colorVeniceBlue, size: size * 0.6),
              )
            : isLocalFile
                ? Image.file(
                    File(assetPath),
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) =>
                        Icon(Icons.person, color: colorVeniceBlue, size: size * 0.6),
                  )
                : Image.asset(
                    assetPath,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) =>
                        Icon(Icons.person, color: colorVeniceBlue, size: size * 0.6),
                  ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = _auth.currentUser?.uid ?? '';

    return Scaffold(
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
              children: [
                ClipRRect(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: colorMerino.withOpacity(0.85),
                        border: Border(
                          bottom: BorderSide(color: colorRockBlue.withOpacity(0.4), width: 1),
                        ),
                      ),
                      child: Row(
                        children: [
                          GestureDetector(
                            onTap: () => Navigator.pop(context),
                            child: const Icon(Icons.arrow_back, color: colorVeniceBlue),
                          ),
                          const SizedBox(width: 12),
                          if (!_isLoading) ...[
                            _buildRawAvatar(
                              widget.peerAvatarAsset?.isNotEmpty == true
                                  ? widget.peerAvatarAsset!
                                  : 'assets/male_1.png',
                              size: 40,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.peerName,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: colorVeniceBlue,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Row(
                                    children: [
                                      Container(
                                        width: 6,
                                        height: 6,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: _getResonanceColor(widget.peerResonanceState ?? 'Available'),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        widget.peerResonanceState ?? 'Available',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w500,
                                          color: colorVeniceBlue.withOpacity(0.7),
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.dashboard_customize, size: 22, color: colorVeniceBlue),
                              tooltip: 'Shared Canvas',
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => SharedCanvasScreen(
                                      chatId: _activeChatId,
                                      peerName: widget.peerName,
                                    ),
                                  ),
                                );
                              },
                            ),
                            IconButton(
                              icon: Icon(Icons.copy, size: 18, color: colorVeniceBlue.withOpacity(0.7)),
                              tooltip: 'Copy Chat ID',
                              onPressed: () {
                                Clipboard.setData(ClipboardData(text: _activeChatId));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Chat ID copied!'),
                                    duration: Duration(seconds: 1),
                                    backgroundColor: colorVeniceBlue,
                                  ),
                                );
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: _isLoading
                      ? const Center(child: CircularProgressIndicator(color: colorMerino))
                      : _errorMessage != null
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.error_outline, size: 48, color: colorMerino),
                                  const SizedBox(height: 16),
                                  Text(_errorMessage!, style: const TextStyle(color: colorMerino)),
                                ],
                              ),
                            )
                          : Column(
                              children: [
                                Expanded(
                                  child: _messages.isEmpty
                                      ? Center(
                                          child: Column(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              Icon(Icons.chat_bubble_outline, size: 48, color: colorMerino.withOpacity(0.7)),
                                              const SizedBox(height: 12),
                                              Text(
                                                'No messages yet. Start the conversation!',
                                                style: TextStyle(color: colorMerino.withOpacity(0.9), fontWeight: FontWeight.w600),
                                              ),
                                            ],
                                          ),
                                        )
                                      : ListView.builder(
                                          controller: _scrollController,
                                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                                          itemCount: _messages.length,
                                          itemBuilder: (context, index) {
                                            final msg = _messages[index];
                                            final isMe = msg['sender_id'] == currentUserId;
                                            final messageType = msg['message_type'] ?? 'text';
                                            final status = msg['status'] ?? 'sent';
                                            final isFailed = _failedMessages[msg['id']] ?? false;
                                            final messageId = msg['id'];

                                            return GestureDetector(
                                              onLongPress: () {
                                                if (messageId != null) {
                                                  _showDeleteMessageDialog(messageId);
                                                }
                                              },
                                              child: Align(
                                                alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                                                child: Padding(
                                                  padding: const EdgeInsets.symmetric(vertical: 6),
                                                  child: _buildMessageBubble(
                                                    msg,
                                                    isMe,
                                                    messageType,
                                                    status,
                                                    isFailed,
                                                  ),
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                ),
                                _isRecordingVoice
                                    ? _buildRecordingComposer()
                                    : _buildMessageComposer(),
                              ],
                            ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(
    Map<String, dynamic> msg,
    bool isMe,
    String messageType,
    String status,
    bool isFailed,
  ) {
    final Color bgColor = isMe
        ? colorMerino.withOpacity(0.9)
        : colorVeniceBlue.withOpacity(0.85);

    final Color textColor = isMe ? colorVeniceBlue : colorMerino;

    final Widget messageContent = Column(
      crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        messageType == 'voice'
            ? VoiceSliceBubble(
                audioUrl: msg['content'] ?? '',
                durationSeconds: msg['duration_seconds'] ?? 0,
                isMe: isMe,
              )
            : messageType == 'video'
                ? VideoSliceBubble(
                    videoUrl: msg['content'] ?? '',
                    durationSeconds: msg['duration_seconds'] ?? 0,
                    isMe: isMe,
                  )
                : (messageType == 'image' || messageType == 'file')
                    ? MediaMessageBubble(
                        url: msg['content'] ?? '',
                        fileName: msg['file_name'] ?? 'Attachment',
                        mediaType: messageType,
                        isMe: isMe,
                      )
                    : Text(
                        msg['content'] ?? '',
                        style: TextStyle(
                          color: isFailed ? Colors.redAccent : textColor,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
        const SizedBox(height: 6),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              status == 'sending' ? 'Sending...' : '8:12 AM',
              style: TextStyle(
                fontSize: 10,
                color: isMe ? colorVeniceBlue.withOpacity(0.6) : colorMerino.withOpacity(0.7),
                fontWeight: FontWeight.w500,
              ),
            ),
            if (isMe && status != 'sending') ...[
              const SizedBox(width: 4),
              Icon(
                status == 'seen' ? Icons.done_all : Icons.done,
                size: 12,
                color: status == 'seen'
                    ? colorVeniceBlue
                    : colorVeniceBlue.withOpacity(0.5),
              ),
            ],
          ],
        ),
      ],
    );

    return Container(
      margin: EdgeInsets.symmetric(horizontal: isMe ? 12 : 8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isFailed
                    ? Colors.redAccent
                    : Colors.white.withOpacity(0.4),
                width: 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.08),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: messageContent,
          ),
        ),
      ),
    );
  }

  Widget _buildMessageComposer() {
    final hasText = _controller.text.trim().isNotEmpty;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: colorMerino.withOpacity(0.9),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: Colors.white.withOpacity(0.8),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.12),
                  blurRadius: 15,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Row(
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _pickAndSendMedia,
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colorRockBlue.withOpacity(0.3),
                      border: Border.all(
                        color: colorRockBlue.withOpacity(0.6),
                        width: 1,
                      ),
                    ),
                    child: const Icon(Icons.add, color: colorVeniceBlue, size: 20),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _controller,
                    style: const TextStyle(
                      color: colorVeniceBlue,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Write something (Hold send for FutureDrop)...',
                      hintStyle: TextStyle(
                        color: colorVeniceBlue.withOpacity(0.4),
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                      border: InputBorder.none,
                      isDense: true,
                    ),
                    onSubmitted: (_) => _sendMessage(),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (_controller.text.trim().isNotEmpty) {
                      _sendMessage();
                    } else {
                      _startRecording();
                    }
                  },
                  onLongPress: _openFutureDropPicker,
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [
                          colorVeniceBlue,
                          colorRockBlue,
                        ],
                      ),
                    ),
                    child: Icon(
                      hasText ? Icons.send : Icons.mic,
                      color: colorMerino,
                      size: 18,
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

  Widget _buildRecordingComposer() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: colorMerino.withOpacity(0.95),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: colorRockBlue.withOpacity(0.6),
                width: 1.5,
              ),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.redAccent,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      _formatDuration(_recordingDuration),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: colorVeniceBlue,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Recording voice...',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: colorVeniceBlue.withOpacity(0.7),
                      ),
                    ),
                    const Spacer(),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _stopRecording(cancel: true),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.grey.withOpacity(0.2),
                          border: Border.all(
                            color: Colors.grey.withOpacity(0.4),
                            width: 1,
                          ),
                        ),
                        child: const Icon(Icons.close, color: colorVeniceBlue, size: 16),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _stopRecording(cancel: false),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            colors: [
                              colorVeniceBlue,
                              colorRockBlue,
                            ],
                          ),
                        ),
                        child: const Icon(Icons.check, color: colorMerino, size: 16),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  height: 60,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: colorRockBlue.withOpacity(0.15),
                  ),
                  child: CustomPaint(
                    painter: _WaveformPainter(
                      waveformData: _waveformData,
                      color: colorVeniceBlue,
                    ),
                    size: const Size(double.infinity, 60),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.touch_app,
                      size: 14,
                      color: colorVeniceBlue.withOpacity(0.6),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Tap ✓ to send · ✕ to cancel',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: colorVeniceBlue.withOpacity(0.7),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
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

// Support Classes for Date Picker and Voice Waveform Preview
class _FutureDropDatePickerDialog extends StatefulWidget {
  final ValueChanged<DateTime> onConfirm;

  const _FutureDropDatePickerDialog({required this.onConfirm});

  @override
  State<_FutureDropDatePickerDialog> createState() => _FutureDropDatePickerDialogState();
}

class _FutureDropDatePickerDialogState extends State<_FutureDropDatePickerDialog> {
  late int _selectedYear;
  late int _selectedMonthIndex;
  late int _selectedDay;
  late int _selectedHour;
  late int _selectedMinute;

  final List<String> _months = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December'
  ];

  static const Color colorMerino = Color(0xFFF5EEDD);
  static const Color colorRockBlue = Color(0xFF84B3CE);
  static const Color colorVeniceBlue = Color(0xFF16587B);

  late FixedExtentScrollController _yearController;
  late FixedExtentScrollController _monthController;
  late FixedExtentScrollController _dayController;
  late FixedExtentScrollController _hourController;
  late FixedExtentScrollController _minuteController;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now().add(const Duration(hours: 1));
    _selectedYear = now.year;
    _selectedMonthIndex = now.month - 1;
    _selectedDay = now.day;
    _selectedHour = now.hour;
    _selectedMinute = now.minute;

    _yearController = FixedExtentScrollController(initialItem: _selectedYear - DateTime.now().year);
    _monthController = FixedExtentScrollController(initialItem: _selectedMonthIndex);
    _dayController = FixedExtentScrollController(initialItem: _selectedDay - 1);
    _hourController = FixedExtentScrollController(initialItem: _selectedHour);
    _minuteController = FixedExtentScrollController(initialItem: _selectedMinute);
  }

  @override
  void dispose() {
    _yearController.dispose();
    _monthController.dispose();
    _dayController.dispose();
    _hourController.dispose();
    _minuteController.dispose();
    super.dispose();
  }

  int _getDaysInMonth(int year, int month) {
    return DateTime(year, month + 1, 0).day;
  }

  @override
  Widget build(BuildContext context) {
    final daysInCurrentMonth = _getDaysInMonth(_selectedYear, _selectedMonthIndex + 1);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 35, sigmaY: 35),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: colorMerino.withOpacity(0.95),
              borderRadius: BorderRadius.circular(32),
              border: Border.all(color: Colors.white.withOpacity(0.95), width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 35,
                  offset: const Offset(0, 15),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Seal FutureDrop ✦',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: colorVeniceBlue,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: colorVeniceBlue),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Select unlock date & time with the rotatory wheels',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colorVeniceBlue.withOpacity(0.7),
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  height: 180,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.6),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: colorRockBlue.withOpacity(0.5), width: 1),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: CupertinoWheel(
                          controller: _monthController,
                          itemCount: _months.length,
                          builder: (context, index) => Center(
                            child: Text(
                              _months[index],
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: colorVeniceBlue,
                              ),
                            ),
                          ),
                          onChanged: (index) {
                            setState(() {
                              _selectedMonthIndex = index;
                              final maxDays = _getDaysInMonth(_selectedYear, _selectedMonthIndex + 1);
                              if (_selectedDay > maxDays) _selectedDay = maxDays;
                            });
                          },
                        ),
                      ),
                      Expanded(
                        flex: 1,
                        child: CupertinoWheel(
                          controller: _dayController,
                          itemCount: daysInCurrentMonth,
                          builder: (context, index) => Center(
                            child: Text(
                              '${index + 1}',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: colorVeniceBlue,
                              ),
                            ),
                          ),
                          onChanged: (index) {
                            setState(() {
                              _selectedDay = index + 1;
                            });
                          },
                        ),
                      ),
                      Expanded(
                        flex: 1,
                        child: CupertinoWheel(
                          controller: _yearController,
                          itemCount: 5,
                          builder: (context, index) {
                            final year = DateTime.now().year + index;
                            return Center(
                              child: Text(
                                '$year',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: colorVeniceBlue,
                                ),
                              ),
                            );
                          },
                          onChanged: (index) {
                            setState(() {
                              _selectedYear = DateTime.now().year + index;
                            });
                          },
                        ),
                      ),
                      Expanded(
                        flex: 1,
                        child: CupertinoWheel(
                          controller: _hourController,
                          itemCount: 24,
                          builder: (context, index) => Center(
                            child: Text(
                              index.toString().padLeft(2, '0'),
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: colorVeniceBlue,
                              ),
                            ),
                          ),
                          onChanged: (index) {
                            setState(() {
                              _selectedHour = index;
                            });
                          },
                        ),
                      ),
                      const Text(':', style: TextStyle(fontWeight: FontWeight.w800, color: colorVeniceBlue)),
                      Expanded(
                        flex: 1,
                        child: CupertinoWheel(
                          controller: _minuteController,
                          itemCount: 60,
                          builder: (context, index) => Center(
                            child: Text(
                              index.toString().padLeft(2, '0'),
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: colorVeniceBlue,
                              ),
                            ),
                          ),
                          onChanged: (index) {
                            setState(() {
                              _selectedMinute = index;
                            });
                          },
                        ),
                      ),
                    ],
                  ),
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
                    onPressed: () {
                      final unlockDate = DateTime(
                        _selectedYear,
                        _selectedMonthIndex + 1,
                        _selectedDay,
                        _selectedHour,
                        _selectedMinute,
                      );

                      if (unlockDate.isBefore(DateTime.now())) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Unlock time must be in the future!'),
                            backgroundColor: Colors.redAccent,
                          ),
                        );
                        return;
                      }

                      Navigator.pop(context);
                      widget.onConfirm(unlockDate);
                    },
                    child: const Text(
                      'Lock in Vault ✦',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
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

class CupertinoWheel extends StatelessWidget {
  final FixedExtentScrollController controller;
  final int itemCount;
  final Widget Function(BuildContext, int) builder;
  final ValueChanged<int> onChanged;

  const CupertinoWheel({
    super.key,
    required this.controller,
    required this.itemCount,
    required this.builder,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return ListWheelScrollView.useDelegate(
      controller: controller,
      itemExtent: 36,
      perspective: 0.004,
      diameterRatio: 1.3,
      physics: const FixedExtentScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      onSelectedItemChanged: onChanged,
      childDelegate: ListWheelChildBuilderDelegate(
        childCount: itemCount,
        builder: builder,
      ),
    );
  }
}

class _WaveformPainter extends CustomPainter {
  final List<double> waveformData;
  final Color color;

  _WaveformPainter({
    required this.waveformData,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (waveformData.isEmpty) return;

    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final centerY = size.height / 2;
    final width = size.width / waveformData.length;

    for (int i = 0; i < waveformData.length - 1; i++) {
      final x1 = i * width;
      final x2 = (i + 1) * width;
      
      final normalized1 = (waveformData[i].clamp(-1.0, 1.0) * centerY * 0.7).toDouble();
      final normalized2 = (waveformData[i + 1].clamp(-1.0, 1.0) * centerY * 0.7).toDouble();

      canvas.drawLine(
        Offset(x1, centerY - normalized1),
        Offset(x2, centerY - normalized2),
        paint,
      );

      canvas.drawLine(
        Offset(x1, centerY + normalized1),
        Offset(x2, centerY + normalized2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_WaveformPainter oldDelegate) => true;
}

class _VoicePreviewSheet extends StatelessWidget {
  final String filePath;
  final Duration duration;
  final List<double> waveformData;
  final VoidCallback onSend;

  const _VoicePreviewSheet({
    required this.filePath,
    required this.duration,
    required this.waveformData,
    required this.onSend,
  });

  static const Color colorMerino = Color(0xFFF5EEDD);
  static const Color colorRockBlue = Color(0xFF84B3CE);
  static const Color colorVeniceBlue = Color(0xFF16587B);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: colorMerino.withOpacity(0.95),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Review Voice Message',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: colorVeniceBlue,
            ),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: colorRockBlue.withOpacity(0.2),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: colorRockBlue.withOpacity(0.5),
                width: 1,
              ),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Icon(Icons.play_circle_filled, color: colorVeniceBlue, size: 32),
                    Text(
                      _formatDuration(duration),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: colorVeniceBlue,
                      ),
                    ),
                    const Icon(Icons.close, color: Colors.transparent, size: 32),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  height: 40,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    color: Colors.white.withOpacity(0.4),
                  ),
                  child: CustomPaint(
                    painter: _WaveformPainter(
                      waveformData: waveformData,
                      color: colorVeniceBlue,
                    ),
                    size: const Size(double.infinity, 40),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      color: Colors.white.withOpacity(0.6),
                      border: Border.all(
                        color: colorVeniceBlue.withOpacity(0.2),
                        width: 1,
                      ),
                    ),
                    child: const Icon(Icons.delete, color: colorVeniceBlue, size: 20),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    onSend();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: const LinearGradient(
                        colors: [colorVeniceBlue, colorRockBlue],
                      ),
                    ),
                    child: const Icon(Icons.send, color: colorMerino, size: 20),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }
}