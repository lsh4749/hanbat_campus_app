import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../app/app_theme.dart';
import '../home/widgets/roulette_wheel.dart';
import 'restaurant_model.dart';

/// 음식 종류별 핀 색. 룰렛 칸 색과 같은 순서라 룰렛에서 본 색 그대로 지도에 보인다.
Color categoryColor(String category) {
  final i = foodCategories.indexOf(category);
  return i < 0 ? AppColors.muted : RouletteWheel.colors[i % RouletteWheel.colors.length];
}

/// 대학가 맛집 지도 (flutter_map + OpenStreetMap, API 키 필요 없음).
///
/// - 학교(대학본부)는 네이비 학교 핀, 맛집은 음식 종류 색 핀으로 그린다.
/// - 핀을 누르면 [onSelect]로 알려주고, 선택된 핀은 크게 맨 위에 그린다.
/// - [selected]가 바뀌면 그 맛집으로 지도를 옮긴다 (목록의 "지도" 버튼).
/// - 지도는 [MapPlace]만 알면 그릴 수 있게 만들어 두었다(인터페이스 기반).
class RestaurantMap extends StatefulWidget {
  const RestaurantMap({
    super.key,
    required this.places,
    required this.selectedId,
    required this.onSelect,
    this.favoriteIds = const {},
  });

  final List<Restaurant> places;
  final String? selectedId;
  final ValueChanged<Restaurant?> onSelect;
  final Set<String> favoriteIds;

  @override
  State<RestaurantMap> createState() => _RestaurantMapState();
}

class _RestaurantMapState extends State<RestaurantMap> {
  static const _focusZoom = 17.0;
  final _controller = MapController();
  bool _ready = false;

  List<LatLng> get _points => [
        hanbatCampus,
        for (final r in widget.places)
          if (r.location != null) r.location!,
      ];

  @override
  void didUpdateWidget(RestaurantMap old) {
    super.didUpdateWidget(old);
    if (!_ready) return;
    if (widget.selectedId != null && widget.selectedId != old.selectedId) {
      final r = widget.places.where((p) => p.id == widget.selectedId).firstOrNull;
      final loc = r?.location;
      if (loc != null) {
        _controller.move(
            loc, _controller.camera.zoom < 16 ? _focusZoom : _controller.camera.zoom);
      }
    } else if (old.places.length != widget.places.length &&
        widget.selectedId == null) {
      // 필터가 바뀌면 보이는 맛집 전체가 들어오게 맞춘다
      _fitAll();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _zoomBy(double delta) {
    final cam = _controller.camera;
    _controller.move(cam.center, cam.zoom + delta);
  }

  void _fitAll() {
    final pts = _points;
    if (pts.length < 2) {
      _controller.move(hanbatCampus, 16);
      return;
    }
    _controller.fitCamera(CameraFit.coordinates(
        coordinates: pts, padding: const EdgeInsets.all(40), maxZoom: 17));
  }

  @override
  Widget build(BuildContext context) {
    final pts = _points;
    final selected = widget.places.where((p) => p.id == widget.selectedId).firstOrNull;

    final markers = <Marker>[
      Marker(
        point: hanbatCampus,
        width: 34,
        height: 34,
        child: const Tooltip(
          message: '국립한밭대학교',
          child: _Pin(
            color: AppColors.navy,
            child: Icon(Icons.school_rounded, size: 18, color: Colors.white),
          ),
        ),
      ),
      // 선택된 맛집은 다른 핀에 가려지지 않도록 맨 마지막(맨 위)에 그린다.
      for (final r in widget.places)
        if (r.location != null && r.id != widget.selectedId) _marker(r, false),
      if (selected?.location != null) _marker(selected!, true),
    ];

    return Stack(
      children: [
        FlutterMap(
          mapController: _controller,
          options: MapOptions(
            initialCameraFit: pts.length < 2
                ? null
                : CameraFit.coordinates(
                    coordinates: pts,
                    padding: const EdgeInsets.all(40),
                    maxZoom: 17,
                  ),
            initialCenter: hanbatCampus,
            initialZoom: 16,
            onMapReady: () => _ready = true,
            onTap: (_, _) => widget.onSelect(null),
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
            ),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.example.hanbat_campus_app',
            ),
            MarkerLayer(markers: markers),
            SimpleAttributionLayer.singleLink(
              text: 'OpenStreetMap contributors',
            ),
          ],
        ),
        Positioned(
          top: 10,
          right: 10,
          child: Column(
            children: [
              _MapButton(icon: Icons.add, tooltip: '확대', onTap: () => _zoomBy(1)),
              const SizedBox(height: 6),
              _MapButton(
                  icon: Icons.remove, tooltip: '축소', onTap: () => _zoomBy(-1)),
              const SizedBox(height: 6),
              _MapButton(
                  icon: Icons.zoom_out_map, tooltip: '전체 보기', onTap: _fitAll),
              const SizedBox(height: 6),
              _MapButton(
                  icon: Icons.school_outlined,
                  tooltip: '학교로 이동',
                  onTap: () => _controller.move(hanbatCampus, 16)),
            ],
          ),
        ),
        // 음식 종류 색 범례
        Positioned(
          left: 10,
          top: 10,
          child: _Legend(categories: {for (final r in widget.places) r.category}),
        ),
      ],
    );
  }

  Marker _marker(Restaurant r, bool isSelected) {
    final color = categoryColor(r.category);
    final fav = widget.favoriteIds.contains(r.id);
    final size = isSelected ? 40.0 : 26.0;
    return Marker(
      point: r.location!,
      width: size,
      height: size,
      child: Semantics(
        button: true,
        label: '${r.category} ${r.name}${fav ? ', 찜한 맛집' : ''}',
        child: Tooltip(
          message: '${r.name} · ${r.category}',
          child: GestureDetector(
            onTap: () => widget.onSelect(r),
            child: _Pin(
              color: color,
              borderColor: isSelected ? AppColors.ink : Colors.white,
              child: Icon(
                fav ? Icons.favorite_rounded : Icons.restaurant_rounded,
                size: isSelected ? 20 : 13,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.categories});
  final Set<String> categories;

  @override
  Widget build(BuildContext context) {
    final shown = foodCategories.where(categories.contains).toList();
    if (shown.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 10, 6),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(235),
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(color: Color(0x22000000), blurRadius: 4, offset: Offset(0, 1)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final c in shown)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 1.5),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration:
                        BoxDecoration(color: categoryColor(c), shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 6),
                  Text(c,
                      style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 지도 오른쪽 위 작은 동그란 버튼
class _MapButton extends StatelessWidget {
  const _MapButton({required this.icon, required this.tooltip, required this.onTap});

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      elevation: 2,
      child: IconButton(
        icon: Icon(icon, size: 20),
        tooltip: tooltip,
        visualDensity: VisualDensity.compact,
        onPressed: onTap,
      ),
    );
  }
}

/// 동그란 지도 핀
class _Pin extends StatelessWidget {
  const _Pin({required this.color, required this.child, this.borderColor});

  final Color color;
  final Color? borderColor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: borderColor ?? Colors.white, width: 2),
        boxShadow: const [
          BoxShadow(color: Color(0x33000000), blurRadius: 4, offset: Offset(0, 1)),
        ],
      ),
      child: child,
    );
  }
}
