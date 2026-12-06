import 'package:flutter/material.dart';

/// 앱 전체에서 쓰는 색상. 새 화면을 만들 때도 여기 색을 쓰면 디자인이 통일돼요.
class AppColors {
  AppColors._();

  // 기본
  static const primary = Color(0xFF2F6699); // 한밭대 로고 네이비 (기본색)
  static const ink = Color(0xFF111827); // 본문 글씨, 탭바 배경
  static const inkSub = Color(0xFF4B5563); // 보조 글씨
  static const accent = Color(0xFFFFD54F); // 강조 노랑 (D-day, 선택된 탭)
  static const background = Color(0xFFFFFFFF);

  // 남색 타일 위 글씨
  static const onPrimarySub = Color(0xFFC7D7F2);
  static const onPrimaryBody = Color(0xFFDCE6F7);
  static const onAccent = Color(0xFF002A66);

  // 기능별 타일 색 (배경 / 진한 글씨 / 보조 글씨)
  static const orangeBg = Color(0xFFFFF1E6);
  static const orangeInk = Color(0xFF7C2D12);
  static const orangeSub = Color(0xFF9A3412);

  static const blueBg = Color(0xFFE8F1FF);
  static const blueInk = Color(0xFF1E3A8A);

  static const greenBg = Color(0xFFEAF7EE);
  static const greenInk = Color(0xFF14532D);
  static const greenSub = Color(0xFF166534);

  static const redBg = Color(0xFFFDECEC);
  static const redInk = Color(0xFF7F1D1D);
  static const redSub = Color(0xFF991B1B);
  static const redIcon = Color(0xFFB91C1C);

  static const fire = Color(0xFFE2615A); // 인기 모임 불꽃 (로고 코랄)

  // ---- 한밭대 로고 4색 (화면 배경 #F5F6F8 + 흰 카드 스타일) ----
  // 기능별로 색 하나씩: 네이비=기본·일정·분실물, 틸=교통, 코랄=소모임, 샌드=학식.
  // 원래 색(teal, coral, sand)은 밝아서 흰 바탕의 작은 글씨에는 *Text 색을 쓴다.
  static const surface = Color(0xFFF5F6F8); // 홈·목록 화면 배경
  static const line = Color(0xFFE5E7EB); // 테두리
  static const divider = Color(0xFFF0F1F3); // 카드 안 구분선
  static const muted = Color(0xFF6B7280); // 날짜·보조 정보

  static const navy = Color(0xFF2F6699);
  static const navyBg = Color(0xFFE6EEF6);

  static const teal = Color(0xFF0098B8);
  static const tealText = Color(0xFF00758F);
  static const tealBg = Color(0xFFE3F4F8);
  static const tealDeep = Color(0xFF12384F); // 버스 카드 배경
  static const tealOnDeep = Color(0xFFA5D8E6);

  static const coral = Color(0xFFE2615A);
  static const coralText = Color(0xFFB8433C);
  static const coralBg = Color(0xFFFDECEB);

  static const sand = Color(0xFFDFAE72);
  static const sandText = Color(0xFF8A5A1F);
  static const sandBg = Color(0xFFFBF1E2);
  static const sandLight = Color(0xFFF2C27E);
}

/// 앱 전체 테마. 홈 화면(벤토 타일) 디자인을 기준으로 버튼·카드·칩·탭·입력칸 등
/// 기본 위젯 모양을 통일한다. 각 기능 화면이 Card, ChoiceChip, TabBar, FilledButton 같은
/// 기본 위젯을 쓰면 따로 꾸미지 않아도 이 모양으로 보인다.
///
/// 새 화면을 만들 때 참고:
/// - 색은 Colors.teal 같은 기본색 대신 AppColors를 쓰기
/// - 카드 모서리 20, 버튼 14, 칩은 완전히 둥글게
class AppTheme {
  AppTheme._();

