import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/app_theme.dart';
import 'carpool_party.dart';
import 'carpool_party_form.dart';

/// 카풀·동승 파티 세부 정보: 경로, 출발 시간, 인원, 참여자, 메모,
/// 그리고 참여/취소와 파티 채팅방 입장.
class CarpoolDetailScreen extends StatefulWidget {
  const CarpoolDetailScreen({
    super.key,
    required this.partyId,
    required this.userId,
    required this.nickname,
  });

  final String partyId;
  final String userId;
  final String nickname;

  @override
  State<CarpoolDetailScreen> createState() => _CarpoolDetailScreenState();
}

class _CarpoolDetailScreenState extends State<CarpoolDetailScreen> {
  late final Stream<CarpoolParty?> _stream =
      CarpoolRepository.instance.watch(widget.partyId);
  bool _busy = false;

  Future<void> _toggleJoin(CarpoolParty party) async {
    setState(() => _busy = true);
    final result = await CarpoolRepository.instance.toggleJoin(
      party,
      userId: widget.userId,
      nickname: widget.nickname,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    showJoinResult(context, result, party);
  }

  Future<void> _delete(CarpoolParty party) async {
    if (!await confirmDeleteParty(context)) return;
    await CarpoolRepository.instance.delete(party);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('파티를 삭제했어요.')));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<CarpoolParty?>(
      stream: _stream,
      builder: (context, snapshot) {
        final party = snapshot.data;
        final loading = snapshot.connectionState == ConnectionState.waiting;
        final isHost = party?.isHost(widget.userId) ?? false;

        return Scaffold(
          appBar: AppBar(
            title: const Text('동승 파티 정보'),
            actions: [
              if (party != null && isHost) ...[
                IconButton(
                  tooltip: '수정',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => showCarpoolPartyForm(
                    context,
                    existing: party,
                    userId: widget.userId,
                    nickname: widget.nickname,
                  ),
                ),
                IconButton(
                  tooltip: '삭제',
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  onPressed: () => _delete(party),
                ),
              ],
            ],
          ),
          body: loading
              ? const Center(child: CircularProgressIndicator())
              : party == null
                  ? const Center(child: Text('삭제되었거나 찾을 수 없는 파티예요.'))
                  : _Body(party: party, userId: widget.userId),
          bottomNavigationBar: party == null
              ? null
              : _BottomActions(
                  party: party,
                  userId: widget.userId,
                  busy: _busy,
                  onToggleJoin: () => _toggleJoin(party),
                ),
        );
      },
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.party, required this.userId});

  final CarpoolParty party;
  final String userId;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isMember = party.isMember(userId);
    final count = party.memberIds.length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        if (isMember)
          _Banner(
            icon: Icons.check_circle,
            color: AppColors.greenInk,
            background: AppColors.greenBg,
            text: party.isHost(userId)
                ? '내가 만든 파티예요. 채팅방에서 참여자와 이야기해 보세요.'
                : '참여 중인 파티예요. 채팅방에서 합류 위치를 정해 보세요.',
          )
        else if (party.isFull)
          const _Banner(
            icon: Icons.block,
            color: AppColors.redInk,
            background: AppColors.redBg,
            text: '정원이 다 찬 파티예요.',
          ),

        // 종류 + 경로
        Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _TypeBadge(isCar: party.isCar, label: party.typeLabel),
                const SizedBox(height: 14),
                _RoutePoint(
                  icon: Icons.trip_origin,
                  color: AppColors.primary,
                  label: '출발',
                  place: party.departure,
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 11),
                  child: Container(width: 2, height: 18, color: AppColors.line),
                ),
                _RoutePoint(
                  icon: Icons.place,
                  color: AppColors.coral,
                  label: '도착',
                  place: party.destination,
                ),
              ],
            ),
          ),
        ),

        // 시간 · 인원 · 방장
        Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                _InfoRow(
                  icon: Icons.schedule,
                  label: '출발 시간',
                  value: party.departureTime.isEmpty ? '정하지 않음' : party.departureTime,
                ),
                _InfoRow(
                  icon: Icons.group_outlined,
                  label: '인원',
                  value: '$count / ${party.maxMembers}명'
                      '${party.isFull ? ' (마감)' : ' · ${party.maxMembers - count}자리 남음'}',
                  bottom: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: party.maxMembers == 0 ? 0 : count / party.maxMembers,
                        minHeight: 6,
                        backgroundColor: AppColors.divider,
                        color: party.isFull ? AppColors.coral : AppColors.primary,
                      ),
                    ),
                  ),
                ),
                _InfoRow(
                  icon: Icons.person_outline,
                  label: '방장',
                  value: party.hostNick,
                ),
                if (party.createdAt != null)
                  _InfoRow(
                    icon: Icons.edit_calendar_outlined,
                    label: '등록',
                    value: _formatDate(party.createdAt!),
                  ),
              ],
            ),
          ),
        ),

        if (party.note.isNotEmpty) ...[
          _SectionTitle(party.isCar ? '차량 정보 · 유류비 안내' : '합류 위치 · 메모'),
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(party.note, style: textTheme.bodyMedium),
            ),
          ),
        ],

        _SectionTitle('참여자 $count명'),
        Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Column(
            children: [
              for (var i = 0; i < party.memberIds.length; i++)
                ListTile(
                  dense: true,
                  leading: CircleAvatar(
                    radius: 16,
                    backgroundColor: AppColors.navyBg,
                    child: Text(
                      party.nickAt(i).isEmpty ? '?' : party.nickAt(i).characters.first,
                      style: const TextStyle(color: AppColors.primary),
                    ),
                  ),
                  title: Text(party.nickAt(i)),
                  trailing: Wrap(
                    spacing: 4,
                    children: [
                      if (party.memberIds[i] == party.hostId)
                        const _SmallTag('방장', AppColors.sandText, AppColors.sandBg),
                      if (party.memberIds[i] == userId)
                        const _SmallTag('나', AppColors.primary, AppColors.navyBg),
                    ],
                  ),
                ),
            ],
          ),
        ),

        if (party.openChatUrl.isNotEmpty && isMember) ...[
          const _SectionTitle('카카오톡 오픈채팅'),
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              leading: const Icon(Icons.link),
              title: Text(party.openChatUrl, maxLines: 1, overflow: TextOverflow.ellipsis),
              trailing: const Icon(Icons.copy, size: 18),
              onTap: () {
                Clipboard.setData(ClipboardData(text: party.openChatUrl));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('오픈채팅 링크를 복사했어요.')),
                );
              },
            ),
          ),
        ],

        if (!isMember)
          Text(
            '참여하면 파티 채팅방에 들어갈 수 있어요.',
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(color: AppColors.muted),
          ),
      ],
    );
  }

  static String _formatDate(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.month}월 ${d.day}일 ${two(d.hour)}:${two(d.minute)}';
  }
}

