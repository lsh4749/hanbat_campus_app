import 'package:flutter/material.dart';

import '../app/app_theme.dart';
import '../app/main_shell.dart';
import '../app/widgets/hanbat_ui.dart';
import '../club/club_screen.dart';
import '../meal/meal_screen.dart';
import '../notifications/notification_bell.dart';
import '../schedule/widgets/schedule_preview_card.dart';
import '../shuttle_carpool/shuttle_carpool_screen.dart';
import '../club/widgets/club_preview_card.dart';
import 'widgets/home_tiles.dart';

/// 메인 홈: 연회색 배경 + 흰 카드 (섹션 제목 + 전체보기).
///
///   한밭 라이프                     [종]
///   12월 6일 일요일
///   오늘의 식단 ............ 전체보기 ›
///   [ 학식 | 기숙사 · 메뉴 · 원터치 리뷰 ]
///   [ 메뉴 룰렛 ] [ 학사일정 D-day ]
///   교통 ..................... 시간표 ›
///   [ 임차버스 다음 시간 (내 정류장) ]
///   모집 중인 소모임 ........ 전체보기 ›
///   [ 소모임 2개 (인기 모임은 불꽃) ]
///   [ 분실물 찾기 ]
///
/// 각 타일은 담당 기능 폴더(또는 home/widgets/home_tiles.dart)에 있어요.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, this.onSelectTab});

  /// 하단 탭 전환 (MainShell에서 넘겨줌). 없으면 각 타일이 화면을 새로 연다.
  final ValueChanged<int>? onSelectTab;

  static const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

  void _push(BuildContext context, Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final dateText =
        '${now.month}월 ${now.day}일 ${_weekdays[now.weekday - 1]}요일';

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            // 헤더: 마크 + 앱 이름 + 알림 종
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 0),
              child: Row(
                children: [
                  const HanbatMark(),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text('한밭 라이프',
                        style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.6,
                            color: AppColors.ink)),
                  ),
                  // 새 소모임·분실물·채팅, 내 모임 참여, 일정 하루 전 알림
                  const NotificationBell(),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
              child: Text(dateText,
                  style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: AppColors.navy)),
            ),

            SectionHeader(
              title: '오늘의 식단',
              actionLabel: '전체보기',
              padding: const EdgeInsets.fromLTRB(24, 20, 16, 10),
              onAction: () => _push(context, const MealScreen()),
            ),
            const MealTile(),

            // 메뉴 룰렛 | 학사일정
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: _TileRow(
                height: 190,
                left: const RouletteTile(),
                right: SchedulePreviewCard(
                  onOpen: onSelectTab == null
                      ? null
                      : () => onSelectTab!(AppTab.schedule),
                ),
              ),
            ),

            SectionHeader(
              title: '교통',
              actionLabel: '시간표',
              onAction: () => _push(context, const ShuttleCarpoolScreen()),
            ),
            const ShuttleTile(),

            SectionHeader(
              title: '모집 중인 소모임',
              actionLabel: '전체보기',
              onAction: () => _push(context, const ClubScreen()),
            ),
            const ClubPreviewCard(),
            const SizedBox(height: 10),
            const LostFoundTile(),
          ],
        ),
      ),
    );
  }
}

/// 같은 높이의 카드 두 개를 나란히 놓는 줄
class _TileRow extends StatelessWidget {
  const _TileRow({
    required this.height,
    required this.left,
    required this.right,
  });

  final double height;
  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) {
    // 글자 크기를 키운 기기에서도 내용이 잘리지 않도록 높이를 같이 늘린다.
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.4);
    return SizedBox(
      height: height * scale,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: left),
          const SizedBox(width: 10),
          Expanded(child: right),
        ],
      ),
    );
  }
}
