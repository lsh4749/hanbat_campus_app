import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/app_theme.dart';
import '../club/club.dart' show nicknameFor;
import 'carpool_detail_screen.dart';
import 'carpool_party.dart';
import 'carpool_party_form.dart';
import 'commuter_bus_tab.dart';

class ShuttleCarpoolScreen extends StatelessWidget {
  const ShuttleCarpoolScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('통학 임차버스 & 카풀·동승'),
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.directions_bus), text: '임차버스·정류장'),
              Tab(icon: Icon(Icons.directions_car), text: '택시·자차 동승'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            CommuterBusTab(),
            _IntegratedCarpoolTab(),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// 2. 택시 · 자차 통합 파티 모집 탭 (No-Auth 익명 닉네임 + 파티 채팅방)
//    카드를 누르면 세부 정보, 참여하면 파티 전용 채팅방에 들어갈 수 있다.
// ============================================================================
class _IntegratedCarpoolTab extends StatefulWidget {
  const _IntegratedCarpoolTab();

  @override
  State<_IntegratedCarpoolTab> createState() => _IntegratedCarpoolTabState();
}

class _IntegratedCarpoolTabState extends State<_IntegratedCarpoolTab> {
  final _repo = CarpoolRepository.instance;
  late final Stream<List<CarpoolParty>> _stream = _repo.watchAll();

  String _userId = '';
  String _nickname = '익명 한밭인';
  String _filterType = '전체';

  /// 참여 처리 중인 파티 id (버튼 중복 클릭 방지)
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    _loadUserProfile();
  }

  /// 소모임과 같은 자동 익명 닉네임 (예: '용감한 너구리').
  /// 익명 로그인 uid로 만들어서 같은 기기는 소모임·카풀에서 같은 닉네임이 나온다.
  String get _autoNickname {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return uid == null ? '익명 한밭인' : nicknameFor(uid);
  }

  Future<void> _loadUserProfile() async {
    final prefs = await SharedPreferences.getInstance();
    String? id = prefs.getString('no_auth_user_id');
    if (id == null) {
      id = 'anon_${DateTime.now().millisecondsSinceEpoch}';
      await prefs.setString('no_auth_user_id', id);
    }
    // 직접 바꾼 닉네임이 있으면 그걸, 없으면(예전 기본값 포함) 자동 닉네임
    final stored = prefs.getString('no_auth_nickname');
    final savedNick =
        (stored == null || stored == '익명 한밭인') ? _autoNickname : stored;
    if (mounted) {
      setState(() {
        _userId = id!;
        _nickname = savedNick;
      });
    }
  }

  void _showNicknameDialog() {
    final nickCtrl = TextEditingController(text: _nickname);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('익명 닉네임 설정'),
        content: TextField(
          controller: nickCtrl,
          maxLength: 12,
          decoration: const InputDecoration(
            labelText: '파티에서 표시될 닉네임',
            hintText: '예: 컴공23학번',
          ),
        ),
        actions: [
          // 직접 정한 닉네임을 지우고 자동 닉네임으로 돌아가기
          TextButton(
            onPressed: () async {
              final prefs = await SharedPreferences.getInstance();
              await prefs.remove('no_auth_nickname');
              if (mounted) setState(() => _nickname = _autoNickname);
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('자동 닉네임'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () async {
              final newNick = nickCtrl.text.trim();
              if (newNick.isEmpty) return;
              final prefs = await SharedPreferences.getInstance();
              await prefs.setString('no_auth_nickname', newNick);
              if (mounted) setState(() => _nickname = newNick);
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('저장'),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleJoin(CarpoolParty party) async {
    setState(() => _busy.add(party.id));
    final result = await _repo.toggleJoin(
      party,
      userId: _userId,
      nickname: _nickname,
    );
    if (!mounted) return;
    setState(() => _busy.remove(party.id));
    showJoinResult(context, result, party);
  }

  void _openDetail(CarpoolParty party) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CarpoolDetailScreen(
          partyId: party.id,
          userId: _userId,
          nickname: _nickname,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            color: colorScheme.surfaceContainerLowest,
            child: Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: ['전체', '참여 중', '택시', '자차'].map((type) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: FilterChip(
                            label: Text(type),
                            selected: _filterType == type,
                            onSelected: (_) =>
                                setState(() => _filterType = type),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
                ActionChip(
                  avatar: const Icon(Icons.person_outline, size: 16),
                  label: Text(_nickname),
                  onPressed: _showNicknameDialog,
                ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<List<CarpoolParty>>(
              stream: _stream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                      child: Text('데이터 로드 실패:\n${snapshot.error}'));
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final parties = snapshot.data!.where((p) {
                  return switch (_filterType) {
                    '참여 중' => p.isMember(_userId),
                    '택시' => !p.isCar,
                    '자차' => p.isCar,
                    _ => true,
                  };
                }).toList();

                if (parties.isEmpty) {
                  return Center(
                    child: Text(
                      _filterType == '참여 중'
                          ? '참여 중인 파티가 없어요.\n마음에 드는 파티에 참여해 보세요!'
                          : '조건에 맞는 모집 파티가 없습니다.\n우측 하단 버튼으로 새 파티를 만들어보세요!',
                      textAlign: TextAlign.center,
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 84),
                  itemCount: parties.length,
                  itemBuilder: (context, index) {
                    final party = parties[index];
                    return _PartyCard(
                      party: party,
                      userId: _userId,
                      busy: _busy.contains(party.id),
                      onTap: () => _openDetail(party),
                      onToggleJoin: () => _toggleJoin(party),
                      onChat: () => openCarpoolChat(context, party),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showCarpoolPartyForm(
          context,
          userId: _userId,
          nickname: _nickname,
        ),
        icon: const Icon(Icons.add),
        label: const Text('파티 모집'),
      ),
    );
  }
}

/// 목록의 파티 카드. 누르면 세부 정보로 이동한다.
class _PartyCard extends StatelessWidget {
  const _PartyCard({
    required this.party,
    required this.userId,
    required this.busy,
    required this.onTap,
    required this.onToggleJoin,
    required this.onChat,
  });

  final CarpoolParty party;
  final String userId;
  final bool busy;
  final VoidCallback onTap;
  final VoidCallback onToggleJoin;
  final VoidCallback onChat;

  @override
  Widget build(BuildContext context) {
    final isHost = party.isHost(userId);
    final isMember = party.isMember(userId);
    final count = party.memberIds.length;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: isMember
            ? const BorderSide(color: AppColors.primary, width: 1.5)
            : BorderSide.none,
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: party.isCar ? AppColors.tealBg : AppColors.sandBg,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      party.typeLabel,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: party.isCar
                            ? AppColors.tealText
                            : AppColors.sandText,
                      ),
                    ),
                  ),
                  if (isMember) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.navyBg,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        isHost ? '내 파티' : '참여 중',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                  const Spacer(),
                  Text(
                    '$count/${party.maxMembers}명',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: party.isFull ? AppColors.redIcon : AppColors.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                '${party.departure} → ${party.destination}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '출발: ${party.departureTime}  ·  방장: ${party.hostNick}',
                style: const TextStyle(fontSize: 13, color: AppColors.inkSub),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Text(
                    '자세히 보기',
                    style: TextStyle(fontSize: 13, color: AppColors.muted),
                  ),
                  const Icon(Icons.chevron_right,
                      size: 18, color: AppColors.muted),
                  const Spacer(),
                  if (isMember)
                    IconButton(
                      tooltip: '파티 채팅방',
                      onPressed: onChat,
                      icon: const Icon(Icons.chat_bubble_outline_rounded,
                          color: AppColors.primary),
                    ),
                  const SizedBox(width: 4),
                  _JoinButton(
                    party: party,
                    isHost: isHost,
                    isMember: isMember,
                    busy: busy,
                    onPressed: onToggleJoin,
                    onHostTap: onTap,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _JoinButton extends StatelessWidget {
  const _JoinButton({
    required this.party,
    required this.isHost,
    required this.isMember,
    required this.busy,
    required this.onPressed,
    required this.onHostTap,
  });

  final CarpoolParty party;
  final bool isHost;
  final bool isMember;
  final bool busy;
  final VoidCallback onPressed;
  final VoidCallback onHostTap;

  @override
  Widget build(BuildContext context) {
    if (busy) {
      return const SizedBox(
        width: 96,
        child: Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ),
      );
    }
    if (isHost) {
      // 방장은 참여 취소 대신 세부 화면에서 수정·삭제한다.
      return OutlinedButton(onPressed: onHostTap, child: const Text('관리'));
    }
    if (isMember) {
      return FilledButton(
        style: FilledButton.styleFrom(backgroundColor: AppColors.inkSub),
        onPressed: onPressed,
        child: const Text('참여 취소'),
      );
    }
    return FilledButton(
      onPressed: party.isFull ? null : onPressed,
      child: Text(party.isFull ? '모집 마감' : '동승 참여'),
    );
  }
}
