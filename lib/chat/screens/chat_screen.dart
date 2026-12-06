import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../chat_repository.dart';
import '../models/chat_models.dart';
import '../utils/time_formatter.dart';
import '../widgets/chat_avatar.dart';
import '../widgets/chat_input_bar.dart';
import '../widgets/message_bubble.dart';
import 'chat_repo_screen.dart';

// 외부 화면(소모임 등)에서 쓰는 이름과 호환하기 위한 별칭.
typedef ChatRoomScreen = ChatScreen;

class ChatScreen extends StatelessWidget {
  const ChatScreen({
    super.key,
    this.room,
    this.roomId,
    this.roomTitle,
    this.memberUids = const [],
    this.isGroup = true,
  });

  final ChatRoom? room;
  final String? roomId;
  final String? roomTitle;
  final List<String> memberUids;
  final bool isGroup;

  @override
  Widget build(BuildContext context) {
    final targetId = room?.id ?? roomId;
    // room·roomId 없이 호출되면(더보기 탭, 알림함 등) 채팅방 목록 화면으로 진입.
    if (targetId == null) {
      return const ChatRepoScreen();
    }

    return _ChatRoomView(
      roomId: targetId,
      fallbackTitle: room?.title ?? roomTitle ?? '익명 채팅방',
      isGroup: room?.isGroup ?? isGroup,
      memberUids: memberUids,
      initialRoom: room,
    );
  }
}

class _ChatRoomView extends StatefulWidget {
  const _ChatRoomView({
    required this.roomId,
    required this.fallbackTitle,
    required this.isGroup,
    required this.memberUids,
    this.initialRoom,
  });

  final String roomId;
  final String fallbackTitle;
  final bool isGroup;
  final List<String> memberUids;
  final ChatRoom? initialRoom;

  @override
  State<_ChatRoomView> createState() => _ChatRoomViewState();
}

class _ChatRoomViewState extends State<_ChatRoomView> {
  final _repo = ChatRepository.instance;
  final _scrollController = ScrollController();
  final Map<String, GlobalKey> _messageKeys = {};

  late Stream<ChatRoom?> _roomStream;
  late Stream<List<ChatMessage>> _messagesStream;

  ChatMessage? _replyingTo;
  String? _highlightedMessageId;
  Timer? _highlightTimer;

  bool _roomEnsured = false;
  bool _hasInitialScrolled = false;
  int _lastMessageCount = 0;
  String _lastReadSignature = '';
  List<ChatMessage> _latestMessages = const [];

  @override
  void initState() {
    super.initState();
    _roomStream = _repo.watchRoom(widget.roomId);
    _messagesStream = _repo.watchMessages(widget.roomId);
    _repo.loadPinnedRooms();
    _repo.loadCustomNickname();
    _enterRoom();
  }

  @override
  void dispose() {
    _highlightTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _enterRoom() async {
    try {
      await _repo.ensureRoom(
        roomId: widget.roomId,
        roomTitle: widget.fallbackTitle,
        isGroup: widget.isGroup,
        memberUids: widget.memberUids,
      );
      _roomEnsured = true;
      // 메시지 스트림이 먼저 도착했을 수도 있으므로 방 준비 완료 시점에도 읽음 처리를 1회 점검.
      _markReadIfNeeded(_latestMessages);
    } catch (e) {
      if (mounted) _showSnackBar(e.toString());
    }
  }

  void _retryMessages() {
    setState(() {
      _roomStream = _repo.watchRoom(widget.roomId);
      _messagesStream = _repo.watchMessages(widget.roomId);
    });
    _enterRoom();
  }

  GlobalKey _keyForMessage(String messageId) {
    return _messageKeys.putIfAbsent(messageId, GlobalKey.new);
  }

  void _scrollToBottom({bool animated = true}) {
    if (!_scrollController.hasClients) return;
    final target = _scrollController.position.maxScrollExtent;
    if (animated) {
      _scrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOut,
      );
    } else {
      _scrollController.jumpTo(target);
    }
  }

