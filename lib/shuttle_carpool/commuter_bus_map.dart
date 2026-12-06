import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'commuter_bus_data.dart';

/// 등교버스 노선 지도: 정류장 핀 + 정류장을 순서대로 잇는 선.
///
/// - 지도: OpenStreetMap 타일 (flutter_map). API 키가 필요 없다.
/// - 핀 숫자는 정류장 순서. 내 정류장은 별 핀으로 강조하고 맨 위에 그린다.
/// - 위치가 근사값(approx)인 정류장은 흰 핀으로 그린다.
/// - 핀을 누르면 [onStopTap]으로 그 정류장 순번을 알려준다 (내 정류장 지정에 사용).
/// - 노선 전체를 한 화면에 맞추면 가까운 핀끼리 겹치므로, [focusIndex]가 바뀌면
///   그 정류장으로 확대해 이동한다. 오른쪽 위 버튼으로 확대/축소/노선 전체 보기.
class CommuterBusMap extends StatefulWidget {
  const CommuterBusMap({
    super.key,
    required this.route,
    required this.myIndex,
    required this.onStopTap,
    this.focusIndex,
    this.focusSerial = 0,
  });

  final MorningRoute route;
  final int? myIndex;
  final ValueChanged<int> onStopTap;

  /// 지도를 이 정류장으로 이동시킨다 (목록에서 정류장을 눌렀을 때).
  final int? focusIndex;

  /// 같은 정류장을 다시 눌러도 이동하도록, 누를 때마다 바뀌는 번호.
  final int focusSerial;

  @override
  State<CommuterBusMap> createState() => _CommuterBusMapState();
}

class _CommuterBusMapState extends State<CommuterBusMap> {
  static const _focusZoom = 16.0;

  final _controller = MapController();

