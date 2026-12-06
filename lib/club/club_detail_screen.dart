import 'package:flutter/material.dart';

import '../app/app_theme.dart';
import '../app/widgets/hanbat_ui.dart';
import '../app/widgets/page_header.dart';
import '../chat/chat_screen.dart';
import 'club.dart';
import 'club_repository.dart';
import 'club_screen.dart';
import 'widgets/club_card.dart';
import 'widgets/leader_badge.dart';

/// 소모임 상세 화면: 모임 정보 + 참여자 + 아래 [채팅방 | 참여하기] 버튼.
/// 모임장은 오른쪽 위에서 수정·삭제하고, 아래 버튼으로 조기 마감/모집 재개를 한다.
class ClubDetailScreen extends StatefulWidget {
  const ClubDetailScreen({super.key, required this.clubId});

  final String clubId;

  @override
  State<ClubDetailScreen> createState() => _ClubDetailScreenState();
}

class _ClubDetailScreenState extends State<ClubDetailScreen> {
  final ClubRepository _repo = ClubRepository();
  late final Stream<Club?> _stream = _repo.watchOne(widget.clubId);
  bool _busy = false;

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// 저장소 호출을 실행하고, 성공/실패 메시지를 스낵바로 보여준다.
  /// 성공하면 true.
  Future<bool> _run(Future<void> Function() action, {String? success}) async {
    if (_busy) return false;
    setState(() => _busy = true);
    try {
      await action();
      if (success != null) _showSnack(success);
      return true;
    } on ClubException catch (e) {
      _showSnack(e.message);
    } catch (e) {
      _showSnack('알 수 없는 오류가 발생했어요.');
      debugPrint('ClubDetailScreen error: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    return false;
  }

  // 모임마다 전용 채팅방 하나 (방 ID: club_<모임 문서 ID>)
  void _openChat(Club club) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            ChatRoomScreen(roomId: 'club_${club.id}', roomTitle: club.title),
      ),
    );
  }

  Future<void> _edit(Club club) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => ClubFormDialog(repo: _repo, club: club),
    );
    if (saved == true) _showSnack('모집글을 수정했어요.');
  }

  Future<void> _delete(Club club) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('모집글 삭제'),
        content: const Text('정말로 이 소모임 모집글을 삭제할까요?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('취소'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('삭제'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    final ok = await _run(() => _repo.delete(club.id));
    if (ok && mounted) {
      Navigator.pop(context);
      _showSnack('모집글이 삭제되었습니다.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Club?>(
      stream: _stream,
      builder: (context, snapshot) {
        final club = snapshot.data;
        final uid = _repo.currentUid;
        final mine = club != null && uid != null && club.creatorId == uid;

        return Scaffold(
          backgroundColor: AppColors.surface,
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                AppPageHeader(
                  title: '소모임',
                  trailing: mine
                      ? PopupMenuButton<String>(
                          tooltip: '내 모집글 관리',
                          icon: const Icon(Icons.more_vert_rounded),
                          onSelected: (v) =>
                              v == 'edit' ? _edit(club) : _delete(club),
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'edit', child: Text('수정하기')),
                            PopupMenuItem(value: 'delete', child: Text('삭제하기')),
                          ],
                        )
                      : null,
                ),
                Expanded(child: _buildBody(snapshot, club, uid)),
              ],
            ),
          ),
          bottomNavigationBar: club == null ? null : _buildBottomBar(club, uid),
        );
      },
    );
  }

  Widget _buildBody(AsyncSnapshot<Club?> snapshot, Club? club, String? uid) {
    if (snapshot.hasError) {
      return Center(child: Text('불러오지 못했어요: ${snapshot.error}'));
    }
    if (snapshot.connectionState == ConnectionState.waiting && club == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (club == null) {
      return const Center(
        child: Text('삭제된 모집글이에요.', style: TextStyle(color: AppColors.muted)),
      );
    }

    final hot = club.isHot && club.isRecruiting;
    final mine = uid != null && club.creatorId == uid;
    final place = club.location.isEmpty ? '미정' : club.location;
    final created = club.createdAt;
    final left = club.maxMembers - club.currentMembers;
    final ratio = club.maxMembers == 0
        ? 0.0
        : (club.currentMembers / club.maxMembers).clamp(0.0, 1.0);

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        // 배지 · 제목 · 모임장
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ClubBadge(
                    text: club.category,
                    color: clubCategoryColor(club.category),
                    background: clubCategoryTint(club.category),
                  ),
                  const SizedBox(width: 6),
                  ClubStatusBadge(club: club),
                ],
              ),
              const SizedBox(height: 12),
              Semantics(
                label: hot ? '인기 모임' : null,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (hot) ...[
                      const Padding(
                        padding: EdgeInsets.only(top: 4),
                        child: FireIcon(size: 20),
                      ),
                      const SizedBox(width: 4),
                    ],
                    Flexible(
                      child: Text(
                        club.title,
                        style: const TextStyle(
                          fontSize: 22,
                          height: 1.35,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                    if (hot) ...[
                      const SizedBox(width: 4),
                      const Padding(
                        padding: EdgeInsets.only(top: 4),
                        child: FireIcon(size: 20),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const LeaderBadge(compact: true),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      '${club.creatorNickname}${mine ? '(나)' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  Text(
                    ' · 모임장${created == null ? '' : ' · ${created.month}.${created.day} 작성'}'
                    '${club.isEdited ? ' · 수정됨' : ''}',
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // 일시 · 장소 · 인원
        const SizedBox(height: 20),
        WhiteCard(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
          child: Column(
            children: [
              _InfoRow(
                icon: Icons.schedule_rounded,
                label: '일시',
                child: Text(club.timeLabel, style: _infoValue),
              ),
              const Divider(height: 1, color: AppColors.divider),
              _InfoRow(
                icon: Icons.place_outlined,
                label: '장소',
                child: Text(place, style: _infoValue),
              ),
              const Divider(height: 1, color: AppColors.divider),
              _InfoRow(
                icon: Icons.groups_outlined,
                label: '인원',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '${club.currentMembers} / ${club.maxMembers}명',
                          style: _infoValue,
                        ),
                        const Spacer(),
                        if (club.isRecruiting && left > 0)
                          Text(
                            '$left자리 남음',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.coralText,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: ratio,
                        minHeight: 6,
                        backgroundColor: const Color(0xFFF3F4F6),
                        color: AppColors.coral,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // 모임 소개
        if (club.description.isNotEmpty) ...[
          const SizedBox(height: 10),
          WhiteCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('모임 소개', style: _cardTitle),
                const SizedBox(height: 8),
                Text(
                  club.description,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.6,
                    color: Color(0xFF374151),
                  ),
                ),
              ],
            ),
          ),
        ],

        // 참여자 (익명 닉네임)
        const SizedBox(height: 10),
        WhiteCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('참여자 ${club.currentMembers}명', style: _cardTitle),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final p in club.participants)
                    _MemberChip(
                      name: p == club.creatorId
                          ? club.creatorNickname
                          : nicknameFor(p),
                      leader: p == club.creatorId,
                      me: p == uid,
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// 아래 고정 버튼: [채팅방] + 상황별 큰 버튼
  Widget _buildBottomBar(Club club, String? uid) {
    final mine = uid != null && club.creatorId == uid;
    final joined = uid != null && club.participants.contains(uid);

    final Widget main;
    if (mine) {
      main = FilledButton(
        onPressed: _busy || club.isExpired
            ? null
            : () => _run(
                () => _repo.setClosedEarly(club.id, !club.isClosedEarly),
                success: club.isClosedEarly
                    ? '모집을 다시 시작했어요.'
                    : '조기 마감했어요. 24시간 뒤 목록에서 사라져요.',
              ),
        child: Text(
          club.isExpired ? '종료된 모임' : (club.isClosedEarly ? '모집 재개' : '조기 마감'),
        ),
      );
    } else if (joined) {
      main = OutlinedButton(
        onPressed: _busy
            ? null
            : () => _run(() => _repo.leave(club.id), success: '모임 참여를 취소했어요.'),
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFFDC2626),
          side: const BorderSide(color: Color(0xFFFCA5A5), width: 1.5),
        ),
        child: const Text('참여 취소'),
      );
    } else {
      main = FilledButton(
        onPressed: _busy || !club.isRecruiting || uid == null
            ? null
            : () => _run(
                () => _repo.join(club.id),
                success: '참여 완료! 이제 모임 채팅방에 들어갈 수 있어요.',
              ),
        child: Text(club.isRecruiting ? '참여하기' : club.statusLabel),
      );
    }

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFECEDEF))),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Row(
            children: [
              // 채팅방은 모임장과 참여자만
              if (mine || joined) ...[
                OutlinedButton.icon(
                  onPressed: () => _openChat(club),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 52),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                  ),
                  icon: const Icon(Icons.chat_bubble_outline_rounded, size: 20),
                  label: const Text('채팅방'),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(child: SizedBox(height: 52, child: main)),
            ],
          ),
        ),
      ),
    );
  }
}

