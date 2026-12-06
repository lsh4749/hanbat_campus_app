import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../chat_repository.dart';
import '../models/chat_models.dart';
import '../utils/time_formatter.dart';
import '../widgets/chat_avatar.dart';
import 'chat_screen.dart';

enum _ChatFilter { all, unread }

class ChatRepoScreen extends StatefulWidget {
  const ChatRepoScreen({super.key});

  @override
  State<ChatRepoScreen> createState() => _ChatRepoScreenState();
}

class _ChatRepoScreenState extends State<ChatRepoScreen> {
  final _repo = ChatRepository.instance;
  late Stream<List<ChatRoom>> _roomsStream;
  _ChatFilter _filter = _ChatFilter.all;

  @override
  void initState() {
    super.initState();
    // 필터 전환(setState) 때마다 Firestore 구독이 끊기지 않도록 스트림을 캐시.
    _roomsStream = _repo.watchMyRooms();
    _repo.loadPinnedRooms();
    _repo.loadCustomNickname();
  }

  void _retryStream() {
    setState(() => _roomsStream = _repo.watchMyRooms());
  }

  void _selectFilter(_ChatFilter next) {
    if (_filter == next) return;
    setState(() => _filter = next);
  }

  void _openRoom(ChatRoom room) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ChatScreen(room: room)),
    );
  }

  Future<void> _openNicknameDialog() async {
    final result = await showDialog<_NicknameDialogResult>(
      context: context,
      builder: (_) => _NicknameEditDialog(
        initialNickname: _repo.myNickname,
        defaultNickname: _repo.defaultNickname,
        hasCustomNickname: _repo.hasCustomNickname,
        onSave: _repo.updateNickname,
        onReset: _repo.resetNickname,
      ),
    );
    if (!mounted || result == null) return;

    final message = result == _NicknameDialogResult.reset
        ? '기본 익명 닉네임으로 되돌렸어요.'
        : '채팅 닉네임을 변경했어요.';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(milliseconds: 1400),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: _buildAppBar(context),
      body: ValueListenableBuilder<Map<String, DateTime>>(
        valueListenable: _repo.pinnedRoomsListenable,
        builder: (context, pinnedMap, _) {
          return StreamBuilder<List<ChatRoom>>(
            stream: _roomsStream,
            builder: (context, snapshot) {
              final rawRooms = snapshot.data ?? const <ChatRoom>[];
              final sortedRooms = _repo.applyPinsAndSort(rawRooms, pinnedMap);
              final myUid = _repo.currentUid;
              final unreadCount = sortedRooms
                  .where((r) => r.hasUnreadFor(myUid))
                  .length;
              final isUnreadOnly = _filter == _ChatFilter.unread;
              final visibleRooms = isUnreadOnly
                  ? sortedRooms.where((r) => r.hasUnreadFor(myUid)).toList()
                  : sortedRooms;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildFilterBar(unreadCount),
                  ValueListenableBuilder<String?>(
                    valueListenable: _repo.customNicknameListenable,
                    builder: (context, _, _) {
                      return _MyProfileHeader(
                        myId: _repo.myNickname,
                        avatarColor: _repo.myAvatarColor,
                        onTapEdit: _openNicknameDialog,
                      );
                    },
                  ),
                  Expanded(
                    child: _buildBodyContent(
                      snapshot: snapshot,
                      rooms: visibleRooms,
                      myUid: myUid,
                      isUnreadFilter: isUnreadOnly,
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  AppBar _buildAppBar(BuildContext context) {
    return AppBar(
      backgroundColor: AppColors.background,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      // 뒤로가기 버튼이 없는 최상위 진입일 때만 제목 왼쪽 여백을 20으로 맞춤.
      titleSpacing: Navigator.canPop(context) ? 0 : 20,
      title: const Text(
        '익명 메시지',
        style: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: AppColors.ink,
          letterSpacing: -0.4,
        ),
      ),
    );
  }

  Widget _buildFilterBar(int unreadCount) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
      child: Row(
        children: [
          _FilterPill(
            label: '전체',
            selected: _filter == _ChatFilter.all,
            onTap: () => _selectFilter(_ChatFilter.all),
          ),
          const SizedBox(width: 8),
          _FilterPill(
            label: '읽지 않음',
            badgeCount: unreadCount,
            selected: _filter == _ChatFilter.unread,
            onTap: () => _selectFilter(_ChatFilter.unread),
          ),
        ],
      ),
    );
  }

  Widget _buildBodyContent({
    required AsyncSnapshot<List<ChatRoom>> snapshot,
    required List<ChatRoom> rooms,
    required String? myUid,
    required bool isUnreadFilter,
  }) {
    if (snapshot.hasError) {
      return _ErrorRoomState(onRetry: _retryStream);
    }
    if (snapshot.connectionState == ConnectionState.waiting &&
        !snapshot.hasData) {
      return const Center(child: CircularProgressIndicator());
    }
    if (rooms.isEmpty) {
      return _EmptyRoomState(isUnreadFilter: isUnreadFilter);
    }
    return ListView(
      padding: const EdgeInsets.only(bottom: 12),
      children: _buildRoomSections(rooms, myUid: myUid),
    );
  }

  List<Widget> _buildRoomSections(
    List<ChatRoom> rooms, {
    required String? myUid,
  }) {
    final pinned = rooms.where((r) => r.isPinned).toList();
    final recent = rooms.where((r) => !r.isPinned).toList();

    return [
      if (pinned.isNotEmpty) ...[
        const _SectionLabel(icon: Icons.push_pin_rounded, text: '고정한 채팅'),
        ..._buildRoomTiles(pinned, myUid: myUid),
      ],
      if (recent.isNotEmpty) ...[
        // 고정된 방이 있을 때만 '최근 대화' 헤더를 붙여 정렬 기준이 다름을 구분.
        if (pinned.isNotEmpty)
          const _SectionLabel(icon: Icons.schedule_rounded, text: '최근 대화'),
        ..._buildRoomTiles(recent, myUid: myUid),
      ],
    ];
  }

  List<Widget> _buildRoomTiles(
    List<ChatRoom> rooms, {
    required String? myUid,
  }) {
    return [
      for (var i = 0; i < rooms.length; i++) ...[
        if (i > 0)
          const Divider(
            height: 1,
            thickness: 1,
            indent: 78,
            endIndent: 20,
            color: Color(0xFFF3F4F6),
          ),
        _ChatRoomTile(
          room: rooms[i],
          unread: rooms[i].hasUnreadFor(myUid),
          onTap: () => _openRoom(rooms[i]),
        ),
      ],
    ];
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.badgeCount = 0,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.ink : const Color(0xFFF3F4F6),
      borderRadius: BorderRadius.circular(999),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: selected ? Colors.white : AppColors.inkSub,
                ),
              ),
              if (badgeCount > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: selected ? AppColors.accent : AppColors.blueBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$badgeCount',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: selected ? AppColors.onAccent : AppColors.primary,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
      child: Row(
        children: [
          Icon(icon, size: 15, color: AppColors.inkSub),
          const SizedBox(width: 5),
          Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.inkSub,
            ),
          ),
        ],
      ),
    );
  }
}

