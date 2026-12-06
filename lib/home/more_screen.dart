import 'package:flutter/material.dart';

import '../app/app_theme.dart';
import '../app/widgets/hanbat_ui.dart';
import '../building/building_screen.dart';
import '../chat/chat_screen.dart';
import '../club/club_screen.dart';
import '../lost_found/lost_found_screen.dart';
import '../meal/meal_screen.dart';
import '../notifications/notification_bell.dart';
import '../restaurant/restaurant_screen.dart';
import '../roulette/roulette_screen.dart';
import '../schedule/schedule_screen.dart';
import '../shuttle_carpool/shuttle_carpool_screen.dart';

/// 전체 메뉴 탭: 위에 큰 카드 2개(소모임 모집, 분실물), 아래 기능별 묶음 목록.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 12, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: const Text('전체 메뉴',
                          style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.6,
                              color: AppColors.ink)),
                    ),
                  ),
                  const NotificationBell(),
                ],
              ),
            ),

            // 큰 카드 2개
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Row(
                children: [
                  Expanded(
                    child: _BigCard(
                      icon: Icons.groups_rounded,
                      color: AppColors.coralText,
                      background: AppColors.coralBg,
                      title: '소모임 모집',
                      subtitle: '운동·스터디·공모전 함께할 사람',
                      builder: () => const ClubScreen(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _BigCard(
                      icon: Icons.search_rounded,
                      color: AppColors.navy,
                      background: AppColors.navyBg,
                      title: '분실물',
                      subtitle: '분실물 등록 · 찾기',
                      builder: () => const LostFoundScreen(),
                    ),
                  ),
                ],
              ),
            ),

            const _GroupTitle('캠퍼스'),
            _Group(entries: [
              _Entry(Icons.restaurant_rounded, '학식 · 기숙사 식단',
                  AppColors.sandText, AppColors.sandBg, () => const MealScreen()),
              _Entry(Icons.storefront_rounded, '대학가 맛집', AppColors.sandText,
                  AppColors.sandBg, () => const RestaurantScreen()),
              _Entry(Icons.casino_outlined, '메뉴 룰렛', AppColors.sandText,
                  AppColors.sandBg, () => const RouletteScreen()),
              _Entry(Icons.apartment_rounded, '건물 정보', AppColors.navy,
                  AppColors.navyBg, () => const BuildingScreen()),
              _Entry(Icons.calendar_today_rounded, '학사 일정', AppColors.navy,
                  AppColors.navyBg, () => const ScheduleScreen()),
            ]),

            const _GroupTitle('교통'),
            _Group(entries: [
              _Entry(Icons.directions_bus_rounded, '셔틀 · 임차버스 시간표',
                  AppColors.tealText, AppColors.tealBg,
                  () => const ShuttleCarpoolScreen()),
              _Entry(Icons.directions_car_rounded, '카풀 모집', AppColors.tealText,
                  AppColors.tealBg, () => const ShuttleCarpoolScreen()),
            ]),

            const _GroupTitle('소통'),
            _Group(entries: [
              _Entry(Icons.chat_bubble_outline_rounded, '익명 채팅',
                  AppColors.coralText, AppColors.coralBg,
                  () => const ChatScreen()),
            ]),
          ],
        ),
      ),
    );
  }
}

void _open(BuildContext context, Widget Function() builder) {
  Navigator.push(context, MaterialPageRoute(builder: (_) => builder()));
}

class _BigCard extends StatelessWidget {
  const _BigCard({
    required this.icon,
    required this.color,
    required this.background,
    required this.title,
    required this.subtitle,
    required this.builder,
  });

  final IconData icon;
  final Color color;
  final Color background;
  final String title;
  final String subtitle;
  final Widget Function() builder;

  @override
  Widget build(BuildContext context) {
    return WhiteCard(
      margin: EdgeInsets.zero,
      semanticLabel: title,
      onTap: () => _open(context, builder),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SoftIconBox(icon: icon, color: color, background: background, size: 44),
          const SizedBox(height: 14),
          Text(title,
              style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink)),
          const SizedBox(height: 4),
          Text(subtitle,
              maxLines: 2,
              style: const TextStyle(
                  fontSize: 13, height: 1.5, color: AppColors.muted)),
        ],
      ),
    );
  }
}

class _GroupTitle extends StatelessWidget {
  const _GroupTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 10),
      child: Semantics(
        header: true,
        child: Text(text,
            style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.inkSub)),
      ),
    );
  }
}

class _Entry {
  final IconData icon;
  final String title;
  final Color color;
  final Color background;
  final Widget Function() builder;
  const _Entry(this.icon, this.title, this.color, this.background, this.builder);
}

class _Group extends StatelessWidget {
  const _Group({required this.entries});

  final List<_Entry> entries;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              for (final e in entries)
                InkWell(
                  onTap: () => _open(context, e.builder),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: SizedBox(
                      height: 60,
                      child: Row(
                        children: [
                          SoftIconBox(
                              icon: e.icon,
                              color: e.color,
                              background: e.background),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(e.title,
                                style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.ink)),
                          ),
                          const Icon(Icons.chevron_right_rounded,
                              color: Color(0xFF9CA3AF)),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
