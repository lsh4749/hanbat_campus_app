import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/app_theme.dart';
import '../../app/widgets/hanbat_ui.dart';
import '../../lost_found/lost_found_screen.dart';
import '../../meal/meal_data.dart';
import '../../meal/meal_screen.dart';
import '../../roulette/roulette_screen.dart';
import '../../shuttle_carpool/commuter_bus_data.dart';
import '../../shuttle_carpool/shuttle_carpool_screen.dart';
import 'roulette_wheel.dart';

void _push(BuildContext context, Widget screen) {
  Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
}

// ===========================================================================
// 오늘의 식단 + 원터치 리뷰
// - 위쪽 [학식 | 기숙사] 버튼으로 같은 자리에서 식단을 바꿔 본다. 마지막 선택은 기억한다.
//   (처음엔 오늘 학식이 있으면 학식, 없으면 기숙사)
// - 누르면 고른 쪽 탭으로 식단 상세 화면(MealScreen)이 열린다.
// - 데이터: assets/data/meals.json (tools/crawl_meals.py로 갱신, 담당: 임경중)
// - 원터치 리뷰는 휴대폰에 저장해서 앱을 다시 켜도 내가 누른 평가가 남는다 (최근 60개).
// ===========================================================================
class MealTile extends StatefulWidget {
  const MealTile({super.key});

  @override
  State<MealTile> createState() => _MealTileState();
}

enum MealReview { good, soso, bad }

/// 타일에 그릴 내용 한 묶음
class _MealView {
  const _MealView({
    required this.label,
    required this.menu,
    this.sides = '',
    this.reviewKey,
  });

  final String label;
  final String menu;
  final String sides;

  /// 리뷰를 남길 수 있는 끼니면 '식당_날짜_끼니', 아니면 null
  final String? reviewKey;
}

class _MealTileState extends State<MealTile> {
  static const _prefKey = 'home_meal_source';
  static const _reviewsKey = 'home_meal_reviews';
  static const _maxReviews = 60;

  // 학생식당 중식(백반) 운영 시간: assets/data/meal_info.json 기준 11:30 ~ 13:30
  static const _lunchEnd = (hour: 13, minute: 30);

  late final Future<WeeklyMeals> _future = MealRepository.instance.loadMeals();

  /// 사용자가 마지막으로 고른 식당 (한 번도 안 골랐으면 null → 자동)
  MealSource? _saved;

  /// 리뷰는 식당·날짜·끼니별로 따로 기억 (SharedPreferences에 저장)
  final Map<String, MealReview> _reviews = {};

