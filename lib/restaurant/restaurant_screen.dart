import 'package:flutter/material.dart';

import '../app/app_theme.dart';
import '../app/widgets/page_header.dart';
import '../app/widgets/pill_chip.dart';
import '../home/widgets/roulette_wheel.dart';
import '../roulette/roulette_screen.dart';
import 'favorite_store.dart';
import 'restaurant_deck.dart';
import 'restaurant_map.dart';
import 'restaurant_model.dart';
import 'tombola.dart';

/// 대학가 맛집 목록 + 지도. 룰렛에서 음식 종류(String)를 arguments로 넘기면 그 종류만 보여준다.
///
/// 룰렛은 홈 화면과 같은 것(lib/roulette/roulette_screen.dart) 하나만 쓴다.
/// - 홈 룰렛 → 맛집 화면: RouteSettings.arguments 로 음식 종류를 받는다.
/// - 맛집 화면의 룰렛 버튼 → RouletteScreen(pickOnly: true) 가 뽑힌 종류를 돌려준다.
///
/// 기능
/// - 목록 / 지도 보기 전환, 지도 핀을 누르면 아래에 가게 카드
/// - 이름·메뉴 검색, 거리순·이름순 정렬, 학교에서 거리·도보 시간 표시
/// - 찜(하트): 기기에 저장, "찜만 보기" 필터
/// - 오늘의 맛집 뽑기: 지금 보이는 맛집 중에서 중복 없이 하나씩 뽑는다 (Tombola/BingoCage)
class RestaurantScreen extends StatefulWidget {
  const RestaurantScreen({super.key});

  @override
  State<RestaurantScreen> createState() => _RestaurantScreenState();
}

enum _ViewMode { list, map }

class _RestaurantScreenState extends State<RestaurantScreen> {
  late final Future<(List<Restaurant>, FavoriteStore)> _future =
      Future.wait([Restaurant.load(), FavoriteStore.load()])
          .then((v) => (v[0] as List<Restaurant>, v[1] as FavoriteStore));

  FavoriteStore? _favorites;

  String? _category; // null = 전체
  bool _argsRead = false;
  String _query = '';
  bool _onlyFavorites = false;
  RestaurantSort _sort = RestaurantSort.distance;
  _ViewMode _view = _ViewMode.list;
  String? _selectedId; // 지도에서 선택된 맛집

  final _searchController = TextEditingController();

  // 오늘의 맛집 뽑기 추첨기. 필터 조건이 바뀌면 새로 만든다.
  Tombola<Restaurant>? _cage;
  String? _cageKey;

  /// 필터 칸은 룰렛 칸과 같은 목록을 쓴다 (룰렛 결과가 항상 필터에 있도록)
  static const _categories = RouletteScreen.categories;