  @override
  void didUpdateWidget(CommuterBusMap old) {
    super.didUpdateWidget(old);
    final i = widget.focusIndex;
    if (i != null && widget.focusSerial != old.focusSerial) {
      final s = i < widget.route.stops.length ? widget.route.stops[i] : null;
      if (s != null && s.hasLocation) {
        _controller.move(LatLng(s.lat!, s.lng!), _focusZoom);
      }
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

  void _fitAll(List<LatLng> points) {
    if (points.length < 2) return;
    _controller.fitCamera(
      CameraFit.coordinates(
          coordinates: points, padding: const EdgeInsets.all(36)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final route = widget.route;

    // 승차 정류장(시각 있음)과 학교 하차 지점(시각 없음)을 나눈다.
    final boarding = <(int, MorningStop)>[
      for (var i = 0; i < route.stops.length; i++)
        if (route.stops[i].hasLocation && route.stops[i].time != null)
          (i, route.stops[i]),
    ];
    final school = route.stops
        .where((s) => s.hasLocation && s.time == null)
        .firstOrNull;
    final schoolPoint =
        school == null ? null : LatLng(school.lat!, school.lng!);

    final linePoints = [
      for (final (_, s) in boarding) LatLng(s.lat!, s.lng!),
      ?schoolPoint,
    ];
    if (linePoints.isEmpty) {
      return const SizedBox(
        height: 120,
        child: Center(child: Text('이 노선은 아직 정류장 위치 정보가 없어요.')),
      );
    }

    // 마지막 승차 정류장이 학교 하차 지점과 같은 자리면 학교 핀을 따로 그리지 않는다
    // (같은 자리에 겹쳐 하나가 가려지므로).
    const distance = Distance();
    // [수업 적용] 자료구조·알고리즘 (거리 계산): 두 좌표 사이 거리(Distance)가 40m 이하면
    // 같은 자리로 보고 학교 핀을 따로 그리지 않는다. 핀이 겹쳐 하나가 가려지는 문제를 막는다. (담당: 김명재)
    final drawSchool = schoolPoint != null &&
        (boarding.isEmpty ||
            distance(schoolPoint,
                    LatLng(boarding.last.$2.lat!, boarding.last.$2.lng!)) >
                40);

    // 내 정류장은 다른 핀에 가려지지 않도록 맨 마지막(맨 위)에 그린다.
    final markers = <Marker>[
      if (drawSchool)
        Marker(
          point: schoolPoint,
          width: 30,
          height: 30,
          child: Tooltip(
            message: '한밭대 (하차)',
            child: _Pin(
              color: colorScheme.tertiary,
              child: const Icon(Icons.school_rounded,
                  size: 16, color: Colors.white),
            ),
          ),
        ),
      for (var n = 0; n < boarding.length; n++)
        if (boarding[n].$1 != widget.myIndex)
          _stopMarker(context, n + 1, boarding[n].$1, boarding[n].$2),
      for (var n = 0; n < boarding.length; n++)
        if (boarding[n].$1 == widget.myIndex)
          _stopMarker(context, n + 1, boarding[n].$1, boarding[n].$2),
    ];

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: 340,
        child: Stack(
          children: [
            FlutterMap(
              mapController: _controller,
              options: MapOptions(
                initialCameraFit: linePoints.length == 1
                    ? null
                    : CameraFit.coordinates(
                        coordinates: linePoints,
                        padding: const EdgeInsets.all(36),
                      ),
                initialCenter: linePoints.first,
                initialZoom: 14,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                ),
              ),
              children: [
                TileLayer(
                  urlTemplate:
                      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.hanbat_campus_app',
                ),
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: linePoints,
                      strokeWidth: 4,
                      color: colorScheme.primary.withAlpha(160),
                    ),
                  ],
                ),
                MarkerLayer(markers: markers),
                // OpenStreetMap 타일을 쓰려면 출처 표시가 필요하다.
                SimpleAttributionLayer.singleLink(
                  text: 'OpenStreetMap contributors',
                ),
              ],
            ),
            Positioned(
              top: 8,
              right: 8,
              child: Column(
                children: [
                  _MapButton(
                      icon: Icons.add, tooltip: '확대', onTap: () => _zoomBy(1)),
                  const SizedBox(height: 6),
                  _MapButton(
                      icon: Icons.remove,
                      tooltip: '축소',
                      onTap: () => _zoomBy(-1)),
                  const SizedBox(height: 6),
                  _MapButton(
                      icon: Icons.zoom_out_map,
                      tooltip: '노선 전체 보기',
                      onTap: () => _fitAll(linePoints)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Marker _stopMarker(
      BuildContext context, int order, int index, MorningStop stop) {
    final colorScheme = Theme.of(context).colorScheme;
    final isMine = index == widget.myIndex;
    final size = isMine ? 36.0 : 24.0;

    final Widget pin;
    if (isMine) {
      pin = _Pin(
        color: colorScheme.primary,
        child: const Icon(Icons.star_rounded, size: 20, color: Colors.white),
      );
    } else {
      pin = _Pin(
        color: stop.approx ? Colors.white : colorScheme.primary,
        borderColor: colorScheme.primary,
        child: Text(
          '$order',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: stop.approx ? colorScheme.primary : Colors.white,
          ),
        ),
      );
    }

    return Marker(
      point: LatLng(stop.lat!, stop.lng!),
      width: size,
      height: size,
      child: Semantics(
        button: true,
        label: '${stop.time} ${stop.name}${isMine ? ', 내 정류장' : ''}',
        child: Tooltip(
          message: '$order. ${stop.time} ${stop.name}'
              '${stop.approx ? '\n(근처 정류장 위치로 표시)' : ''}',
          child: GestureDetector(
            onTap: () => widget.onStopTap(index),
            child: pin,
          ),
        ),
      ),
    );
  }
}

/// 지도 오른쪽 위 작은 동그란 버튼
class _MapButton extends StatelessWidget {
  const _MapButton(
      {required this.icon, required this.tooltip, required this.onTap});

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
          BoxShadow(
              color: Color(0x33000000), blurRadius: 4, offset: Offset(0, 1)),
        ],
      ),
      child: child,
    );
  }
}
