import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../app/widgets/hanbat_ui.dart';
import '../club.dart';
import '../club_repository.dart';
import '../club_screen.dart';
import 'club_card.dart';

/// 홈 화면의 "모집 중인 소모임" 카드.
/// Firestore에서 지금 모집 중인 최신 글을 최대 2개 보여주고,
/// 정원의 50%를 넘은 모임은 제목 양옆에 불꽃을 붙여 인기 모임임을 강조한다.
class ClubPreviewCard extends StatefulWidget {
  const ClubPreviewCard({super.key, this.onOpen});

  /// 눌렀을 때 동작. 없으면 소모임 화면을 새로 연다.
  final VoidCallback? onOpen;

  @override
  State<ClubPreviewCard> createState() => _ClubPreviewCardState();
}

class _ClubPreviewCardState extends State<ClubPreviewCard> {
  // 빌드할 때마다 새 구독이 생기지 않도록 스트림을 한 번만 만든다.
  late final Stream<List<Club>> _stream =
      ClubRepository().watchRecruiting(limit: 2);

  void _open() {
    if (widget.onOpen != null) {
      widget.onOpen!();
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ClubScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return WhiteCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      semanticLabel: '모집 중인 소모임 전체보기',
      onTap: _open,
      child: StreamBuilder<List<Club>>(
        stream: _stream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const _Message('모집글을 불러오지 못했어요.');
          }
          if (!snapshot.hasData) {
            return const SizedBox(
              height: 64,
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            );
          }
          final clubs = snapshot.data!;
          if (clubs.isEmpty) {
            return const _Message('지금 모집 중인 모임이 없어요. 첫 모임을 만들어보세요!');
          }
          return Column(
            children: [
              for (var i = 0; i < clubs.length; i++) ...[
                if (i > 0) const Divider(height: 1, color: AppColors.divider),
                _ClubRow(club: clubs[i]),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _ClubRow extends StatelessWidget {
  const _ClubRow({required this.club});

  final Club club;

  @override
  Widget build(BuildContext context) {
    final hot = club.isHot;
    final place = club.location.isEmpty ? '장소 미정' : club.location;
    return Semantics(
      label: hot ? '인기 모임' : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            ClubBadge(
              text: club.category,
              color: clubCategoryColor(club.category),
              background: clubCategoryTint(club.category),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 제목이 길면 말줄임표로 줄이되, 양옆 불꽃은 항상 보이게 한다.
                  Row(
                    children: [
                      if (hot) ...[const FireIcon(size: 16), const SizedBox(width: 2)],
                      Flexible(
                        child: Text(
                          club.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      if (hot) ...[const SizedBox(width: 2), const FireIcon(size: 16)],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${club.timeLabel} · $place',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, color: AppColors.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${club.currentMembers}/${club.maxMembers}',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: hot ? AppColors.coralText : AppColors.inkSub,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Text(text,
          style: const TextStyle(fontSize: 13, color: AppColors.muted)),
    );
  }
}
