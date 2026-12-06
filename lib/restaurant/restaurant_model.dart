import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';

/// 룰렛 칸과 맛집 데이터의 category 값이 반드시 같은 문자열이어야 필터링된다.
const foodCategories = ['한식', '중식', '일식', '양식', '분식', '치킨', '고기', '국밥'];

/// 한밭대 유성덕명캠퍼스 위치 (카카오맵 '국립한밭대학교 유성덕명캠퍼스', 동서대로 125).
/// 맛집까지 거리를 잴 때 기준점으로 쓴다.
const hanbatCampus = LatLng(36.35134, 127.30094);

/// 지도에 핀으로 찍을 수 있는 것들의 공통 규약(인터페이스).
///
/// [수업 적용] 06. Interface (Protocol → ABC): 파이썬의 Protocol처럼
/// "이름과 좌표를 내놓을 수 있으면 지도에 올릴 수 있다"는 규약만 정해 둔다.
/// 지도 위젯은 Restaurant 클래스를 몰라도 MapPlace만 보고 핀을 그린다.
/// (Dart는 정적 타입 언어라 덕 타이핑 대신 `implements`로 규약을 명시한다 = 구스 타이핑)
abstract interface class MapPlace {
  String get name;
  LatLng? get location;
}

/// 맛집 한 곳.
///
/// [수업 적용] 05. 객체 참조·가변성·재활용
/// - 모든 필드가 final인 불변(immutable) 객체다. 목록을 필터링·정렬하면 리스트는
///   새로 만들어지지만 안의 Restaurant 객체는 공유된다(얕은 복사). 객체가 불변이라
///   얕은 복사로도 안전하다.
/// - `tags`는 final이어도 리스트 자체는 가변이다 (튜플의 상대적 불변성과 같은 문제).
///   그래서 생성자에서 List.unmodifiable로 복사해 바깥에서 바꿀 수 없게 막는다.
/// - `==`는 값(동질성)을 비교하고, `identical(a, b)`는 정체성(파이썬의 is)을 비교한다.
class Restaurant implements MapPlace {
  Restaurant({
    required this.id,
    required this.name,
    required this.category,
    required this.menu,
    required this.hours,
    this.address = '',
    this.lat,
    this.lng,
    Iterable<String> tags = const [],
  }) : tags = List.unmodifiable(tags); // 방어적 복사: 호출자의 리스트와 별명이 되지 않게

  factory Restaurant.fromJson(Map<String, dynamic> j) => Restaurant(
        id: j['id'] as String,
        name: j['name'] as String,
        category: j['category'] as String,
        menu: j['menu'] as String,
        hours: j['hours'] as String,
        address: (j['address'] as String?) ?? '',
        lat: (j['lat'] as num?)?.toDouble(),
        lng: (j['lng'] as num?)?.toDouble(),
        tags: ((j['tags'] as List?) ?? const []).cast<String>(),
      );

  @override
  final String name;
  final String id, category, menu, hours, address;
  final double? lat, lng;

  /// 예: ['혼밥', '가성비']. 수정할 수 없는 리스트다.
  final List<String> tags;

  @override
  LatLng? get location =>
      (lat == null || lng == null) ? null : LatLng(lat!, lng!);

  static const _distance = Distance();

  /// 학교(대학본부)에서 직선거리(m). 좌표가 없으면 null.
  double? get distanceFromCampus {
    final p = location;
    return p == null ? null : _distance(hanbatCampus, p);
  }

  /// '350m', '1.2km' 처럼 읽기 쉬운 거리
  String? get distanceLabel {
    final d = distanceFromCampus;
    if (d == null) return null;
    return d < 1000 ? '${(d / 10).round() * 10}m' : '${(d / 1000).toStringAsFixed(1)}km';
  }

  /// 걸어서 몇 분 (분당 약 67m, 직선거리 기준이라 실제보다 조금 짧다)
  int? get walkMinutes {
    final d = distanceFromCampus;
    if (d == null) return null;
    final minutes = (d / 67).ceil();
    return minutes < 1 ? 1 : minutes;
  }

  /// 원본은 그대로 두고 일부만 바꾼 새 객체를 만든다 (불변 객체를 "수정"하는 방법).
  Restaurant copyWith({String? menu, String? hours, Iterable<String>? tags}) =>
      Restaurant(
        id: id,
        name: name,
        category: category,
        menu: menu ?? this.menu,
        hours: hours ?? this.hours,
        address: address,
        lat: lat,
        lng: lng,
        tags: tags ?? this.tags,
      );

  /// 같은 id면 같은 맛집으로 본다 (동질성). 정체성 비교는 identical()을 쓴다.
  @override
  bool operator ==(Object other) =>
      other is Restaurant && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'Restaurant($id, $name)';

  static Future<List<Restaurant>> load() async {
    final s = await rootBundle.loadString('assets/data/restaurants.json');
    return parseList(s);
  }

  /// JSON 문자열 → 맛집 목록 (테스트에서 rootBundle 없이 쓰려고 분리)
  static List<Restaurant> parseList(String source) {
    final decoded = jsonDecode(source);
    // 예전 형식(배열)과 새 형식({ "restaurants": [...] }) 둘 다 읽는다.
    final list = decoded is Map ? decoded['restaurants'] as List : decoded as List;
    return List.unmodifiable(
        list.map((e) => Restaurant.fromJson(e as Map<String, dynamic>)));
  }
}