  @override
  void initState() {
    super.initState();
    _future.then((v) {
      if (!mounted) return;
      _favorites = v.$2..addListener(_onFavoritesChanged);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_argsRead) return; // 최초 1회만
    _argsRead = true;
    // 룰렛에서 오면 String, 그냥 들어오면 null 이므로 String? 로 받는다.
    _category = ModalRoute.of(context)?.settings.arguments as String?;
    // 홈 룰렛에서 종류를 받아 들어왔으면, 데이터가 준비된 뒤 그 종류 맛집을 바로 뽑아 보여준다.
    if (_category != null) {
      _future.then((_) {
        if (!mounted) return;
        WidgetsBinding.instance
            .addPostFrameCallback((_) => _drawForCurrentFilter());
      });
    }
  }

  @override
  void dispose() {
    _favorites?.removeListener(_onFavoritesChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onFavoritesChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _openRoulette() async {
    final picked = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const RouletteScreen(pickOnly: true)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _category = picked;
      _selectedId = null;
    });
    await _drawForCurrentFilter();
  }

  // [핵심 기능] 룰렛 → 오늘의 맛집 (담당: 김연수)
  // 룰렛이 멈춘 음식 종류로 목록을 거른 뒤, 그 안에서 한 곳을 중복 없이 뽑아 결과 시트로 바로 보여준다.
  // (룰렛 버튼 하나로 '종류 고르기'와 '맛집 뽑기'를 이어서 처리)
  Future<void> _drawForCurrentFilter() async {
    final (all, favorites) = await _future;
    if (!mounted) return;
    final deck = _visible(all, favorites);
    if (deck.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('조건에 맞는 맛집이 없어요. 검색어나 찜 필터를 확인해 주세요.')),
      );
      return;
    }
    await _openDraw(deck);
  }

  RestaurantDeck _visible(List<Restaurant> all, FavoriteStore favorites) => all
      .filter(
        category: _category,
        query: _query,
        onlyIds: _onlyFavorites ? favorites.ids : null,
      )
      .orderedBy(_sort);

  void _showOnMap(Restaurant r) {
    setState(() {
      _view = _ViewMode.map;
      _selectedId = r.id;
    });
  }

  // ── 오늘의 맛집 뽑기 ────────────────────────────────────────────
  Future<void> _openDraw(RestaurantDeck deck) async {
    if (deck.isEmpty) return;
    // 필터 조건이 같으면 같은 추첨기를 계속 쓴다 → 이미 나온 곳은 다시 안 나온다.
    final key = '$_category|$_query|$_onlyFavorites|${deck.length}';
    if (_cage == null || _cageKey != key) {
      _cage = BingoCage<Restaurant>(deck); // deck을 복사해서 넣으므로 deck은 그대로
      _cageKey = key;
    }

    Restaurant? current = _drawNext(deck);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheet) {
          final r = current!;
          final left = _cage!.inspect().length;
          return _DrawSheet(
            restaurant: r,
            remaining: left,
            total: deck.length,
            onRedraw: () => setSheet(() => current = _drawNext(deck)),
            onShowMap: () {
              Navigator.pop(sheetContext);
              _showOnMap(r);
            },
          );
        },
      ),
    );
  }

  Restaurant _drawNext(RestaurantDeck deck) {
    try {
      return _cage!.pick();
    } on TombolaEmptyError {
      // 한 바퀴 다 돌았으면 다시 채운다
      _cage!.load(deck);
      return _cage!.pick();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<(List<Restaurant>, FavoriteStore)>(
          future: _future,
          builder: (context, snap) {
            final title = _category == null ? '대학가 맛집' : '$_category 맛집';
            if (snap.hasError) {
              return Column(children: [
                AppPageHeader(title: title),
                const Expanded(child: _Message('맛집 데이터를 불러오지 못했어요')),
              ]);
            }
            if (!snap.hasData) {
              return Column(children: [
                AppPageHeader(title: title),
                const Expanded(child: Center(child: CircularProgressIndicator())),
              ]);
            }
            final all = snap.data!.$1;
            final favorites = snap.data!.$2;
            final deck = _visible(all, favorites);
            final counts = all.filter(query: _query).countByCategory();

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppPageHeader(
                  subtitle: '오늘 뭐 먹지?',
                  title: title,
                  trailing: AppHeaderIconButton(
                    icon: _view == _ViewMode.list
                        ? Icons.map_outlined
                        : Icons.view_list_rounded,
                    tooltip: _view == _ViewMode.list ? '지도로 보기' : '목록으로 보기',
                    onPressed: () => setState(() => _view =
                        _view == _ViewMode.list ? _ViewMode.map : _ViewMode.list),
                  ),
                ),

                if (_view == _ViewMode.list) _rouletteBanner(),

                // 검색 + 보기/정렬/찜
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: Row(
                    children: [
                      Expanded(child: _searchField()),
                      const SizedBox(width: 8),
                      _SquareToggle(
                        icon: _onlyFavorites
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        tooltip: '찜한 맛집만 (${favorites.length})',
                        selected: _onlyFavorites,
                        onTap: () =>
                            setState(() => _onlyFavorites = !_onlyFavorites),
                      ),
                      const SizedBox(width: 6),
                      _SquareToggle(
                        icon: _sort == RestaurantSort.distance
                            ? Icons.near_me_rounded
                            : Icons.sort_by_alpha_rounded,
                        tooltip:
                            _sort == RestaurantSort.distance ? '가까운 순' : '이름 순',
                        selected: false,
                        onTap: () => setState(() => _sort =
                            _sort == RestaurantSort.distance
                                ? RestaurantSort.name
                                : RestaurantSort.distance),
                      ),
                    ],
                  ),
                ),

                // 음식 종류 필터
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: Row(
                    children: [
                      PillChip(
                        label: '전체 ${counts.values.fold(0, (a, b) => a + b)}',
                        selected: _category == null,
                        onTap: () => setState(() {
                          _category = null;
                          _selectedId = null;
                        }),
                      ),
                      for (final c in _categories) ...[
                        const SizedBox(width: 8),
                        PillChip(
                          label: '$c ${counts[c] ?? 0}',
                          selected: _category == c,
                          leading: Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                                color: categoryColor(c), shape: BoxShape.circle),
                          ),
                          onTap: () => setState(() {
                            _category = c;
                            _selectedId = null;
                          }),
                        ),
                      ],
                    ],
                  ),
                ),

                Expanded(
                  child: _view == _ViewMode.list
                      ? _listView(deck, favorites)
                      : _mapView(deck, favorites),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _searchField() {
    return SizedBox(
      height: 44,
      child: TextField(
        controller: _searchController,
        onChanged: (v) => setState(() => _query = v),
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: '가게 이름, 메뉴 검색',
          prefixIcon: const Icon(Icons.search_rounded, size: 20),
          suffixIcon: _query.isEmpty
              ? null
              : IconButton(
                  tooltip: '지우기',
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: () => setState(() {
                    _searchController.clear();
                    _query = '';
                  }),
                ),
          isDense: true,
          contentPadding: EdgeInsets.zero,
          filled: true,
          fillColor: AppColors.surface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  Widget _rouletteBanner() {
    // 룰렛 바로가기 (홈 룰렛과 같은 판)
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Material(
        color: AppColors.orangeBg,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _openRoulette,
          child: const Padding(
            padding: EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Row(
              children: [
                RouletteWheel(size: 52),
                SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('메뉴 추천 룰렛',
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: AppColors.orangeInk)),
                      Text('돌리면 오늘 갈 맛집까지 바로 골라드려요',
                          style: TextStyle(
                              fontSize: 12.5, color: AppColors.orangeSub)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: AppColors.orangeInk),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _emptyMessage() {
    if (_onlyFavorites) return const _Message('찜한 맛집이 없어요\n카드의 하트를 눌러 찜해 보세요');
    if (_query.isNotEmpty) return _Message('"$_query" 검색 결과가 없어요');
    return _Message('$_category 맛집이 아직 없어요\n다른 종류를 골라보세요');
  }

  Widget _listView(RestaurantDeck deck, FavoriteStore favorites) {
    if (deck.isEmpty) return _emptyMessage();
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
      itemCount: deck.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        final r = deck[i];
        return _RestaurantCard(
          r: r,
          favorite: favorites.contains(r.id),
          onFavorite: () => favorites.toggle(r.id),
          onShowMap: r.location == null ? null : () => _showOnMap(r),
        );
      },
    );
  }

  Widget _mapView(RestaurantDeck deck, FavoriteStore favorites) {
    final selected = deck.where((r) => r.id == _selectedId).firstOrNull;
    return Stack(
      children: [
        Positioned.fill(
          child: RestaurantMap(
            places: deck,
            selectedId: selected?.id,
            favoriteIds: favorites.ids,
            onSelect: (r) => setState(() => _selectedId = r?.id),
          ),
        ),
        if (deck.isEmpty)
          Center(
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                  color: Colors.white, borderRadius: BorderRadius.circular(16)),
              child: _emptyMessage(),
            ),
          ),
        if (selected != null)
          Positioned(
            left: 12,
            right: 12,
            bottom: 84,
            child: Material(
              elevation: 6,
              borderRadius: BorderRadius.circular(20),
              color: Colors.transparent,
              child: _RestaurantCard(
                r: selected,
                favorite: favorites.contains(selected.id),
                onFavorite: () => favorites.toggle(selected.id),
                onClose: () => setState(() => _selectedId = null),
              ),
            ),
          ),
      ],
    );
  }
}

/// 검색창 옆 네모 토글 버튼
class _SquareToggle extends StatelessWidget {
  const _SquareToggle({
    required this.icon,
    required this.tooltip,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        selected: selected,
        label: tooltip,
        child: Material(
          color: selected ? AppColors.coralBg : AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Icon(icon,
                  size: 21, color: selected ? AppColors.coral : AppColors.inkSub),
            ),
          ),
        ),
      ),
    );
  }
}