const _infoValue = TextStyle(
  fontSize: 15,
  fontWeight: FontWeight.w700,
  color: AppColors.ink,
);
const _cardTitle = TextStyle(
  fontSize: 15,
  fontWeight: FontWeight.w700,
  color: AppColors.ink,
);

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.child,
  });

  final IconData icon;
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 60),
      child: Row(
        children: [
          SoftIconBox(
            icon: icon,
            color: AppColors.coralText,
            background: AppColors.coralBg,
            size: 36,
          ),
          const SizedBox(width: 14),
          SizedBox(
            width: 36,
            child: Text(
              label,
              style: const TextStyle(fontSize: 14, color: AppColors.muted),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}

class _MemberChip extends StatelessWidget {
  const _MemberChip({
    required this.name,
    required this.leader,
    required this.me,
  });

  final String name;
  final bool leader;
  final bool me;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: leader ? AppColors.sandBg : const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leader) ...[
            const LeaderBadge(compact: true),
            const SizedBox(width: 4),
          ],
          Text(
            '$name${me ? '(나)' : ''}',
            style: TextStyle(
              fontSize: 13,
              fontWeight: leader ? FontWeight.w700 : FontWeight.w500,
              color: leader ? AppColors.sandText : const Color(0xFF374151),
            ),
          ),
        ],
      ),
    );
  }
}
