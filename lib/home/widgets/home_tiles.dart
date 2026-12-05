import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/app_theme.dart';
import '../../app/widgets/bento_tile.dart';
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

        return BentoTile(
          color: AppColors.primary,
          padding: const EdgeInsets.fromLTRB(18, 14, 14, 16),
          semanticLabel: '식단 자세히 보기',
          onTap: () => _push(
            context,
            MealScreen(initialTab: source == MealSource.dorm ? 1 : 0),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // [학식 | 기숙사] 전환 + 전체 식단
              Row(
                children: [
                  _SourceToggle(source: source, onChanged: _selectSource),
                  const Spacer(),
                  const Text('전체 식단',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.onPrimarySub)),
                  const Icon(Icons.chevron_right_rounded,
                      size: 18, color: AppColors.onPrimarySub),
                ],
              ),
              const SizedBox(height: 10),
              Text(view.label,
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.onPrimarySub)),
              const SizedBox(height: 4),
              Text(view.menu,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.8,
                      color: Colors.white)),
              if (view.sides.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(view.sides,
                    style: const TextStyle(
                        fontSize: 14, color: AppColors.onPrimaryBody)),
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
                  const SizedBox(height: 10),
                  Text(
                    '"${_labels[picked]}" 평가가 반영됐어요. 한 번 더 누르면 취소돼요.',
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.onPrimaryBody),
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
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          minimumSize: const Size.fromHeight(44),
          backgroundColor:
              on ? AppColors.accent : Colors.white.withValues(alpha: 0.14),
          foregroundColor: on ? AppColors.onAccent : Colors.white,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          padding: EdgeInsets.zero,
        ),
        child: Text(_labels[review]!),
      ),
    );
  }
}

/// 남색 타일 위의 [학식 | 기숙사] 전환 버튼
class _SourceToggle extends StatelessWidget {
  const _SourceToggle({required this.source, required this.onChanged});

  final MealSource source;
  final ValueChanged<MealSource> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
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
        color: on ? Colors.white : Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => onChanged(value),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 34),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.3,
                  fontWeight: on ? FontWeight.w800 : FontWeight.w600,
                  color: on ? AppColors.primary : AppColors.onPrimaryBody,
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
    return BentoTile(
      color: AppColors.orangeBg,
      semanticLabel: '메뉴 추천 룰렛 열기',
      onTap: () => _push(context, const RouletteScreen()),
      child: const Stack(
        // 룰렛이 위쪽 여백까지 살짝 올라가도록 잘라내지 않는다.
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: -10,
            right: 4,
            child: Hero(
              tag: RouletteScreen.heroTag,
              child: RouletteWheel(size: 84),
            ),
          ),
          Align(
            alignment: Alignment.bottomLeft,
            child: Text('메뉴 추천 룰렛',
                style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: AppColors.orangeInk)),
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
    return BentoTile(
      color: AppColors.blueBg,
      semanticLabel: '임차버스 $headline, $detail. 셔틀버스와 카풀 보기',
      onTap: _open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const TileIconBox(
                  icon: Icons.directions_bus_rounded, color: AppColors.primary),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text('셔틀 · 카풀',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.blueInk)),
              ),
            ],
          ),
          const Spacer(),
          // "1시간 25분 후"처럼 길어져도 타일 폭 안에 들어가도록 줄인다.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(headline,
                maxLines: 1,
                style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.6,
                    color: AppColors.primary)),
          ),
          Text(detail,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: AppColors.blueInk)),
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
    return BentoTile(
      color: AppColors.redBg,
      semanticLabel: '분실물 찾기',
      onTap: () => _push(context, const LostFoundScreen()),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TileIconBox(icon: Icons.search_rounded, color: AppColors.redIcon),
          Spacer(),
          Text('분실물 찾기',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: AppColors.redInk)),
          SizedBox(height: 2),
          Text('잃어버린 물건 확인',
              style: TextStyle(fontSize: 12, color: AppColors.redSub)),
        ],
      ),
    );
  }
}