class _RestaurantCard extends StatelessWidget {
  const _RestaurantCard({
    required this.r,
    required this.favorite,
    required this.onFavorite,
    this.onShowMap,
    this.onClose,
  });

  final Restaurant r;
  final bool favorite;
  final VoidCallback onFavorite;
  final VoidCallback? onShowMap;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final dist = r.distanceLabel;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 14),
      decoration: BoxDecoration(
        color: AppColors.orangeBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                          color: categoryColor(r.category),
                          shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 5),
                    Text(r.category,
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.orangeSub)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(r.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink)),
              ),
              IconButton(
                tooltip: favorite ? '찜 해제' : '찜하기',
                visualDensity: VisualDensity.compact,
                onPressed: onFavorite,
                icon: Icon(
                  favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  color: favorite ? AppColors.coral : AppColors.orangeSub,
                ),
              ),
              if (onClose != null)
                IconButton(
                  tooltip: '닫기',
                  visualDensity: VisualDensity.compact,
                  onPressed: onClose,
                  icon: const Icon(Icons.close_rounded, color: AppColors.inkSub),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _InfoLine(icon: Icons.restaurant_menu_rounded, text: r.menu),
                  const SizedBox(height: 4),
                  _InfoLine(icon: Icons.access_time_rounded, text: r.hours),
                  if (r.address.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    _InfoLine(icon: Icons.location_on_outlined, text: r.address),
                  ],
                ],
              ),
            ),
          ),
          if (dist != null || r.tags.isNotEmpty || onShowMap != null) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (dist != null)
                          _Tag(
                              icon: Icons.directions_walk_rounded,
                              text: '$dist · 도보 ${r.walkMinutes}분'),
                        for (final t in r.tags) _Tag(text: t),
                      ],
                    ),
                  ),
                  if (onShowMap != null)
                    TextButton.icon(
                      onPressed: onShowMap,
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.orangeInk,
                        visualDensity: VisualDensity.compact,
                      ),
                      icon: const Icon(Icons.map_outlined, size: 18),
                      label: const Text('지도',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, this.icon});
  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(170),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: AppColors.orangeSub),
            const SizedBox(width: 3),
          ],
          Text(text,
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.orangeSub)),
        ],
      ),
    );
  }
}