  static const _radiusCard = 20.0;
  static const _radiusButton = 14.0;
  static const _surface = Color(0xFFF5F6F8); // 카드 등 연회색 면
  static const _fill = Color(0xFFF3F4F6); // 입력칸·칩 바탕
  static const _line = Color(0xFFE5E7EB); // 테두리·구분선

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: AppColors.primary,
      surface: AppColors.background,
    );
    final base = ThemeData(
      // 앱 전체 글꼴 (pubspec.yaml의 fonts, 파일은 assets/fonts/)
      fontFamily: 'Pretendard',
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.background,
      useMaterial3: true,
    );

    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(_radiusButton),
    );
    const buttonText = TextStyle(fontSize: 15, fontWeight: FontWeight.w700);

    return base.copyWith(
      // 글꼴: Pretendard 파일을 앱에 직접 넣어서 웹·안드로이드·iOS 모두 같은 글꼴로 보인다.
      // (google_fonts 패키지는 현재 Flutter 버전의 material_ui와 타입이 충돌해서 사용하지 않음)

      // 상단 바: 흰 바탕, 가운데 제목(18), 스크롤해도 색이 안 바뀜
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontFamily: 'Pretendard',
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: AppColors.ink,
        ),
      ),

      // 카드: 흰 바탕 + 연한 테두리, 그림자 없음 (새 디자인)
      cardTheme: CardThemeData(
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_radiusCard),
          side: const BorderSide(color: _line),
        ),
      ),

      // 칩(필터 버튼): 흰 알약 + 회색 테두리, 선택되면 네이비 테두리·글씨 (PillChip과 같은 모양)
      chipTheme: ChipThemeData(
        backgroundColor: Colors.white,
        selectedColor: Colors.white,
        disabledColor: _fill,
        side: WidgetStateBorderSide.resolveWith(
          (states) => BorderSide(
            color: states.contains(WidgetState.selected)
                ? AppColors.navy
                : _line,
            width: 1.5,
          ),
        ),
        shape: const StadiumBorder(),
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        labelPadding: const EdgeInsets.symmetric(horizontal: 4),
        labelStyle: TextStyle(
          fontSize: 14,
          height: 1.3,
          fontWeight: FontWeight.w500,
          color: WidgetStateColor.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? AppColors.navy
                : AppColors.inkSub,
          ),
        ),
        secondaryLabelStyle: const TextStyle(
          fontSize: 14,
          height: 1.3,
          fontWeight: FontWeight.w700,
          color: AppColors.navy,
        ),
        iconTheme: const IconThemeData(size: 18, color: AppColors.inkSub),
      ),

      // 탭: 남색 굵은 글씨 + 남색 밑줄
      tabBarTheme: const TabBarThemeData(
        labelColor: AppColors.primary,
        unselectedLabelColor: AppColors.inkSub,
        indicatorColor: AppColors.primary,
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: _line,
        labelStyle: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
        unselectedLabelStyle: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),

      // 버튼: 남색 꽉 찬 버튼(높이 48, 모서리 14)이 기본
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: _line,
          disabledForegroundColor: AppColors.inkSub,
          minimumSize: const Size(0, 48),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(0, 48),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.ink,
          side: const BorderSide(color: _line),
          minimumSize: const Size(0, 48),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          shape: buttonShape,
        ),
      ),

      // 떠 있는 + 버튼: 네이비 알약
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        elevation: 3,
        shape: StadiumBorder(),
      ),

      // 입력칸: 흰 바탕 + 회색 테두리, 누르면 네이비 테두리
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        labelStyle: const TextStyle(color: AppColors.inkSub),
        hintStyle: const TextStyle(color: Color(0xFF9CA3AF)),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_radiusButton),
          borderSide: const BorderSide(color: _line, width: 1.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_radiusButton),
          borderSide: const BorderSide(color: _line, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_radiusButton),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
      ),

      // 팝업 창: 흰 바탕, 모서리 24
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w900,
          color: AppColors.ink,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),

      // 목록 한 줄
      listTileTheme: ListTileThemeData(
        iconColor: AppColors.inkSub,
        titleTextStyle: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: AppColors.ink,
        ),
        subtitleTextStyle: const TextStyle(
          fontSize: 13,
          color: AppColors.inkSub,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),

      // 하단 알림 메시지: 검은 둥근 상자로 떠서 보임
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.ink,
        contentTextStyle: const TextStyle(fontSize: 14, color: Colors.white),
        actionTextColor: AppColors.accent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),

      dividerTheme: const DividerThemeData(
        color: Color(0xFFEEF0F3),
        thickness: 1,
        space: 1,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.primary,
      ),
    );
  }
}