  static const _labels = {
    MealReview.good: '맛있어요',
    MealReview.soso: '보통이에요',
    MealReview.bad: '아쉬워요',
  };

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      if (!mounted) return;
      final v = prefs.getString(_prefKey);
      setState(() {
        if (v != null) {
          _saved = v == MealSource.dorm.name
              ? MealSource.dorm
              : MealSource.cafeteria;
        }
        _reviews.addAll(_decodeReviews(prefs.getString(_reviewsKey)));
      });
    });
  }

  Future<void> _selectSource(MealSource source) async {
    setState(() => _saved = source);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, source.name);
  }

  void _onReview(String key, MealReview review) {
    setState(() {
      if (_reviews[key] == review) {
        _reviews.remove(key);
      } else {
        _reviews.remove(key); // 다시 넣어서 가장 최근 항목으로
        _reviews[key] = review;
      }
      // 오래된 리뷰부터 지워서 저장 크기를 제한 (Map은 넣은 순서를 기억한다)
      while (_reviews.length > _maxReviews) {
        _reviews.remove(_reviews.keys.first);
      }
    });
    _saveReviews();
  }

  Future<void> _saveReviews() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_reviewsKey,
        jsonEncode(_reviews.map((k, v) => MapEntry(k, v.name))));
  }

  static Map<String, MealReview> _decodeReviews(String? raw) {
    if (raw == null) return {};
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return {
        for (final e in map.entries)
          if (MealReview.values.any((r) => r.name == e.value))
            e.key: MealReview.values.byName(e.value as String),
      };
    } catch (_) {
      return {}; // 저장 형식이 깨졌으면 무시
    }
  }

  MealSource _effectiveSource(WeeklyMeals? meals, DateTime now) {
    if (_saved != null) return _saved!;
    final hasLunch = meals?.cafeteriaOn(now)?[MealTime.lunch] != null;
    return hasLunch ? MealSource.cafeteria : MealSource.dorm;
  }

  _MealView _cafeteriaView(WeeklyMeals meals, DateTime now) {
    final lunch = meals.cafeteriaOn(now)?[MealTime.lunch];
    if (lunch == null) {
      // 오늘 쉬는 날이면 다음 운영일 식단을 미리 보여준다 (리뷰는 당일만).
      for (var i = 1; i <= 7; i++) {
        final day = now.add(Duration(days: i));
        final next = meals.cafeteriaOn(day)?[MealTime.lunch];
        if (next != null) {
          return _MealView(
            label: '${_dayLabel(day, i)} 학식 미리보기',
            menu: next.mainDish,
            sides: next.sides.take(3).join(' · '),
          );
        }
      }
      return _MealView(
        label: '학생식당',
        menu: '오늘은 학식이 쉬어요',
        sides: now.weekday >= DateTime.saturday
            ? '토·일·공휴일 휴무 · 기숙사 식단을 확인해 보세요'
            : '아직 등록된 식단이 없어요',
      );
    }
    final end = DateTime(
        now.year, now.month, now.day, _lunchEnd.hour, _lunchEnd.minute);
    final ended = now.isAfter(end);
    return _MealView(
      label: ended ? '오늘의 학식 · 중식 · 운영 종료' : '오늘의 학식 · 중식',
      menu: lunch.mainDish,
      sides: lunch.sides.take(3).join(' · '),
      reviewKey: 'cafeteria_${dateKey(now)}_lunch',
    );
  }

  _MealView _dormView(WeeklyMeals meals, DateTime now) {
    final day = meals.dormOn(now);
    if (day == null || day.isEmpty) {
      // 오늘 식단이 없으면 가장 가까운 날의 기숙사 식단을 미리 보여준다.
      for (var i = 1; i <= 7; i++) {
        final d = now.add(Duration(days: i));
        final next = meals.dormOn(d);
        if (next == null || next.isEmpty) continue;
        for (final time in MealTime.values) {
          final menu = next[time];
          if (menu == null) continue;
          return _MealView(
            label: '${_dayLabel(d, i)} 기숙사 ${time.label} 미리보기',
            menu: menu.mainDish,
            sides: menu.sides.take(3).join(' · '),
          );
        }
      }
      return const _MealView(
        label: '기숙사',
        menu: '오늘 기숙사 식단이 없어요',
        sides: '아직 등록된 식단이 없어요',
      );
    }
    // 지금 시간에 맞는 끼니 (10시 전 아침, 15시 전 점심, 그 뒤 저녁)
    final preferred = now.hour < 10
        ? MealTime.breakfast
        : (now.hour < 15 ? MealTime.lunch : MealTime.dinner);
    for (final time in [preferred, ...MealTime.values]) {
      final menu = day[time];
      if (menu == null) continue;
      return _MealView(
        label: '오늘의 기숙사 식단 · ${time.label}',
        menu: menu.mainDish,
        sides: menu.sides.take(3).join(' · '),
        reviewKey: 'dorm_${dateKey(now)}_${time.name}',
      );
    }
    return const _MealView(label: '기숙사', menu: '오늘 기숙사 식단이 없어요');
  }

  static const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

  /// 미리보기 날짜 이름: 내일 / 12.8(화)
  static String _dayLabel(DateTime day, int offset) => offset == 1
      ? '내일'
      : '${day.month}.${day.day}(${_weekdays[day.weekday - 1]})';

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<WeeklyMeals>(
      future: _future,
      builder: (context, snapshot) {
        final now = DateTime.now();
        final meals = snapshot.data;
        final source = _effectiveSource(meals, now);

        final _MealView view;
        if (snapshot.hasError) {
          view = const _MealView(
              label: '오늘의 식단',
              menu: '식단을 불러오지 못했어요',
              sides: '잠시 후 다시 확인해 주세요.');
        } else if (meals == null) {
          view = const _MealView(label: '오늘의 식단', menu: '불러오는 중…');
        } else {
          view = source == MealSource.cafeteria
              ? _cafeteriaView(meals, now)
              : _dormView(meals, now);
        }
        final key = view.reviewKey;
        final picked = key == null ? null : _reviews[key];

        return WhiteCard(
          semanticLabel: '식단 자세히 보기',
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
          onTap: () => _push(
            context,
            MealScreen(initialTab: source == MealSource.dorm ? 1 : 0),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // [학식 | 기숙사] 전환 + 지금 보여주는 끼니
              Row(
                children: [
                  _SourceToggle(source: source, onChanged: _selectSource),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(view.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: const TextStyle(
                            fontSize: 13, color: AppColors.muted)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(view.menu,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.5,
                      color: AppColors.ink)),
              if (view.sides.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(view.sides,
                    style: const TextStyle(
                        fontSize: 14, height: 1.5, color: AppColors.inkSub)),
              ],
              if (key != null) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    for (final review in MealReview.values) ...[
                      if (review != MealReview.good) const SizedBox(width: 8),
                      Expanded(
                          child: _reviewButton(
                              review, picked == review, () => _onReview(key, review))),
                    ],
                  ],
                ),
                if (picked != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    '"${_labels[picked]}" 평가가 반영됐어요. 한 번 더 누르면 취소돼요.',
                    style: const TextStyle(fontSize: 12, color: AppColors.muted),
                  ),
                ],
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _reviewButton(MealReview review, bool on, VoidCallback onTap) {
    return Semantics(
      selected: on,
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(44),
          backgroundColor: on ? AppColors.sandBg : Colors.white,
          foregroundColor: on ? AppColors.sandText : AppColors.inkSub,
          side: BorderSide(
              color: on ? AppColors.sand : AppColors.line, width: 1.5),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: TextStyle(
              fontSize: 13, fontWeight: on ? FontWeight.w700 : FontWeight.w500),
          padding: EdgeInsets.zero,
        ),
        child: Text(_labels[review]!),
      ),
    );
  }
}

