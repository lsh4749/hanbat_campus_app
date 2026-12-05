import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'commuter_bus_data.dart';

/// 등교버스 노선 지도: 정류장 핀 + 정류장을 순서대로 잇는 선.
///
/// - 지도: OpenStreetMap 타일 (flutter_map). API 키가 필요 없다.
/// - 핀 숫자는 정류장 순서. 내 정류장은 별 핀으로 강조한다.
/// - 위치가 근사값(approx)인 정류장은 흐린 핀으로 그린다.
/// - 핀을 누르면 [onStopTap]으로 그 정류장 순번을 알려준다 (내 정류장 지정에 사용).
class CommuterBusMap extends StatelessWidget {
  const CommuterBusMap({
    super.key,
    required this.route,
    required this.myIndex,
    required this.onStopTap,
  });

  final MorningRoute route;
  final int? myIndex;
  final ValueChanged<int> onStopTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    // 승차 정류장(시각 있음)과 학교 하차 지점(시각 없음)을 나눈다.
    final boarding = <(int, MorningStop)>[
      for (var i = 0; i < route.stops.length; i++)
        if (route.stops[i].hasLocation && route.stops[i].time != null)
          (i, route.stops[i]),
    ];
    final school = route.stops
        .where((s) => s.hasLocation && s.time == null)
        .firstOrNull;

    final linePoints = [
      for (final (_, s) in boarding) LatLng(s.lat!, s.lng!),
      if (school != null) LatLng(school.lat!, school.lng!),
    ];
    if (linePoints.isEmpty) {
      return const SizedBox(
        height: 120,
        child: Center(child: Text('이 노선은 아직 정류장 위치 정보가 없어요.')),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: 300,
        child: FlutterMap(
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
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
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
            MarkerLayer(
              markers: [
                if (school != null)
                  Marker(
                    point: LatLng(school.lat!, school.lng!),
                    width: 34,
                    height: 34,
                    child: Tooltip(
                      message: '한밭대 (하차)',
                      child: _Pin(
                        color: colorScheme.tertiary,
                        child: const Icon(Icons.school_rounded,
                            size: 18, color: Colors.white),
                      ),
                    ),
                  ),
                for (var n = 0; n < boarding.length; n++)
                  _stopMarker(context, n + 1, boarding[n].$1, boarding[n].$2),
              ],
            ),
            // OpenStreetMap 타일을 쓰려면 출처 표시가 필요하다.
            SimpleAttributionLayer.singleLink(
              text: 'OpenStreetMap contributors',
            ),
          ],
        ),
      ),
    );
  }

  Marker _stopMarker(
      BuildContext context, int order, int index, MorningStop stop) {
    final colorScheme = Theme.of(context).colorScheme;
    final isMine = index == myIndex;
    final size = isMine ? 38.0 : 28.0;

    final Widget pin;
    if (isMine) {
      pin = _Pin(
        color: colorScheme.primary,
        child: const Icon(Icons.star_rounded, size: 22, color: Colors.white),
      );
    } else {
      pin = _Pin(
        color: stop.approx ? Colors.white : colorScheme.primary,
        borderColor: colorScheme.primary,
        child: Text(
          '$order',
          style: TextStyle(
            fontSize: 12,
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
          message: '${stop.time} ${stop.name}'
              '${stop.approx ? '\n(근처 정류장 위치로 표시)' : ''}',
          child: GestureDetector(
            onTap: () => onStopTap(index),
            child: pin,
          ),
        ),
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
