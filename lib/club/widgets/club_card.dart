import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../app/widgets/hanbat_ui.dart';
import '../club.dart';
import 'leader_badge.dart';

/// 카테고리 진한 색 (글자, 배지용)
Color clubCategoryColor(String category) {
  switch (category) {
    case '운동':
      return const Color(0xFF15803D);
    case '게임':
      return const Color(0xFF6D28D9);
    case '스터디':
      return const Color(0xFF1D4ED8);
    case '공모전':
      return const Color(0xFF0F766E);
    case '자유':
      return const Color(0xFFC2410C);
    default:
      return Colors.blueGrey;
  }
}

/// 카테고리 연한 배경색
Color clubCategoryTint(String category) {
  switch (category) {
    case '운동':
      return AppColors.greenBg;
    case '게임':
      return const Color(0xFFF3EEFF);
    case '스터디':
      return AppColors.blueBg;
    case '공모전':
      return const Color(0xFFE3F5F2);
    case '자유':
      return AppColors.orangeBg;
    default:
      return const Color(0xFFF3F4F6);
  }
}

/// 작은 색상 배지 (카테고리 표시에 사용)
class ClubBadge extends StatelessWidget {
  const ClubBadge({
    super.key,
    required this.text,
    required this.color,
    this.background,
  });

  final String text;
  final Color color;

  /// 없으면 [color]를 연하게 깐다.
  final Color? background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: background ?? color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 12,
          height: 1.3,
        ),
      ),
    );
  }
}

/// 모집중 / 모집 마감 / 조기 마감 / 종료 배지
class ClubStatusBadge extends StatelessWidget {
  const ClubStatusBadge({super.key, required this.club});

  final Club club;

  @override
  Widget build(BuildContext context) {
    if (club.isRecruiting) {
      return const StatusBadge(
        text: '모집중',
        color: Colors.white,
        background: AppColors.coralText,
      );
    }
    return StatusBadge(
      text: club.statusLabel,
      color: AppColors.muted,
      background: const Color(0xFFF3F4F6),
    );
  }
}

/// 소모임 목록의 한 줄 (흰 바탕 목록, 줄 사이는 구분선).
///
///   게임                                   [모집중]
///   🔥 롤 5대5 내전 하실 분 구함 🔥
///   12.7(월) 17:30 · 장소 미정
///   👑 행복한 판다 · 4/6명
class ClubListTile extends StatelessWidget {
  const ClubListTile({
    super.key,
    required this.club,
    required this.uid,
    required this.onTap,
  });

  final Club club;
  final String? uid;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ended = club.isExpired;
    final hot = club.isHot && club.isRecruiting;
    final mine = uid != null && club.creatorId == uid;
    final joined = uid != null && club.participants.contains(uid);
    final place = club.location.isEmpty ? '장소 미정' : club.location;

    return Opacity(
      opacity: ended ? 0.55 : 1,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(club.category,
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: ended
                                    ? AppColors.muted
                                    : clubCategoryColor(club.category))),
                        if (mine || joined) ...[
                          const SizedBox(width: 6),
                          Text(mine ? '내 모임' : '참여 중',
                              style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.navy)),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Semantics(
                      label: hot ? '인기 모임' : null,
                      child: Row(
                        children: [
                          if (hot) ...[
                            const FireIcon(size: 17),
                            const SizedBox(width: 2),
                          ],
                          Flexible(
                            child: Text(
                              club.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                          if (hot) ...[
                            const SizedBox(width: 2),
                            const FireIcon(size: 17),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${club.timeLabel} · $place',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          const TextStyle(fontSize: 14, color: AppColors.inkSub),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const LeaderBadge(compact: true),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            '${club.creatorNickname}${mine ? '(나)' : ''}'
                            ' · ${club.currentMembers}/${club.maxMembers}명',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 13, color: AppColors.muted),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              ClubStatusBadge(club: club),
            ],
          ),
        ),
      ),
    );
  }
}
