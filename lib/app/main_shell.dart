import 'package:flutter/material.dart';

import '../chat/chat_screen.dart';
import '../home/home_screen.dart';
import '../home/more_screen.dart';
import '../schedule/schedule_screen.dart';
import 'app_theme.dart';

/// 하단 탭 번호. 홈 화면에서 특정 탭으로 이동할 때 사용한다.
/// (소모임은 홈의 '모집 중인 소모임'과 전체 메뉴에서, 건물 안내는 전체 메뉴에서 들어간다.)
class AppTab {
  AppTab._();
  static const home = 0;
  static const chat = 1;
  static const schedule = 2;
  static const more = 3;
}

/// 앱의 뼈대: 흰 하단 탭바 + 탭별 화면.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = AppTab.home;

  void _select(int index) => setState(() => _index = index);

  static const _items = [
    _NavItem(Icons.home_outlined, Icons.home_rounded, '홈'),
    _NavItem(Icons.chat_bubble_outline_rounded, Icons.chat_bubble_rounded, '채팅'),
    _NavItem(Icons.calendar_today_outlined, Icons.calendar_today_rounded, '일정'),
    _NavItem(Icons.grid_view_outlined, Icons.grid_view_rounded, '전체'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // IndexedStack: 탭을 바꿔도 각 화면의 스크롤·입력 상태가 유지된다.
      body: IndexedStack(
        index: _index,
        children: [
          HomeScreen(onSelectTab: _select),
          // 채팅 목록 (소모임·카풀·1:1 채팅방이 모두 여기 모인다)
          const ChatScreen(),
          const ScheduleScreen(),
          const MoreScreen(),
        ],
      ),
      bottomNavigationBar: _BottomNavBar(
        items: _items,
        currentIndex: _index,
        onTap: _select,
      ),
    );
  }
}

class _NavItem {
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  const _NavItem(this.icon, this.selectedIcon, this.label);
}

class _BottomNavBar extends StatelessWidget {
  const _BottomNavBar({
    required this.items,
    required this.currentIndex,
    required this.onTap,
  });

  final List<_NavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [BoxShadow(color: Color(0xFFECEDEF), offset: Offset(0, -1))],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: List.generate(items.length, (i) {
              final item = items[i];
              final selected = i == currentIndex;
              final color = selected ? AppColors.navy : AppColors.muted;
              return Expanded(
                child: Semantics(
                  selected: selected,
                  button: true,
                  label: '${item.label} 탭',
                  excludeSemantics: true,
                  child: InkWell(
                    onTap: () => onTap(i),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(selected ? item.selectedIcon : item.icon,
                            color: color, size: 24),
                        const SizedBox(height: 4),
                        Text(
                          item.label,
                          style: TextStyle(
                            color: color,
                            fontSize: 11,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