/// [학식 | 기숙사] 전환 버튼 (고른 쪽이 샌드색)
class _SourceToggle extends StatelessWidget {
  const _SourceToggle({required this.source, required this.onChanged});

  final MealSource source;
  final ValueChanged<MealSource> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _option('학식', MealSource.cafeteria),
          _option('기숙사', MealSource.dorm),
        ],
      ),
    );
  }

  Widget _option(String label, MealSource value) {
    final on = source == value;
    return Semantics(
      selected: on,
      button: true,
      label: '$label 식단 보기',
      excludeSemantics: true,
      child: Material(
        color: on ? AppColors.sandText : Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => onChanged(value),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 32),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.3,
                  fontWeight: on ? FontWeight.w800 : FontWeight.w600,
                  color: on ? Colors.white : AppColors.inkSub,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ===========================================================================
// 메뉴 추천 룰렛: 누르면 큰 룰렛 화면으로 이동 (룰렛 판이 Hero로 커지며 이어짐)
// ===========================================================================
class RouletteTile extends StatelessWidget {
  const RouletteTile({super.key});

  @override
  Widget build(BuildContext context) {
    return WhiteCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.all(16),
      semanticLabel: '메뉴 추천 룰렛 열기',
      onTap: () => _push(context, const RouletteScreen()),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('메뉴 룰렛',
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink)),
              ),
              Icon(Icons.chevron_right_rounded, color: Color(0xFF9CA3AF)),
            ],
          ),
          Expanded(
            child: Center(
              child: Hero(
                tag: RouletteScreen.heroTag,
                child: RouletteWheel(size: 104),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ===========================================================================
// 셔틀 · 카풀 (누르면 셔틀·카풀 화면, 카풀은 그 안의 탭에서 확인)
// - 임차버스 탭에서 고른 노선과 "내 정류장" 기준으로 다음 승차까지 남은 시간을 보여준다.
//   내 정류장을 안 골랐으면 그 노선의 첫 정류장 기준.
// - 데이터: assets/data/commuter_bus.json (담당: 김명재)
// ===========================================================================
class ShuttleTile extends StatefulWidget {
  const ShuttleTile({super.key});

  @override
  State<ShuttleTile> createState() => _ShuttleTileState();
}

class _ShuttleTileState extends State<ShuttleTile> {
  CommuterBusInfo? _info;
  SharedPreferences? _prefs;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _load();
    // 남은 시간이 줄어들고, 임차버스 탭에서 바꾼 내 정류장도 반영되도록 30초마다 다시 그린다.
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final info = await CommuterBusRepository.instance.load();
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _info = info;
        _prefs = prefs;
      });
    } catch (e) {
      debugPrint('임차버스 정보 불러오기 실패: $e');
    }
  }

  Future<void> _open() async {
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => const ShuttleCarpoolScreen()));
    // 돌아오면 바로 바뀐 내 정류장을 반영한다.
    if (mounted) setState(() {});
  }

  /// (큰 글씨, 아래 한 줄)
  // [핵심 기능] 셔틀 · 내 정류장 다음 버스까지 남은 시간 (담당: 김명재)
  // 임차버스 탭에서 고른 노선·정류장의 승차 시각과 지금 시각의 차이(분)를 계산한다.
  // 평일 운행 전이면 "N분 후", 이미 지났거나 주말이면 다음 운행일(내일/월요일)을 보여준다.
  (String, String) _message() {
    final info = _info;
    if (info == null || info.morningRoutes.isEmpty) {
      return ('임차버스', '노선·시간표 보기 ›');
    }

    final routes = info.morningRoutes;
    final savedRoute = _prefs?.getString(CommuterBusRepository.routePrefKey);
    final route = routes.firstWhere(
      (r) => r.id == savedRoute,
      orElse: () => routes.first,
    );

    // 내 정류장 → 없으면 시각이 있는 첫 정류장
    final savedIndex =
        _prefs?.getInt('${CommuterBusRepository.stopPrefKeyPrefix}${route.id}');
    MorningStop? stop;
    if (savedIndex != null &&
        savedIndex < route.stops.length &&
        route.stops[savedIndex].minutes != null) {
      stop = route.stops[savedIndex];
    } else {
      for (final s in route.stops) {
        if (s.minutes != null) {
          stop = s;
          break;
        }
      }
    }
    final stopMin = stop?.minutes;
    if (stop == null || stopMin == null) {
      return (route.name, '노선·시간표 보기 ›');
    }

    final sub = '${route.name} · ${stop.name}';
    final now = DateTime.now();
    final weekday = now.weekday <= DateTime.friday;
    // 시각을 "자정부터 센 분"으로 바꿔 두면 뺄셈 한 번으로 남은 시간을 구할 수 있다.
    final diff = stopMin - (now.hour * 60 + now.minute);

    if (weekday && diff > 0) {
      return ('${_duration(diff)} 후', '$sub ${stop.time}');
    }
    if (weekday && diff == 0) return ('곧 도착', '$sub ${stop.time}');

    // 오늘 버스가 지났거나 주말이면 다음 운행일
    final nextDay = now.weekday >= DateTime.friday ? '월요일' : '내일';
    return ('$nextDay ${stop.time}', sub);
  }

  static String _duration(int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h == 0) return '$m분';
    if (m == 0) return '$h시간';
    return '$h시간 $m분';
  }

  @override
  Widget build(BuildContext context) {
    final (headline, detail) = _message();
    return WhiteCard(
      color: AppColors.tealDeep,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      semanticLabel: '임차버스 $headline, $detail. 셔틀버스와 카풀 보기',
      onTap: _open,
      child: Row(
        children: [
          const SoftIconBox(
            icon: Icons.directions_bus_rounded,
            color: Colors.white,
            background: AppColors.teal,
            size: 48,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 13, color: AppColors.tealOnDeep)),
                const SizedBox(height: 2),
                // "1시간 25분 후"처럼 길어져도 카드 폭 안에 들어가도록 줄인다.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(headline,
                      maxLines: 1,
                      style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.5,
                          color: Colors.white)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(999),
            ),
            child: const Text('내 정류장',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.tealDeep)),
          ),
        ],
      ),
    );
  }
}

// ===========================================================================
// 분실물 찾기
// ===========================================================================
class LostFoundTile extends StatelessWidget {
  const LostFoundTile({super.key});

  @override
  Widget build(BuildContext context) {
    return WhiteCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      radius: 20,
      semanticLabel: '분실물 찾기',
      onTap: () => _push(context, const LostFoundScreen()),
      child: const Row(
        children: [
          SoftIconBox(
            icon: Icons.search_rounded,
            color: AppColors.navy,
            background: AppColors.navyBg,
          ),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('분실물 찾기',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink)),
                SizedBox(height: 2),
                Text('잃어버린 물건을 등록하고 찾아요',
                    style: TextStyle(fontSize: 13, color: AppColors.muted)),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: Color(0xFF9CA3AF)),
        ],
      ),
    );
  }
}