class _BottomActions extends StatelessWidget {
  const _BottomActions({
    required this.party,
    required this.userId,
    required this.busy,
    required this.onToggleJoin,
  });

  final CarpoolParty party;
  final String userId;
  final bool busy;
  final VoidCallback onToggleJoin;

  @override
  Widget build(BuildContext context) {
    final isHost = party.isHost(userId);
    final isMember = party.isMember(userId);

    final Widget joinButton;
    if (isHost) {
      joinButton = const FilledButton(onPressed: null, child: Text('내가 만든 파티'));
    } else if (isMember) {
      joinButton = FilledButton(
        style: FilledButton.styleFrom(backgroundColor: AppColors.inkSub),
        onPressed: busy ? null : onToggleJoin,
        child: const Text('참여 취소'),
      );
    } else {
      joinButton = FilledButton(
        onPressed: (busy || party.isFull) ? null : onToggleJoin,
        child: Text(party.isFull ? '모집 마감' : '동승 참여하기'),
      );
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Row(
          children: [
            if (isMember) ...[
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 50)),
                  onPressed: () => openCarpoolChat(context, party),
                  icon: const Icon(Icons.chat_bubble_outline_rounded, size: 20),
                  label: const Text('채팅방'),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: SizedBox(
                height: 50,
                child: busy
                    ? const Center(child: CircularProgressIndicator())
                    : joinButton,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.icon,
    required this.color,
    required this.background,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final Color background;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: color, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _TypeBadge extends StatelessWidget {
  const _TypeBadge({required this.isCar, required this.label});

  final bool isCar;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isCar ? AppColors.tealBg : AppColors.sandBg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isCar ? Icons.directions_car : Icons.local_taxi,
            size: 16,
            color: isCar ? AppColors.tealText : AppColors.sandText,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: isCar ? AppColors.tealText : AppColors.sandText,
            ),
          ),
        ],
      ),
    );
  }
}

class _RoutePoint extends StatelessWidget {
  const _RoutePoint({
    required this.icon,
    required this.color,
    required this.label,
    required this.place,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String place;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color, size: 24),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
              Text(
                place,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.bottom,
  });

  final IconData icon;
  final String label;
  final String value;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.muted),
          const SizedBox(width: 10),
          SizedBox(
            width: 64,
            child: Text(label, style: const TextStyle(color: AppColors.muted)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
                ?bottom,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
      child: Text(
        text,
        style: Theme.of(context)
            .textTheme
            .titleSmall
            ?.copyWith(fontWeight: FontWeight.bold),
      ),
    );
  }
}

class _SmallTag extends StatelessWidget {
  const _SmallTag(this.text, this.color, this.background);

  final String text;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color),
      ),
    );
  }
}
