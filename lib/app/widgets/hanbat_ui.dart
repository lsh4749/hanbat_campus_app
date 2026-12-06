import 'package:flutter/material.dart';

import '../app_theme.dart';

/// 새 디자인(연회색 배경 + 흰 카드)에서 여러 화면이 같이 쓰는 작은 위젯들.

/// "한밭 라이프" 글자 옆의 로고 마크: 한밭대 로고 4색 사각형을 살짝 기울여 놓는다.
/// (학교 공식 로고가 아니라 색만 빌린 앱 마크)
class HanbatMark extends StatelessWidget {
  const HanbatMark({super.key, this.size = 22});

  final double size;

  @override
  Widget build(BuildContext context) {
    final cell = (size - 2) / 2;
    Widget box(Color c) => Container(
          width: cell,
          height: cell,
          decoration: BoxDecoration(
            color: c,
            borderRadius: BorderRadius.circular(2),
          ),
        );
    return ExcludeSemantics(
      child: Transform.rotate(
        angle: -0.21, // 약 -12도
        child: SizedBox(
          width: size,
          height: size,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [box(AppColors.coral), box(AppColors.sand)],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [box(AppColors.navy), box(AppColors.teal)],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 섹션 제목 줄: 왼쪽 굵은 제목, 오른쪽 "전체보기 ›" 같은 링크.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
    this.padding = const EdgeInsets.fromLTRB(24, 28, 16, 10),
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(title,
                  style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink)),
            ),
          ),
          if (actionLabel != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.muted,
                minimumSize: const Size(44, 36),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                textStyle:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
              ),
              child: Text('$actionLabel ›'),
            ),
        ],
      ),
    );
  }
}

/// 흰 둥근 카드. [onTap]이 있으면 누를 수 있다.
class WhiteCard extends StatelessWidget {
  const WhiteCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(18),
    this.margin = const EdgeInsets.symmetric(horizontal: 20),
    this.color = Colors.white,
    this.radius = 22,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final Color color;
  final double radius;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin,
      child: Semantics(
        button: onTap != null,
        label: semanticLabel,
        child: Material(
          color: color,
          borderRadius: BorderRadius.circular(radius),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// 연한 색 바탕의 둥근 아이콘 상자 (목록·카드 왼쪽)
class SoftIconBox extends StatelessWidget {
  const SoftIconBox({
    super.key,
    required this.icon,
    required this.color,
    required this.background,
    this.size = 40,
  });

  final IconData icon;
  final Color color;
  final Color background;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(icon, color: color, size: size * 0.55),
    );
  }
}

/// 인기 모임 불꽃: 바깥은 코랄, 아래쪽 심지는 밝은 샌드색으로 물든다.
class FireIcon extends StatelessWidget {
  const FireIcon({super.key, this.size = 16});

  final double size;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (rect) => const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.coral, AppColors.coral, AppColors.sandLight],
          stops: [0, 0.55, 1],
        ).createShader(rect),
        child: Icon(Icons.local_fire_department_rounded, size: size),
      ),
    );
  }
}

/// 상태 배지 (모집중, 마감, 종료 …)
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.text,
    required this.color,
    required this.background,
  });

  final String text;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(text,
          style: TextStyle(
              fontSize: 12, fontWeight: FontWeight.w700, color: color)),
    );
  }
}