class _MyProfileHeader extends StatelessWidget {
  const _MyProfileHeader({
    required this.myId,
    required this.avatarColor,
    required this.onTapEdit,
  });

  final String myId;
  final Color avatarColor;
  final VoidCallback onTapEdit;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      decoration: BoxDecoration(
        color: AppColors.blueBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTapEdit,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              children: [
                ChatAvatar(
                  color: avatarColor,
                  icon: Icons.person_rounded,
                  size: 44,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '내 익명 닉네임',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.blueInk,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              myId,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.3,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                          const SizedBox(width: 5),
                          const Icon(
                            Icons.edit_rounded,
                            size: 15,
                            color: AppColors.blueInk,
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        '채팅에서 표시되는 이름이에요 · 눌러서 변경',
                        style: TextStyle(fontSize: 12, color: AppColors.blueInk),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    '나',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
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

enum _NicknameDialogResult { updated, reset }

class _NicknameEditDialog extends StatefulWidget {
  const _NicknameEditDialog({
    required this.initialNickname,
    required this.defaultNickname,
    required this.hasCustomNickname,
    required this.onSave,
    required this.onReset,
  });

  final String initialNickname;
  final String defaultNickname;
  final bool hasCustomNickname;
  final Future<void> Function(String nickname) onSave;
  final Future<void> Function() onReset;

  @override
  State<_NicknameEditDialog> createState() => _NicknameEditDialogState();
}

class _NicknameEditDialogState extends State<_NicknameEditDialog> {
  late final TextEditingController _controller;
  String? _errorText;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialNickname);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _errorText = null;
    });

    try {
      await widget.onSave(_controller.text);
      if (mounted) Navigator.pop(context, _NicknameDialogResult.updated);
    } on ChatException catch (e) {
      if (mounted) {
        setState(() {
          _errorText = e.message;
          _saving = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorText = '닉네임을 저장하지 못했어요. 다시 시도해 주세요.';
          _saving = false;
        });
      }
    }
  }

  Future<void> _resetToDefault() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await widget.onReset();
      if (mounted) Navigator.pop(context, _NicknameDialogResult.reset);
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorText = '기본 닉네임으로 되돌리지 못했어요.';
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        '채팅 닉네임 변경',
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w800,
          color: AppColors.ink,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '변경 이후 보내는 채팅 메시지부터 새 닉네임이 표시돼요.',
            style: TextStyle(fontSize: 12.5, color: AppColors.inkSub),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            maxLength: ChatRepository.maxNicknameLength,
            textInputAction: TextInputAction.done,
            onChanged: (_) {
              if (_errorText != null) setState(() => _errorText = null);
            },
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              hintText: widget.defaultNickname,
              errorText: _errorText,
              filled: true,
              fillColor: const Color(0xFFF3F4F6),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
            ),
          ),
        ],
      ),
      actions: [
        if (widget.hasCustomNickname)
          TextButton(
            onPressed: _saving ? null : _resetToDefault,
            child: const Text(
              '기본 이름',
              style: TextStyle(color: AppColors.inkSub),
            ),
          ),
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('취소'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: const Text('저장'),
        ),
      ],
    );
  }
}

