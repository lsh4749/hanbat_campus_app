import 'package:flutter/material.dart';

import '../app_theme.dart';

/// 화면 위쪽 제목 줄 (새 디자인).
///
/// - 다른 화면에서 열린 경우(뒤로 갈 수 있을 때):
///     [<]          가운데 제목(18)          [오른쪽 버튼]
/// - 하단 탭의 첫 화면일 때:
///     큰 제목(24)                            [오른쪽 버튼]
///
/// [subtitle]은 예전 큰 제목 헤더와 호환하려고 남겨 둔 값이라 지금은 표시하지 않는다.
/// 사용 예)
///   AppPageHeader(title: '대학가 맛집')
class AppPageHeader extends StatelessWidget {
  const AppPageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;

  /// 오른쪽 끝에 놓을 위젯 (예: 검색 버튼, 알림 버튼)
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.canPop(context);
    if (!canPop) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 12, 8),
        child: SizedBox(
          height: 44,
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.6,
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            SizedBox(
              width: 48,
              child: IconButton(
                tooltip: '뒤로',
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 22),
                color: AppColors.ink,
                onPressed: () => Navigator.maybePop(context),
              ),
            ),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
              ),
            ),
            SizedBox(
              width: 48,
              child: trailing == null ? null : Center(child: trailing),
            ),
          ],
        ),
      ),
    );
  }
}

/// 헤더 오른쪽에 놓는 아이콘 버튼 (검색 등)
class AppHeaderIconButton extends StatelessWidget {
  const AppHeaderIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      color: AppColors.ink,
      icon: Icon(icon),
      onPressed: onPressed,
    );
  }
}
