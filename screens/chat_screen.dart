import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:video_player/video_player.dart';
import 'package:url_launcher/url_launcher_string.dart';
import '../theme/colors.dart';
import '../screens/worker_profile.dart';
import '../services/firestore_services.dart';

/// Screen displaying the list of all active conversations (Inbox).
class ChatListScreen extends StatelessWidget {
  const ChatListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          "Messages",
          style: TextStyle(
            fontWeight: FontWeight.w900,
            letterSpacing: -0.5,
          ),
        ),
        backgroundColor: AppColors.background,
        elevation: 0,
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection("chats")
            .where(
              "participants",
              arrayContains: FirestoreService.currentUid,
            )
            .orderBy("lastMessageAt", descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            // Missing composite index, permission error, etc. — surface it
            // instead of silently falling back to fake data.
            debugPrint('ChatListScreen stream error: ${snapshot.error}');
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  "Couldn't load your conversations.\n${snapshot.error}",
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
              ),
            );
          }

          // Loading
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data?.docs ?? [];

          if (docs.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.chat_bubble_outline,
                    size: 64,
                    color: AppColors.textMuted,
                  ),
                  SizedBox(height: 16),
                  Text(
                    "No conversations yet",
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(20),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              String otherUserName;
              String previewText;
              String timeStr;
              bool hasUnread;
              int unreadCount = 0;

              String? otherUserId;

              final chatDoc = docs[index];
              final chatData = chatDoc.data();

              // Chat doc ids are "<uidA>_<uidB>" (sorted) per
              // FirestoreService.chatIdFor. Derive the other uid from it
              // so re-opening a chat from the inbox still targets the
              // real recipient for notifications.
              final idParts = chatDoc.id.split('_');
              if (idParts.length == 2) {
                otherUserId = idParts[0] == FirestoreService.currentUid ? idParts[1] : idParts[0];
              }

              otherUserName = chatData["otherUserName_${FirestoreService.currentUid}"] as String? ??
                  // Fallback for chat docs written before this was made
                  // per-viewer — better than "Unknown" for old data, even
                  // though it may show the wrong name on old docs.
                  chatData["otherUserName"] as String? ??
                  "Unknown";

              final String lastMessage =
                  chatData["lastMessage"] as String? ?? "";

              final String lastMessageType =
                  chatData["lastMessageType"] as String? ?? "text";

              final Timestamp? lastTs =
                  chatData["lastMessageAt"] as Timestamp?;

              unreadCount =
                  (chatData["unreadCount_${FirestoreService.currentUid}"] ??
                          0)
                      as int;

              hasUnread = unreadCount > 0;

              previewText = lastMessage;

              switch (lastMessageType) {
                case "image":
                  previewText = "📷 Photo";
                  break;
                case "video":
                  previewText = "🎥 Video";
                  break;
                case "file":
                  previewText = "📁 Document";
                  break;
              }

              timeStr = _formatListTimestamp(lastTs);

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: hasUnread
                        ? AppColors.primary.withOpacity(0.3)
                        : AppColors.border,
                  ),
                  boxShadow: hasUnread
                      ? [
                          BoxShadow(
                            color: AppColors.primary.withOpacity(0.05),
                            blurRadius: 10,
                          ),
                        ]
                      : null,
                ),
                child: ListTile(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            ChatScreen(workerId: otherUserId, workerName: otherUserName),
                      ),
                    );
                  },
                  leading: Stack(
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor:
                            AppColors.primary.withOpacity(0.1),
                        child: Text(
                          otherUserName[0].toUpperCase(),
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.bold,
                            fontSize: 20,
                          ),
                        ),
                      ),
                      // Live presence dot — was reading `chatData["isOnline"]`,
                      // a field nothing ever wrote to the chat document, so
                      // it was always false/missing. Now watches the other
                      // participant's own presence doc, same source the
                      // chat header uses.
                      if (otherUserId != null)
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                            stream: FirestoreService.watchUserPresence(otherUserId),
                            builder: (context, presenceSnap) {
                              final isOnline = presenceSnap.data?.data()?['isOnline'] == true;
                              if (!isOnline) return const SizedBox.shrink();
                              return Container(
                                width: 14,
                                height: 14,
                                decoration: BoxDecoration(
                                  color: AppColors.success,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppColors.surface,
                                    width: 2,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                  title: Text(
                    otherUserName,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  subtitle: Text(
                    previewText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: hasUnread
                          ? AppColors.textPrimary
                          : AppColors.textSecondary,
                      fontWeight: hasUnread
                          ? FontWeight.bold
                          : FontWeight.normal,
                      fontSize: 13,
                    ),
                  ),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        timeStr,
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      if (hasUnread)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            unreadCount.toString(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// Formats a chat-list timestamp WhatsApp-style: time-of-day if the
/// message was today, "Yesterday" if it was the day before, otherwise a
/// readable "8 Jul" — replacing the old ambiguous "8/7" (which reads as
/// day/month to most of the world but as month/day to US-format eyes,
/// and gave no clue which convention it was using).
String _formatListTimestamp(Timestamp? ts) {
  if (ts == null) return '';
  final date = ts.toDate();
  final now = DateTime.now();
  final isToday = date.year == now.year && date.month == now.month && date.day == now.day;
  if (isToday) {
    return "${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}";
  }
  final yesterday = now.subtract(const Duration(days: 1));
  final isYesterday = date.year == yesterday.year && date.month == yesterday.month && date.day == yesterday.day;
  if (isYesterday) return 'Yesterday';

  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final sameYear = date.year == now.year;
  return sameYear ? '${date.day} ${months[date.month - 1]}' : '${date.day} ${months[date.month - 1]} ${date.year}';
}

/// Formats a user's presence WhatsApp-style: "Online" if currently
/// active, otherwise "Last seen ..." derived from their `lastSeen`
/// timestamp. Replaces the old hardcoded "Online" label in the chat
/// header, which showed for every conversation regardless of whether
/// the other person had ever opened the app.
String _formatPresence({required bool isOnline, required Timestamp? lastSeen}) {
  if (isOnline) return 'Online';
  if (lastSeen == null) return 'Offline';

  final date = lastSeen.toDate();
  final now = DateTime.now();
  final diff = now.difference(date);

  if (diff.inMinutes < 1) return 'Last seen just now';
  if (diff.inMinutes < 60) return 'Last seen ${diff.inMinutes}m ago';

  final isToday = date.year == now.year && date.month == now.month && date.day == now.day;
  final hh = date.hour.toString().padLeft(2, '0');
  final mm = date.minute.toString().padLeft(2, '0');
  if (isToday) return 'Last seen today at $hh:$mm';

  final yesterday = now.subtract(const Duration(days: 1));
  final isYesterday = date.year == yesterday.year && date.month == yesterday.month && date.day == yesterday.day;
  if (isYesterday) return 'Last seen yesterday at $hh:$mm';

  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return 'Last seen ${date.day} ${months[date.month - 1]} at $hh:$mm';
}

/// Detailed chat screen for real-time messaging between two users.
class ChatScreen extends StatefulWidget {
  /// Real uid of the other participant, when known. This is what makes
  /// the chat land correctly in both inboxes and lets the recipient
  /// actually receive "New Message" notifications. Falls back to the
  /// display name (old behavior) only when the caller doesn't have a
  /// uid yet — that fallback won't notify the real recipient.
  final String? workerId;
  final String workerName;

  /// Whether the person on the other end of this chat is a client
  /// (true) or a worker (false/unknown). ChatScreen is used in both
  /// directions — a client messaging a worker, and a worker messaging
  /// a client after their quote is accepted — so this can't be assumed.
  /// Tapping the header uses this to decide whether it's safe to open
  /// WorkerProfile, instead of always assuming the other party is a
  /// worker (which previously showed worker-profile data for a client).
  /// Pass true when the caller knows for certain the other party is a
  /// client (e.g. from a notification's own data). Leave null when the
  /// caller doesn't know — ChatScreen will look the role up itself.
  final bool? isClient;

  const ChatScreen({
    super.key,
    this.workerId,
    required this.workerName,
    this.isClient,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _picker = ImagePicker();
  bool _isUploadingMedia = false;

  // Every attachment type — image, video, file — now uploads to Firebase
  // Storage under chat_media/{chatId}/... and the message doc only ever
  // stores the resulting URL. Images used to be sent inline as base64,
  // but that meant a real-world photo could blow straight through
  // Firestore's 1 MiB document cap; unifying on Storage removes that
  // ceiling entirely and matches how video/file already worked.

  late final String? _recipientId = widget.workerId;
  late final String _chatId = _generateChatId();

  // Resolved lazily so the header tap works correctly even when the
  // caller didn't know (or didn't pass) whether the other party is a
  // client or a worker — see ChatScreen.isClient doc comment.
  bool? _resolvedIsClient;
  bool _resolvingRole = false;

  // Current user's own display name, resolved lazily from their
  // `users/{uid}` doc and cached. Needed so the *recipient's* copy of
  // the chat doc (`otherUserName_$_recipientId`) and each outgoing
  // message's `senderName` correctly show who is actually messaging
  // them, instead of reusing the other party's name by mistake — see
  // `_sendChatMessageToFirestore` below.
  String? _myName;

  Future<String> _ensureMyName() async {
    if (_myName != null) return _myName!;
    try {
      final data = await FirestoreService.getUserData(FirestoreService.currentUid);
      _myName = (data?['fullName'] as String?) ?? 'User';
    } catch (_) {
      _myName = 'User';
    }
    return _myName!;
  }

  Future<bool> _isOtherPartyClient() async {
    if (widget.isClient != null) return widget.isClient!;
    if (_resolvedIsClient != null) return _resolvedIsClient!;
    if (_recipientId == null) return false; // unknown -> fall back to old behavior

    setState(() => _resolvingRole = true);
    try {
      final data = await FirestoreService.getUserData(_recipientId);
      final role = data?['role'] as String?;
      _resolvedIsClient = role == 'client';
    } catch (_) {
      _resolvedIsClient = false; // unknown -> fall back to old behavior
    } finally {
      if (mounted) setState(() => _resolvingRole = false);
    }
    return _resolvedIsClient!;
  }

  Future<void> _openOtherPartyProfile() async {
    if (_resolvingRole) return;
    final isClient = await _isOtherPartyClient();
    if (!mounted) return;

    if (isClient) {
      // No dedicated "view another client's profile" screen exists yet —
      // showing WorkerProfile here would render a client's data as if
      // they were a tradesperson (wrong bio, fake skills, etc.), which
      // is the bug this fixes. Until a real client-facing profile view
      // is built, show a lightweight, honest summary instead.
      showModalBottomSheet(
        context: context,
        backgroundColor: AppColors.surface,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        builder: (_) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: AppColors.primary.withOpacity(0.1),
                      child: Text(widget.workerName[0], style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(widget.workerName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.textPrimary)),
                          const Text('Client', style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      );
    } else {
      Navigator.push(context, MaterialPageRoute(builder: (_) => WorkerProfile(workerId: widget.workerId, workerName: widget.workerName)));
    }
  }

  String _generateChatId() {
    final uid1 = FirestoreService.currentUid;
    final uid2 = _recipientId ?? widget.workerName;
    final ids = [uid1, uid2.toString()];
    ids.sort();
    return ids.join('_');
  }

  @override
  void initState() {
    super.initState();
    // Mark messages as read when entering the chat
    Future.microtask(() => _markChatAsRead());
    // Warm the cache so it's already resolved by the time the user sends
    // their first message (see _ensureMyName / _sendChatMessageToFirestore).
    _ensureMyName();
  }

  Future<void> _markChatAsRead() async {
    final chatRef = FirebaseFirestore.instance.collection('chats').doc(_chatId);
    final snapshot = await chatRef.collection('messages').where('isRead', isEqualTo: false).get();
    final batch = FirebaseFirestore.instance.batch();

    for (final doc in snapshot.docs) {
      final data = doc.data();
      if (data['senderId'] != FirestoreService.currentUid) {
        batch.update(doc.reference, {'isRead': true});
      }
    }

    batch.update(chatRef, {'unreadCount_${FirestoreService.currentUid}': 0});
    await batch.commit();
  }

  Future<void> sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    await _sendChatMessageToFirestore(
      text: text,
      mediaType: 'text',
    );

    _messageController.clear();
    _scrollToBottom();
  }

  Future<void> _sendChatMessageToFirestore({
    required String text,
    required String mediaType,
    String? mediaUrl,
  }) async {
    // The sender's own display name — resolved from their `users/{uid}`
    // doc (cached after the first lookup). Used both to tag this message
    // with who actually sent it, and to tell the recipient's inbox who
    // they're talking to.
    final myName = await _ensureMyName();

    final chatRef = FirebaseFirestore.instance.collection('chats').doc(_chatId);
    final messagesRef = chatRef.collection('messages');

    final messageData = {
      'senderId': FirestoreService.currentUid,
      'recipientId': _recipientId,
      'text': text,
      'mediaType': mediaType,
      'mediaUrl': mediaUrl,
      'isRead': false,
      'timestamp': FieldValue.serverTimestamp(),
      // Was `widget.workerName`, which is the OTHER party's name, not
      // the sender's — every message ended up tagged with whoever the
      // current user was chatting *to*, not who actually sent it.
      'senderName': myName,
    };

    await messagesRef.add(messageData);

    String previewText = text;
    switch (mediaType) {
      case 'image':
        previewText = '📷 Photo';
        break;
      case 'video':
        previewText = '🎥 Video';
        break;
      case 'file':
        previewText = '📁 Document';
        break;
    }

    final chatData = {
      'lastMessage': previewText,
      'lastMessageType': mediaType,
      'lastMessageAt': FieldValue.serverTimestamp(),
      'participants': [FirestoreService.currentUid, _recipientId ?? widget.workerName],
      // Per-viewer, not a single shared field — this doc is read by both
      // participants' inboxes, and "the other party" means something
      // different depending on who's looking. A single `otherUserName`
      // field meant whoever sent the most recent message overwrote it
      // with *their own* name from the other side's point of view (e.g.
      // a worker's inbox showing their own name as the chat title after
      // the client sent a message). Mirrors `unreadCount_$uid` below,
      // which already gets this right.
      'otherUserName_${FirestoreService.currentUid}': widget.workerName,
      // Was `_myName ?? 'User'`, referencing a field that was never
      // declared or populated anywhere — this write silently produced
      // a null/garbage value. Now uses the properly resolved sender
      // name so the recipient's inbox shows who is messaging *them*,
      // instead of somehow ending up with their own name.
      if (_recipientId != null) 'otherUserName_$_recipientId': myName,
      if (_recipientId != null) 'unreadCount_$_recipientId': FieldValue.increment(1),
    };

    await chatRef.set(chatData, SetOptions(merge: true));
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  void _showAttachmentOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildAttachmentTile(Icons.photo_camera_outlined, 'Take Photo', () => _pickAndSendImage(source: ImageSource.camera)),
            _buildAttachmentTile(Icons.photo_library_outlined, 'Choose Photo', () => _pickAndSendImage(source: ImageSource.gallery)),
            _buildAttachmentTile(Icons.videocam_outlined, 'Record Video', () => _pickAndSendVideo(source: ImageSource.camera)),
            _buildAttachmentTile(Icons.video_library_outlined, 'Choose Video', () => _pickAndSendVideo(source: ImageSource.gallery)),
            _buildAttachmentTile(Icons.insert_drive_file_outlined, 'Choose File', _pickAndSendFile),
          ],
        ),
      ),
    );
  }

  Widget _buildAttachmentTile(IconData icon, String title, VoidCallback onTap) {
    return ListTile(
      leading: Icon(icon, color: AppColors.primary),
      title: Text(title, style: const TextStyle(color: AppColors.textPrimary)),
      onTap: () {
        Navigator.pop(context);
        onTap();
      },
    );
  }

  /// Images upload to Storage the same way video/file do (see
  /// [FirestoreService.uploadChatAttachment]) — previously these were
  /// sent inline as base64, capped at ~700KB raw to stay under
  /// Firestore's 1 MiB document limit. That cap and the compression
  /// tradeoff it forced are both gone now that the message doc only
  /// ever stores a URL.
  Future<void> _pickAndSendImage({required ImageSource source}) async {
    final XFile? picked = await _picker.pickImage(source: source, imageQuality: 85);
    if (picked == null) return;
    setState(() => _isUploadingMedia = true);

    try {
      final url = await FirestoreService.uploadChatAttachment(chatId: _chatId, file: picked);

      await _sendChatMessageToFirestore(
        text: '',
        mediaUrl: url,
        mediaType: 'image',
      );
      _scrollToBottom();
    } catch (e) {
      _showError('Failed to send photo: $e');
    } finally {
      if (mounted) setState(() => _isUploadingMedia = false);
    }
  }

  /// Video was previously dropped entirely because inline base64 storage
  /// can't hold a real video file. Now it uploads to Firebase Storage
  /// (same mechanism already used for quote photos elsewhere in the
  /// app) and the message stores a URL instead of raw bytes, so there's
  /// no meaningful size ceiling here.
  Future<void> _pickAndSendVideo({required ImageSource source}) async {
    final XFile? picked = await _picker.pickVideo(source: source, maxDuration: const Duration(minutes: 3));
    if (picked == null) return;
    setState(() => _isUploadingMedia = true);

    try {
      final url = await FirestoreService.uploadChatAttachment(chatId: _chatId, file: picked);
      await _sendChatMessageToFirestore(
        text: picked.name,
        mediaUrl: url,
        mediaType: 'video',
      );
      _scrollToBottom();
    } catch (e) {
      _showError('Failed to send video: $e');
    } finally {
      if (mounted) setState(() => _isUploadingMedia = false);
    }
  }

  /// Files now upload to Storage the same way video does — previously
  /// these were forced into the same inline base64 path as photos, and
  /// most real documents (PDFs especially) simply don't fit under a
  /// ~700KB cap, which is the actual reason files were "failing".
  /// `withData: true` is also now explicit, since FilePicker only
  /// guarantees `.bytes` is populated when asked — without it, this
  /// call could return a file with null bytes on non-web platforms and
  /// throw before ever reaching the size check.
  Future<void> _pickAndSendFile() async {
    setState(() => _isUploadingMedia = true);
    try {
      FilePickerResult? result = await FilePicker.pickFiles(withData: true, type: FileType.any);
      if (result == null) return;

      PlatformFile file = result.files.first;
      if (file.bytes == null) throw Exception('Could not read file data from the picker.');

      final xfile = XFile.fromData(file.bytes!, name: file.name);
      final url = await FirestoreService.uploadChatAttachment(chatId: _chatId, file: xfile);

      await _sendChatMessageToFirestore(
        text: file.name,
        mediaUrl: url,
        mediaType: 'file',
      );
      _scrollToBottom();
    } catch (e) {
      _showError('Failed to send file: $e');
    } finally {
      if (mounted) setState(() => _isUploadingMedia = false);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), backgroundColor: AppColors.error));
  }

  void _openFullScreenImage(String url) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, iconTheme: const IconThemeData(color: Colors.white)),
      body: Center(child: InteractiveViewer(child: Image.network(url))),
    )));
  }

  void _openFullScreenVideo(String url) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => _VideoPlayerScreen(url: url)));
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 1,
        title: GestureDetector(
          onTap: _openOtherPartyProfile,
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: AppColors.primary.withOpacity(0.2),
                child: Text(widget.workerName[0], style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.workerName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                  // Was hardcoded `const Text('Online', ...)` for every
                  // chat regardless of the other person's real status.
                  // Now watches their presence doc and shows WhatsApp-
                  // style "Online" / "Last seen ...".
                  if (_recipientId != null)
                    StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                      stream: FirestoreService.watchUserPresence(_recipientId),
                      builder: (context, snapshot) {
                        final data = snapshot.data?.data();
                        final isOnline = data?['isOnline'] == true;
                        final lastSeen = data?['lastSeen'] as Timestamp?;
                        final label = _formatPresence(isOnline: isOnline, lastSeen: lastSeen);
                        return Text(
                          label,
                          style: TextStyle(
                            fontSize: 12,
                            color: isOnline ? AppColors.success : AppColors.textMuted,
                            fontWeight: FontWeight.bold,
                          ),
                        );
                      },
                    )
                  else
                    const Text('', style: TextStyle(fontSize: 12)),
                ],
              ),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('chats')
                  .doc(_chatId)
                  .collection('messages')
                  .orderBy('timestamp', descending: false)
                  .snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                final docs = snapshot.data!.docs;

                if (docs.isEmpty) return const Center(child: Text('Say hello 👋', style: TextStyle(color: AppColors.textSecondary)));

                WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());

                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(20),
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final data = docs[index].data();
                    final bool isMe = data['senderId'] == FirestoreService.currentUid;
                    final bool isRead = data['isRead'] ?? false;
                    final Timestamp? ts = data['timestamp'] as Timestamp?;
                    final DateTime time = ts?.toDate() ?? DateTime.now();

                    return _MessageBubble(
                      data: data,
                      isMe: isMe,
                      isRead: isRead,
                      time: time,
                      onImageTap: _openFullScreenImage,
                      onVideoTap: _openFullScreenVideo,
                    );
                  },
                );
              },
            ),
          ),
          _buildMessageInput(),
        ],
      ),
    );
  }

  Widget _buildMessageInput() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      decoration: BoxDecoration(color: AppColors.surface, border: Border(top: BorderSide(color: AppColors.border))),
      child: Row(
        children: [
          _buildActionButton(
            onTap: _isUploadingMedia ? null : _showAttachmentOptions,
            child: _isUploadingMedia
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
              : const Icon(Icons.add, color: AppColors.primary, size: 22),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(24), border: Border.all(color: AppColors.border)),
              child: TextField(
                controller: _messageController,
                style: const TextStyle(color: AppColors.textPrimary),
                decoration: const InputDecoration(hintText: 'Type a message...', hintStyle: TextStyle(color: AppColors.textMuted), border: InputBorder.none, contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 12)),
                onSubmitted: (_) => sendMessage(),
              ),
            ),
          ),
          const SizedBox(width: 12),
          _buildActionButton(
            onTap: sendMessage,
            color: AppColors.primary,
            child: const Icon(Icons.send, color: AppColors.background, size: 20),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({required VoidCallback? onTap, required Widget child, Color? color}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: color ?? AppColors.background, shape: BoxShape.circle, border: color == null ? Border.all(color: AppColors.border) : null),
        child: child,
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final Map<String, dynamic> data;
  final bool isMe;
  final bool isRead;
  final DateTime time;
  final Function(String) onImageTap;
  final Function(String) onVideoTap;

  const _MessageBubble({
    required this.data,
    required this.isMe,
    required this.isRead,
    required this.time,
    required this.onImageTap,
    required this.onVideoTap,
  });

  @override
  Widget build(BuildContext context) {
    final String text = data['text'] as String? ?? '';
    final String? mediaUrl = data['mediaUrl'] as String?;
    final String? mediaType = data['mediaType'] as String?;
    final bool hasMedia = mediaUrl != null;

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: hasMedia && mediaType != 'file'
            ? const EdgeInsets.all(6)
            : const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
        decoration: BoxDecoration(
          color: isMe ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(20),
            topRight: const Radius.circular(20),
            bottomLeft: Radius.circular(isMe ? 20 : 0),
            bottomRight: Radius.circular(isMe ? 0 : 20),
          ),
          border: isMe ? null : Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            if (mediaType == 'image' && mediaUrl != null)
              GestureDetector(
                onTap: () => onImageTap(mediaUrl),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.network(mediaUrl, width: 220, fit: BoxFit.cover),
                ),
              )
            else if (mediaType == 'video' && mediaUrl != null)
              GestureDetector(
                onTap: () => onVideoTap(mediaUrl),
                child: Container(
                  width: 220,
                  height: 140,
                  decoration: BoxDecoration(
                    color: Colors.black87,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Center(
                    child: Icon(Icons.play_circle_fill, color: Colors.white, size: 48),
                  ),
                ),
              )
            else if (mediaType == 'file' && mediaUrl != null)
              _ChatFileBubble(fileName: text, isMe: isMe, url: mediaUrl),
            if (hasMedia) const SizedBox(height: 6),
            if (text.isNotEmpty && mediaType != 'file' && mediaType != 'video')
              Text(
                text,
                style: TextStyle(color: isMe ? Colors.white : AppColors.textPrimary, fontSize: 15, fontWeight: FontWeight.w500),
              ),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  "${time.hour}:${time.minute.toString().padLeft(2, '0')}",
                  style: TextStyle(fontSize: 10, color: isMe ? Colors.white70 : AppColors.textMuted, fontWeight: FontWeight.bold),
                ),
                if (isMe) ...[
                  const SizedBox(width: 4),
                  Icon(
                    isRead ? Icons.done_all : Icons.done,
                    size: 14,
                    color: isRead ? Colors.white : Colors.white70,
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatFileBubble extends StatelessWidget {
  final String fileName;
  final bool isMe;
  final String url;

  const _ChatFileBubble({required this.fileName, required this.isMe, required this.url});

  @override
  Widget build(BuildContext context) {
    // Files now carry a real Storage download URL (mediaUrl), so tapping
    // opens it with the OS's own handler/browser via url_launcher —
    // previously this was inline base64 with genuinely no way to get the
    // bytes back out to something the OS could open.
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => launchUrlString(url),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: isMe ? Colors.white12 : AppColors.surfaceRaised, borderRadius: BorderRadius.circular(12)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.insert_drive_file, color: isMe ? Colors.white : AppColors.primary),
            const SizedBox(width: 8),
            Flexible(child: Text(fileName, style: TextStyle(color: isMe ? Colors.white : AppColors.textPrimary, fontWeight: FontWeight.w500), overflow: TextOverflow.ellipsis)),
            const SizedBox(width: 6),
            Icon(Icons.open_in_new, size: 14, color: isMe ? Colors.white70 : AppColors.textMuted),
          ],
        ),
      ),
    );
  }
}

/// Minimal full-screen video player for tapped video bubbles.
class _VideoPlayerScreen extends StatefulWidget {
  final String url;
  const _VideoPlayerScreen({required this.url});

  @override
  State<_VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<_VideoPlayerScreen> {
  late final VideoPlayerController _controller;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.url))
      ..initialize().then((_) {
        if (!mounted) return;
        setState(() => _initialized = true);
        _controller.play();
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, iconTheme: const IconThemeData(color: Colors.white)),
      body: Center(
        child: _initialized
            ? AspectRatio(
                aspectRatio: _controller.value.aspectRatio,
                child: VideoPlayer(_controller),
              )
            : const CircularProgressIndicator(color: Colors.white),
      ),
      floatingActionButton: _initialized
          ? FloatingActionButton(
              backgroundColor: Colors.white24,
              onPressed: () => setState(() => _controller.value.isPlaying ? _controller.pause() : _controller.play()),
              child: Icon(_controller.value.isPlaying ? Icons.pause : Icons.play_arrow, color: Colors.white),
            )
          : null,
    );
  }
}