class _ChatRoomTile extends StatelessWidget {
  const _ChatRoomTile({
    required this.room,
    required this.unread,
    required this.onTap,
  });

  final ChatRoom room;
  final bool unread;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final timeTarget = room.lastMessageAt ?? room.createdAt;
    final relativeTime = timeTarget == null
        ? ''
        : ChatTimeFormatter.formatRelativeTime(timeTarget);

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(
          children: [
            ChatAvatar(
              color: room.avatarColor,
              icon: room.avatarIcon,
              size: 48,
              showPinBadge: room.isPinned,
            ),
            const SizedBox(width: 14),
            Expanded(child: _buildRoomSummary()),
            const SizedBox(width: 10),
            _buildTrailingTime(relativeTime),
          ],
        ),
      ),
    );
  }

  Widget _buildRoomSummary() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                room.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: unread ? FontWeight.w800 : FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
            ),
            if (room.isPinned) ...[
              const SizedBox(width: 4),
              const Icon(
                Icons.push_pin_rounded,
                size: 14,
                color: AppColors.inkSub,
              ),
            ],
            if (unread) ...[
              const SizedBox(width: 6),
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 3),
        Text(
          room.lastMessagePreview,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: unread ? FontWeight.w600 : FontWeight.w400,
            color: unread ? AppColors.ink : AppColors.inkSub,
          ),
        ),
      ],
    );
  }

  Widget _buildTrailingTime(String relativeTime) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          relativeTime,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: unread ? FontWeight.w700 : FontWeight.w500,
            color: unread ? AppColors.primary : AppColors.inkSub,
          ),
        ),
        const SizedBox(width: 2),
        const Icon(
          Icons.chevron_right_rounded,
          size: 20,
          color: Color(0xFF9CA3AF),
        ),
      ],
    );
  }
}

class _EmptyRoomState extends StatelessWidget {
  const _EmptyRoomState({required this.isUnreadFilter});

  final bool isUnreadFilter;

  @override
  Widget build(BuildContext context) {
    final icon = isUnreadFilter
        ? Icons.mark_chat_read_outlined
        : Icons.chat_bubble_outline_rounded;
    final title = isUnreadFilter ? '읽지 않은 메시지가 없어요' : '아직 채팅방이 없어요';
    final subtitle = isUnreadFilter
        ? '모든 익명 메시지를 확인했습니다.'
        : '소모임에서 채팅 버튼을 눌러 대화를 시작해 보세요.';

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: const Color(0xFFD1D5DB)),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF374151),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 13, color: Color(0xFF9CA3AF)),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorRoomState extends StatelessWidget {
  const _ErrorRoomState({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 44,
              color: Color(0xFFD1D5DB),
            ),
            const SizedBox(height: 12),
            const Text(
              '채팅방 목록을 불러오지 못했어요',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: Color(0xFF374151),
              ),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: onRetry,
              child: const Text('다시 시도'),
            ),
          ],
        ),
      ),
    );
  }
}
