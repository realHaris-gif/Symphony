import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:convert';
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../models/canvas_item_model.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

class FirebaseService {
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;

  User? get currentUser => _auth.currentUser;

  // Helper to save files locally for offline/free testing without Firebase Storage
  Future<String?> _saveFileLocally(File file) async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final fileName = '${DateTime.now().millisecondsSinceEpoch}_${file.path.split('/').last}';
      final savedFile = await file.copy('${directory.path}/$fileName');
      return savedFile.path;
    } catch (e) {
      debugPrint('Error saving file locally: $e');
      return null;
    }
  }

  // 1. Get or Create Profile on Login
  Future<Map<String, dynamic>?> getCurrentProfile() async {
    final user = currentUser;
    if (user == null) return null;

    final docRef = _db.collection('users').doc(user.uid);
    final doc = await docRef.get();

    if (!doc.exists) {
      final randomNum = Random().nextInt(7) + 1;
      final profileData = {
        'id': user.uid,
        'display_name': user.displayName ?? 'Symphony User',
        'symphony_id': 'SY-${user.uid.substring(0, 6).toUpperCase()}',
        'resonance_state': 'Available',
        'age': 20,
        'gender': 'Male',
        'avatar_asset': 'assets/male_$randomNum.png',
        'created_at': FieldValue.serverTimestamp(),
      };
      await docRef.set(profileData);
      return profileData;
    }
    return doc.data();
  }

  Future<bool> hasInternetConnection() async {
    final connectivityResult = await (Connectivity().checkConnectivity());
    return !connectivityResult.contains(ConnectivityResult.none);
  }

  // Enhanced send message with offline local queue
  Future<void> sendMessageOfflineSafe(String chatId, String content) async {
    final userId = currentUser?.uid;
    if (userId == null) return;

    final isOnline = await hasInternetConnection();

    if (!isOnline) {
      final prefs = await SharedPreferences.getInstance();
      final queueKey = 'offline_message_queue_$userId';
      
      List<String> queue = prefs.getStringList(queueKey) ?? [];
      final offlineMessage = jsonEncode({
        'chat_id': chatId,
        'content': content,
        'created_at': DateTime.now().toIso8601String(),
      });

      queue.add(offlineMessage);
      await prefs.setStringList(queueKey, queue);
      throw Exception('No internet connection. Message saved locally and will send when reconnected.');
    } else {
      await sendMessage(chatId, content);
      await syncPendingMessages();
    }
  }

  // Background sync method to push cached messages when online
  Future<void> syncPendingMessages() async {
    final userId = currentUser?.uid;
    if (userId == null) return;

    final isOnline = await hasInternetConnection();
    if (!isOnline) return;

    final prefs = await SharedPreferences.getInstance();
    final queueKey = 'offline_message_queue_$userId';
    List<String> queue = prefs.getStringList(queueKey) ?? [];

    if (queue.isEmpty) return;

    List<String> remainingQueue = [];

    for (String item in queue) {
      try {
        final data = jsonDecode(item);
        await _db.collection('chats').doc(data['chat_id']).collection('messages').add({
          'sender_id': userId,
          'content': data['content'],
          'created_at': FieldValue.serverTimestamp(),
          'status': 'sent',
          'message_type': 'text',
        });
      } catch (e) {
        remainingQueue.add(item);
      }
    }

    await prefs.setStringList(queueKey, remainingQueue);
  }

  // Create Profile with Gender-based Random Avatar Assignment on Sign Up (Root assets/ folder)
  Future<Map<String, dynamic>> createProfileWithDetails({
    required String displayName,
    required int age,
    required String gender,
  }) async {
    final user = currentUser;
    if (user == null) throw Exception('User not authenticated');

    final randomNum = Random().nextInt(7) + 1;
    final prefix = (gender.toLowerCase() == 'female') ? 'female' : 'male';
    final avatarAsset = 'assets/${prefix}_$randomNum.png';

    final docRef = _db.collection('users').doc(user.uid);
    final profileData = {
      'id': user.uid,
      'display_name': displayName,
      'symphony_id': 'SY-${user.uid.substring(0, 6).toUpperCase()}',
      'resonance_state': 'Available',
      'age': age,
      'gender': gender,
      'avatar_asset': avatarAsset,
      'created_at': FieldValue.serverTimestamp(),
    };

    await docRef.set(profileData, SetOptions(merge: true));
    return profileData;
  }

  // --- RESONANCE STATES ---
  Future<void> updateResonanceState(String state, {String? customText}) async {
    final userId = currentUser!.uid;
    await _db.collection('users').doc(userId).update({
      'resonance_state': state,
    });
  }

  // --- VOICE SLICES (Local Cache Version) ---
  Future<void> sendVoiceSlice({
    required String chatId,
    required File audioFile,
    required int durationSeconds,
  }) async {
    final userId = currentUser?.uid;
    if (userId == null) throw Exception('User not authenticated');

    final localPath = await _saveFileLocally(audioFile) ?? audioFile.path;

    await _db.collection('chats').doc(chatId).collection('messages').add({
      'sender_id': userId,
      'content': localPath,
      'message_type': 'voice',
      'duration_seconds': durationSeconds,
      'status': 'sent',
      'created_at': FieldValue.serverTimestamp(),
    });
  }

  // --- VIDEO SLICES (Local Cache Version) ---
  Future<void> sendVideoSlice({
    required String chatId,
    required File videoFile,
    required int durationSeconds,
  }) async {
    final userId = currentUser?.uid;
    if (userId == null) throw Exception('User not authenticated');

    final localPath = await _saveFileLocally(videoFile) ?? videoFile.path;

    await _db.collection('chats').doc(chatId).collection('messages').add({
      'sender_id': userId,
      'content': localPath,
      'message_type': 'video',
      'duration_seconds': durationSeconds,
      'status': 'sent',
      'created_at': FieldValue.serverTimestamp(),
    });
  }

  // --- MEDIA SLICES (Images & Files - Local Cache Version) ---
  Future<void> sendMediaSlice({
    required String chatId,
    required File file,
    required String fileName,
    required String mediaType, // 'image' or 'file'
  }) async {
    final userId = currentUser?.uid;
    if (userId == null) throw Exception('User not authenticated');

    final localPath = await _saveFileLocally(file) ?? file.path;

    await _db.collection('chats').doc(chatId).collection('messages').add({
      'sender_id': userId,
      'content': localPath,
      'file_name': fileName,
      'message_type': mediaType,
      'status': 'sent',
      'created_at': FieldValue.serverTimestamp(),
    });
  }

  // --- FUTURE DROPS ---
  Future<void> createFutureDrop({
    required String recipientSymphonyId,
    required String content,
    required DateTime unlockAt,
  }) async {
    final currentUserId = currentUser!.uid;

    final query = await _db
        .collection('users')
        .where('symphony_id', isEqualTo: recipientSymphonyId.trim().toUpperCase())
        .limit(1)
        .get();

    if (query.docs.isEmpty) {
      throw Exception('Recipient Symphony ID not found.');
    }

    final recipientId = query.docs.first.id;

    await _db.collection('future_drops').add({
      'sender_id': currentUserId,
      'recipient_id': recipientId,
      'content': content,
      'unlock_at': Timestamp.fromDate(unlockAt),
      'status': 'pending',
      'created_at': FieldValue.serverTimestamp(),
    });
  }

  Stream<List<Map<String, dynamic>>> getFutureDrops() {
    final userId = currentUser!.uid;
    return _db
        .collection('future_drops')
        .where('recipient_id', isEqualTo: userId)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList());
  }

  Future<void> deleteFutureDrop(String dropId) async {
    await _db.collection('future_drops').doc(dropId).delete();
  }

  // Add a member to an existing chat room by Symphony ID
  Future<void> addMemberToChat(String chatId, String symphonyId) async {
    final query = await _db
        .collection('users')
        .where('symphony_id', isEqualTo: symphonyId.trim().toUpperCase())
        .limit(1)
        .get();

    if (query.docs.isEmpty) {
      throw Exception('User with Symphony ID $symphonyId not found.');
    }

    final newMemberId = query.docs.first.id;

    await _db.collection('chats').doc(chatId).set({
      'users': FieldValue.arrayUnion([newMemberId]),
      'is_group': true,
    }, SetOptions(merge: true));
  }

  // 2. Send Connection Request via Symphony ID
  Future<void> sendConnectionRequest(String symphonyId) async {
    final currentUserId = currentUser!.uid;

    final query = await _db
        .collection('users')
        .where('symphony_id', isEqualTo: symphonyId.trim().toUpperCase())
        .limit(1)
        .get();

    if (query.docs.isEmpty) {
      throw Exception('Symphony ID not found.');
    }

    final targetDoc = query.docs.first;
    final recipientId = targetDoc.id;

    if (recipientId == currentUserId) {
      throw Exception('You cannot connect with yourself.');
    }

    final existingReq = await _db
        .collection('connection_requests')
        .where('sender_id', isEqualTo: currentUserId)
        .where('recipient_id', isEqualTo: recipientId)
        .get();

    if (existingReq.docs.isNotEmpty) {
      throw Exception('Connection request already sent.');
    }

    await _db.collection('connection_requests').add({
      'sender_id': currentUserId,
      'recipient_id': recipientId,
      'status': 'pending',
      'created_at': FieldValue.serverTimestamp(),
    });
  }

  // 3. Accept Connection Request and Initialize Shared Chat
  Future<String> acceptConnectionRequest(String requestId) async {
    final currentUserId = currentUser!.uid;
    final reqRef = _db.collection('connection_requests').doc(requestId);
    final reqDoc = await reqRef.get();

    if (!reqDoc.exists) throw Exception('Request not found.');

    final data = reqDoc.data()!;
    final senderId = data['sender_id'];

    final chatRef = _db.collection('chats').doc();
    await chatRef.set({
      'users': [senderId, currentUserId],
      'created_at': FieldValue.serverTimestamp(),
    });

    await _db.collection('connections').add({
      'users': [senderId, currentUserId],
      'chat_id': chatRef.id,
      'created_at': FieldValue.serverTimestamp(),
    });

    await reqRef.delete();

    return chatRef.id;
  }

  // --- CONNECTION-WIDE CANVAS & COMPOSER ---
  Stream<List<CanvasItem>> streamCanvasFeed() {
    return _db
        .collection('canvas_items')
        .orderBy('created_at', descending: true)
        .snapshots()
        .map((snapshot) {
          final now = DateTime.now();
          return snapshot.docs
              .map((doc) => CanvasItem.fromMap(doc.id, doc.data()))
              .where((item) => item.expiresAt == null || item.expiresAt!.isAfter(now))
              .toList();
        });
  }

  Future<void> createCanvasItem({
    required String itemType,
    required String content,
    String? mediaUrl,
    Map<String, dynamic>? payload,
    required String visibility,
    List<String>? recipientIds,
    String? expirationDuration,
  }) async {
    final user = currentUser;
    if (user == null) throw Exception('User not authenticated');

    DateTime? expiresAt;
    if (expirationDuration != null && expirationDuration != 'Never') {
      final now = DateTime.now();
      switch (expirationDuration) {
        case '1 hour':
          expiresAt = now.add(const Duration(hours: 1));
          break;
        case 'Today':
          expiresAt = DateTime(now.year, now.month, now.day, 23, 59, 59);
          break;
        case '24 hours':
          expiresAt = now.add(const Duration(hours: 24));
          break;
        case '3 days':
          expiresAt = now.add(const Duration(days: 3));
          break;
        case '7 days':
          expiresAt = now.add(const Duration(days: 7));
          break;
      }
    }

    final userDoc = await _db.collection('users').doc(user.uid).get();
    final userData = userDoc.data();
    final creatorName = userData?['display_name'] ?? userData?['full_name'] ?? 'Symphony User';
    final creatorAvatarUrl = userData?['avatar_asset'] ?? userData?['avatar_url'];

    await _db.collection('canvas_items').add({
      'creator_id': user.uid,
      'creator_name': creatorName,
      'creator_avatar_url': creatorAvatarUrl,
      'item_type': itemType,
      'content': content,
      'media_url': mediaUrl ?? '',
      'payload': payload ?? {},
      'visibility': visibility,
      'recipient_ids': recipientIds ?? [],
      'created_at': FieldValue.serverTimestamp(),
      'expires_at': expiresAt?.toIso8601String(),
      'reactions': {},
    });
  }

  Future<void> deleteCanvasItemDoc(String itemId) async {
    await _db.collection('canvas_items').doc(itemId).delete();
  }

  Future<void> addCanvasReaction(String itemId, String reactionType, Map<String, int> currentReactions) async {
    final updatedReactions = Map<String, int>.from(currentReactions);
    updatedReactions[reactionType] = (updatedReactions[reactionType] ?? 0) + 1;

    await _db.collection('canvas_items').doc(itemId).update({
      'reactions': updatedReactions,
    });
  }

  // --- CANVAS MEDIA (Local Cache Version) ---
  Future<String?> uploadCanvasMedia(File? file, String folder) async {
    final user = currentUser;
    if (user == null || file == null || !file.existsSync()) return null;
    return await _saveFileLocally(file);
  }

  // --- MEMORIES (Local Cache Version) ---
  Future<void> createMemory({
    required File imageFile,
    required String? caption,
    required String? location,
    required List<String> participantIds,
  }) async {
    final user = currentUser;
    if (user == null) throw Exception('User not authenticated');

    final mediaUrl = await _saveFileLocally(imageFile) ?? imageFile.path;

    final List<String> participants = [user.uid, ...participantIds];
    final uniqueParticipants = participants.toSet().toList();

    await _db.collection('memories').add({
      'created_by': user.uid,
      'media_url': mediaUrl,
      'caption': caption?.trim().isNotEmpty == true ? caption!.trim() : null,
      'location': location?.trim().isNotEmpty == true ? location!.trim() : null,
      'participants': uniqueParticipants,
      'created_at': FieldValue.serverTimestamp(),
      'updated_at': FieldValue.serverTimestamp(),
    });
  }

  Future<List<Map<String, dynamic>>> fetchUserConnections() async {
    final user = currentUser;
    if (user == null) return [];

    final snapshot = await _db
        .collection('connections')
        .where('users', arrayContains: user.uid)
        .get();

    List<Map<String, dynamic>> connections = [];
    for (var doc in snapshot.docs) {
      final data = doc.data();
      List<dynamic> memberIds = data['users'] ?? [];
      for (var peerId in memberIds) {
        if (peerId != user.uid) {
          final peerDoc = await _db.collection('users').doc(peerId).get();
          if (peerDoc.exists) {
            final peerData = peerDoc.data()!;
            connections.add({
              'id': peerId,
              'full_name': peerData['display_name'] ?? peerData['full_name'] ?? 'Connection',
              'avatar_url': peerData['avatar_asset'] ?? peerData['avatar_url'],
            });
          }
        }
      }
    }
    return connections;
  }

  // 4. Stream Pending Requests for Current User
  Stream<List<Map<String, dynamic>>> getPendingRequests() {
    final userId = currentUser!.uid;
    return _db
        .collection('connection_requests')
        .where('recipient_id', isEqualTo: userId)
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .asyncMap((snapshot) async {
          List<Map<String, dynamic>> enriched = [];
          for (var doc in snapshot.docs) {
            final reqData = doc.data();
            final senderDoc = await _db.collection('users').doc(reqData['sender_id']).get();
            if (senderDoc.exists) {
              enriched.add({
                'id': doc.id,
                ...reqData,
                'sender': senderDoc.data(),
              });
            }
          }
          return enriched;
        });
  }

  // 5. Fetch Active Connections with Cache-First Stale-While-Revalidate Strategy
  Future<List<Map<String, dynamic>>> getConnections() async {
    final userId = currentUser?.uid;
    if (userId == null) {
      debugPrint('❌ getConnections: User ID is null');
      return [];
    }

    final prefs = await SharedPreferences.getInstance();
    final cacheKey = 'cached_connections_$userId';

    List<Map<String, dynamic>> cachedConnections = [];
    final cachedString = prefs.getString(cacheKey);
    if (cachedString != null) {
      try {
        final decoded = jsonDecode(cachedString) as List;
        cachedConnections = decoded.map((e) => Map<String, dynamic>.from(e)).toList();
        debugPrint('📦 Loaded ${cachedConnections.length} connections from local cache.');
      } catch (e) {
        debugPrint('❌ Cache decode error: $e');
      }
    }

    // Check if offline; if so, immediately return local cache
    final connectivityResult = await Connectivity().checkConnectivity();
    final bool isOffline = connectivityResult.contains(ConnectivityResult.none);

    if (isOffline) {
      debugPrint('📴 Offline mode: returning cached connections.');
      return cachedConnections;
    }

    try {
      debugPrint('🔍 Fetching fresh connections from Firestore for user: $userId');
      final snapshot = await _db
          .collection('connections')
          .where('users', arrayContains: userId)
          .get();

      debugPrint('📥 Firestore returned ${snapshot.docs.length} connection documents.');

      List<Map<String, dynamic>> enriched = [];
      for (var doc in snapshot.docs) {
        final data = doc.data();
        final usersList = List<String>.from(data['users'] ?? []);
        final peerId = usersList.firstWhere((id) => id != userId, orElse: () => '');

        if (peerId.isNotEmpty) {
          final peerDoc = await _db.collection('users').doc(peerId).get();
          if (peerDoc.exists) {
            final peerData = peerDoc.data() ?? {};
            
            final sanitizedPeerData = peerData.map((key, value) {
              if (value is Timestamp) {
                return MapEntry(key, value.millisecondsSinceEpoch);
              }
              return MapEntry(key, value);
            });

            enriched.add({
              'id': doc.id,
              'chat_id': data['chat_id'] ?? doc.id,
              'peer': sanitizedPeerData,
            });
          } else {
            debugPrint('⚠️ Peer user document not found for ID: $peerId');
          }
        }
      }

      await prefs.setString(cacheKey, jsonEncode(enriched));
      debugPrint('✅ Successfully fetched and cached ${enriched.length} connections.');
      return enriched;
    } catch (e) {
      debugPrint('❌ Error fetching fresh connections from Firestore: $e, falling back to cache.');
      return cachedConnections;
    }
  }

  // Hide chat locally from device cache without deleting Firestore connection
  Future<void> hideChatLocally(String connectionId) async {
    final userId = currentUser?.uid;
    if (userId == null) return;

    final prefs = await SharedPreferences.getInstance();
    final cacheKey = 'cached_connections_$userId';

    final cachedString = prefs.getString(cacheKey);
    if (cachedString != null) {
      try {
        final decoded = jsonDecode(cachedString) as List;
        List<Map<String, dynamic>> connections = decoded.map((e) => Map<String, dynamic>.from(e)).toList();
        
        connections.removeWhere((conn) => conn['id'] == connectionId);
        
        await prefs.setString(cacheKey, jsonEncode(connections));
      } catch (e) {
        debugPrint('Error hiding chat locally: $e');
      }
    }
  }

  Future<void> sendMessage(String chatId, String content) async {
    final userId = currentUser!.uid;
    await _db.collection('chats').doc(chatId).collection('messages').add({
      'sender_id': userId,
      'content': content,
      'created_at': FieldValue.serverTimestamp(),
      'status': 'sent',
      'message_type': 'text',
    });
  }

  Future<List<Map<String, dynamic>>> getMutualConnections(String targetUserId) async {
    final currentUserId = currentUser?.uid;
    if (currentUserId == null || currentUserId == targetUserId) return [];

    try {
      final myConnectionsSnapshot = await _db
          .collection('connections')
          .where('users', arrayContains: currentUserId)
          .get();

      Set<String> myConnectionIds = {};
      for (var doc in myConnectionsSnapshot.docs) {
        final usersList = List<String>.from(doc.data()['users'] ?? []);
        final peerId = usersList.firstWhere((id) => id != currentUserId, orElse: () => '');
        if (peerId.isNotEmpty) myConnectionIds.add(peerId);
      }

      final targetConnectionsSnapshot = await _db
          .collection('connections')
          .where('users', arrayContains: targetUserId)
          .get();

      Set<String> targetConnectionIds = {};
      for (var doc in targetConnectionsSnapshot.docs) {
        final usersList = List<String>.from(doc.data()['users'] ?? []);
        final peerId = usersList.firstWhere((id) => id != targetUserId, orElse: () => '');
        if (peerId.isNotEmpty) targetConnectionIds.add(peerId);
      }

      final mutualIds = myConnectionIds.intersection(targetConnectionIds);
      if (mutualIds.isEmpty) return [];

      List<Map<String, dynamic>> mutualProfiles = [];
      for (var id in mutualIds) {
        final userDoc = await _db.collection('users').doc(id).get();
        if (userDoc.exists) {
          mutualProfiles.add({
            'id': userDoc.id,
            ...userDoc.data()!,
          });
        }
      }

      return mutualProfiles;
    } catch (e) {
      debugPrint('Error getting mutual connections: $e');
      return [];
    }
  }

  Stream<List<Map<String, dynamic>>> getMessages(String chatId) {
    return _db
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .orderBy('created_at', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList());
  }


  Future<void> markMessagesAsSeen(String chatId) async {
    final userId = currentUser?.uid;
    if (userId == null) return;

    try {
      final unreadMessages = await _db
          .collection('chats')
          .doc(chatId)
          .collection('messages')
          .where('sender_id', isNotEqualTo: userId)
          .where('status', isNotEqualTo: 'seen')
          .get();

      final batch = _db.batch();
      for (var doc in unreadMessages.docs) {
        batch.update(doc.reference, {'status': 'seen'});
      }
      await batch.commit();
    } catch (e) {
      debugPrint('Error marking messages as seen: $e');
    }
  }

  Future<List<Map<String, dynamic>>> getHarmonicMatches() async {
    final userId = currentUser?.uid;
    if (userId == null) return [];

    try {
      final userDoc = await _db.collection('users').doc(userId).get();
      if (!userDoc.exists) return [];
      
      final myResonance = userDoc.data()?['resonance_state']?.toString().toLowerCase() ?? '';
      if (myResonance.isEmpty) return [];

      final connections = await getConnections();
      List<Map<String, dynamic>> harmonicPeers = [];

      for (var conn in connections) {
        final peer = conn['peer'] ?? {};
        final peerResonance = peer['resonance_state']?.toString().toLowerCase() ?? '';
        
        if (peerResonance == myResonance) {
          harmonicPeers.add({
            'id': conn['id'],
            'chat_id': conn['chat_id'],
            'peer': peer,
          });
        }
      }

      return harmonicPeers;
    } catch (e) {
      debugPrint('Error checking harmonic matches: $e');
      return [];
    }
  }
}