/// 오늘의 맛집 뽑기 결과 시트
class _DrawSheet extends StatelessWidget {
  const _DrawSheet({
    required this.restaurant,
    required this.remaining,
    required this.total,
    required this.onRedraw,
    required this.onShowMap,
  });

  final Restaurant restaurant;
  final int remaining;
  final int total;
  final VoidCallback onRedraw;
  final VoidCallback onShowMap;

  @override
  Widget build(BuildContext context) {
    final r = restaurant;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('오늘은 여기 어때요?',
                style: TextStyle(fontSize: 14, color: AppColors.inkSub)),
            const SizedBox(height: 8),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: Column(
                key: ValueKey(r.id),
                children: [
                  Text(r.name,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: AppColors.ink)),
                  const SizedBox(height: 4),
                  Text(
                    [r.category, r.menu, ?r.distanceLabel].join(' · '),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 14, color: AppColors.inkSub),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Semantics(
              liveRegion: true,
              child: Text(
                remaining == 0
                    ? '모두 한 번씩 나왔어요. 다시 뽑으면 처음부터 섞어요'
                    : '아직 안 나온 맛집 $remaining곳 / 전체 $total곳',
                style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: r.location == null ? null : onShowMap,
                    icon: const Icon(Icons.map_outlined),
                    label: const Text('지도에서 보기'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                      foregroundColor: AppColors.orangeInk,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onRedraw,
                    icon: const Icon(Icons.casino_rounded),
                    label: const Text('다시 뽑기'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                      backgroundColor: AppColors.orangeInk,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: AppColors.inkSub),
        const SizedBox(width: 6),
        Expanded(
          child: Text(text,
              style: const TextStyle(fontSize: 13.5, color: AppColors.ink)),
        ),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(text,
          textAlign: TextAlign.center,
          style: const TextStyle(
              fontSize: 15, color: AppColors.inkSub, height: 1.5)),
    );
  }
}