  void _showSnackBar(String message, {bool floating = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(milliseconds: 1400),
          behavior: floating ? SnackBarBehavior.floating : null,
        ),
      );
  }

  Future<void> _handleTogglePin() async {
    final willPin = await _repo.togglePin(widget.roomId);
    if (!mounted) return;
    _showSnackBar(
      willPin ? '채팅방을 상단에 고정했어요.' : '상단 고정을 해제했어요.',
      floating: true,
    );
  }

  void _handleSelectReply(ChatMessage message) {
    setState(() => _replyingTo = message);
  }

  void _handleCancelReply() {
    setState(() => _replyingTo = null);
  }

  void _handleJumpToOriginal(String targetMessageId) {
    final targetContext = _messageKeys[targetMessageId]?.currentContext;
    if (targetContext == null) {
      _showSnackBar('원본 메시지를 찾을 수 없어요.');
      return;
    }

    Scrollable.ensureVisible(
      targetContext,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeInOut,
      // 점프한 원본 메시지가 화면 상단 35% 위치에 오도록 스크롤.
      alignment: 0.35,
    );

    _highlightTimer?.cancel();
    setState(() => _highlightedMessageId = targetMessageId);
    _highlightTimer = Timer(const Duration(seconds: 1), () {
      if (mounted) {
        setState(() => _highlightedMessageId = null);
      }
    });
  }

  void _handleSendText(String text) {
    _sendAndScroll(type: ChatMessageType.text, text: text);
  }

  void _handleSendMedia(MockMediaDraft draft) {
    _sendAndScroll(
      type: draft.type,
      text: '',
      mediaTitle: draft.title,
      mediaDuration: draft.duration,
      mediaAccentColor: draft.accentColor,
    );
  }

  Future<void> _sendAndScroll({
    required ChatMessageType type,
    required String text,
    String? mediaTitle,
    String? mediaDuration,
    Color? mediaAccentColor,
  }) async {
    final replyRef = _replyingTo == null
        ? null
        : ReplyReference.fromMessage(_replyingTo!);
    setState(() => _replyingTo = null);

    try {
      await _repo.sendMessage(
        roomId: widget.roomId,
        type: type,
        text: text,
        replyTo: replyRef,
        mediaTitle: mediaTitle,
        mediaDuration: mediaDuration,
        mediaAccentColor: mediaAccentColor,
      );
      if (mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
      }
    } catch (e) {
      if (mounted) _showSnackBar(e.toString());
    }
  }

  void _syncAfterMessagesUpdate(List<ChatMessage> messages) {
    _latestMessages = messages;

    if (!_hasInitialScrolled && messages.isNotEmpty) {
      _hasInitialScrolled = true;
      _lastMessageCount = messages.length;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _scrollToBottom(animated: false),
      );
    } else if (messages.length > _lastMessageCount) {
      _lastMessageCount = messages.length;
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
    } else {
      _lastMessageCount = messages.length;
    }

    _markReadIfNeeded(messages);
  }

  void _markReadIfNeeded(List<ChatMessage> messages) {
    if (!_roomEnsured || messages.isEmpty) return;
    final myUid = _repo.currentUid;
    if (myUid == null) return;

    final myNickname = _repo.myNickname;
    final unreadOthers = messages
        .where(
          (m) =>
              m.senderId != myUid &&
              m.senderId != 'system' &&
              !m.isReadBy(uid: myUid, nickname: myNickname),
        )
        .toList();

    if (unreadOthers.isEmpty) return;

    // 동일한 스냅샷으로 읽음 쓰기가 반복되지 않도록 마지막 ID와 미읽음 수로 가드.
    final signature = '${messages.last.id}:${unreadOthers.length}';
    if (signature == _lastReadSignature) return;
    _lastReadSignature = signature;

    _repo.markRoomAsRead(widget.roomId, unreadMessages: unreadOthers);
  }

  int _findLastMyMessageIndex(List<ChatMessage> messages, String? myUid) {
    if (myUid == null) return -1;
    for (var i = messages.length - 1; i >= 0; i--) {
      if (messages[i].senderId == myUid) return i;
    }
    return -1;
  }

  List<_MessageDisplayItem> _buildDisplayItems(List<ChatMessage> messages) {
    final myUid = _repo.currentUid;
    final lastMyIndex = _findLastMyMessageIndex(messages, myUid);

    return List.generate(messages.length, (i) {
      final msg = messages[i];
      final prev = i > 0 ? messages[i - 1] : null;
      final next = i < messages.length - 1 ? messages[i + 1] : null;

      final showDateDivider = ChatTimeFormatter.shouldShowDateDivider(
        prev?.sentAt,
        msg.sentAt,
      );
      final nextHasDivider = next != null &&
          ChatTimeFormatter.shouldShowDateDivider(msg.sentAt, next.sentAt);

      // 날짜·시간 구분선이 끼면 같은 발신자라도 연속 메시지 그룹을 끊음.
      final sameSenderAsPrev =
          prev != null && prev.senderId == msg.senderId && !showDateDivider;
      final sameSenderAsNext =
          next != null && next.senderId == msg.senderId && !nextHasDivider;
      final isMe = myUid != null && msg.senderId == myUid;

      return _MessageDisplayItem(
        message: msg,
        isMe: isMe,
        showDateDivider: showDateDivider,
        isFirstInGroup: !sameSenderAsPrev,
        isLastInGroup: !sameSenderAsNext,
        // 읽음/읽지 않음은 내가 보낸 가장 마지막 메시지에만 표시.
        showReadStatus: isMe && i == lastMyIndex,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<ChatRoom?>(
      stream: _roomStream,
      initialData: widget.initialRoom,
      builder: (context, roomSnapshot) {
        final room = roomSnapshot.data;
        final title = room?.title ?? widget.fallbackTitle;
        final isGroup = room?.isGroup ?? widget.isGroup;
        final avatarColor =
            room?.avatarColor ?? chatAvatarColorForKey(widget.roomId);
        final avatarIcon = room?.avatarIcon ??
            (isGroup ? Icons.groups_rounded : Icons.person_rounded);

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: _buildAppBar(
            title: title,
            avatarColor: avatarColor,
            avatarIcon: avatarIcon,
          ),
          body: Column(
            children: [
              Expanded(child: _buildMessagesBody(isGroup: isGroup)),
              ChatInputBar(
                replyingTo: _replyingTo,
                onCancelReply: _handleCancelReply,
                onSendText: _handleSendText,
                onSendMedia: _handleSendMedia,
              ),
            ],
          ),
        );
      },
    );
  }

  AppBar _buildAppBar({
    required String title,
    required Color avatarColor,
    required IconData avatarIcon,
  }) {
    return AppBar(
      backgroundColor: AppColors.background,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0.5,
      leadingWidth: 44,
      leading: IconButton(
        onPressed: () => Navigator.pop(context),
        tooltip: '뒤로가기',
        icon: const Icon(
          Icons.chevron_left_rounded,
          size: 30,
          color: AppColors.ink,
        ),
      ),
      titleSpacing: 4,
      title: Row(
        children: [
          ChatAvatar(color: avatarColor, icon: avatarIcon, size: 34),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
          ),
        ],
      ),
      actions: [
        ValueListenableBuilder<Map<String, DateTime>>(
          valueListenable: _repo.pinnedRoomsListenable,
          builder: (context, pinnedMap, _) {
            final isPinned = pinnedMap.containsKey(widget.roomId);
            return IconButton(
              onPressed: _handleTogglePin,
              tooltip: isPinned ? '상단 고정 해제' : '상단 고정',
              icon: Icon(
                isPinned ? Icons.star_rounded : Icons.star_outline_rounded,
                size: 27,
                color: isPinned ? AppColors.accent : AppColors.inkSub,
              ),
            );
          },
        ),
        const SizedBox(width: 4),
      ],
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(1),
        child: Divider(height: 1, thickness: 1, color: Color(0xFFF3F4F6)),
      ),
    );
  }

  Widget _buildMessagesBody({required bool isGroup}) {
    return StreamBuilder<List<ChatMessage>>(
      stream: _messagesStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  '메시지를 불러오지 못했어요.',
                  style: TextStyle(fontSize: 14, color: AppColors.inkSub),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _retryMessages,
                  child: const Text('다시 시도'),
                ),
              ],
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final messages = snapshot.data ?? const <ChatMessage>[];
        _syncAfterMessagesUpdate(messages);

        final displayItems = _buildDisplayItems(messages);
        return _buildMessageList(displayItems, isGroup: isGroup);
      },
    );
  }

  Widget _buildMessageList(
    List<_MessageDisplayItem> items, {
    required bool isGroup,
  }) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      behavior: HitTestBehavior.translucent,
      // GlobalKey로 화면 밖 원본 메시지까지 바로 점프할 수 있도록 전체 항목을 마운트.
      child: SingleChildScrollView(
        controller: _scrollController,
        padding: const EdgeInsets.fromLTRB(0, 10, 0, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: items.map((item) {
            final msg = item.message;
            return Column(
              key: _keyForMessage(msg.id),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (item.showDateDivider)
                  _DateDivider(
                    label: ChatTimeFormatter.formatDateDivider(msg.sentAt),
                  ),
                MessageBubble(
                  message: msg,
                  isMe: item.isMe,
                  isGroup: isGroup,
                  isFirstInGroup: item.isFirstInGroup,
                  isLastInGroup: item.isLastInGroup,
                  showReadStatus: item.showReadStatus,
                  isHighlighted: _highlightedMessageId == msg.id,
                  onReply: () => _handleSelectReply(msg),
                  onTapReplyReference: _handleJumpToOriginal,
                ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }
}

class _MessageDisplayItem {
  const _MessageDisplayItem({
    required this.message,
    required this.isMe,
    required this.showDateDivider,
    required this.isFirstInGroup,
    required this.isLastInGroup,
    required this.showReadStatus,
  });

  final ChatMessage message;
  final bool isMe;
  final bool showDateDivider;
  final bool isFirstInGroup;
  final bool isLastInGroup;
  final bool showReadStatus;
}

class _DateDivider extends StatelessWidget {
  const _DateDivider({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFFF3F4F6),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AppColors.inkSub,
            ),
          ),
        ),
      ),
    );
  }
}
