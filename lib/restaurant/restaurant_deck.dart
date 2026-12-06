import 'dart:collection';

import 'restaurant_model.dart';

/// 화면에 보여줄 맛집 묶음 (읽기 전용 시퀀스).
///
/// [수업 적용] 06. Python Digs Sequences — FrenchDeck 예제
/// 파이썬의 FrenchDeck은 __len__과 __getitem__ 두 개만 구현해도 반복문, in 연산자,
/// 슬라이싱을 모두 쓸 수 있었다. Dart에서는 ListBase를 상속하고 length와
/// operator[]를 구현하면 for-in, contains, where, sublist(슬라이싱), first/last 등
/// 수십 개 메서드를 믹스인으로 물려받는다 (MutableSequence의 mixin 메서드와 같은 원리).
///
/// FrenchDeck처럼 불변 시퀀스라서 []= 와 length= 는 막아 두었다.
/// 그래서 deck.shuffle()은 UnsupportedError가 난다 (강의의 random.shuffle 실패와 같음).
/// 섞어서 뽑고 싶으면 BingoCage(deck)처럼 복사본을 가진 추첨기에 넣는다.
class RestaurantDeck extends ListBase<Restaurant> {
  RestaurantDeck(Iterable<Restaurant> items) : _items = List.of(items);

  RestaurantDeck.empty() : _items = const [];

  final List<Restaurant> _items;

  // ── 시퀀스 프로토콜: 이 두 개가 핵심 ─────────────────────────
  @override
  int get length => _items.length;

  @override
  Restaurant operator [](int index) => _items[index];

  // ── 불변 시퀀스: 바꾸는 연산은 막는다 ────────────────────────
  @override
  set length(int newLength) =>
      throw UnsupportedError('RestaurantDeck은 바꿀 수 없어요');

  @override
  void operator []=(int index, Restaurant value) =>
      throw UnsupportedError('RestaurantDeck은 바꿀 수 없어요');

  /// 음식 종류별 개수 (필터 칩 옆 숫자에 사용)
  Map<String, int> countByCategory() {
    final counts = <String, int>{};
    for (final r in this) {
      counts[r.category] = (counts[r.category] ?? 0) + 1;
    }
    return counts;
  }
}

/// 정렬 기준
enum RestaurantSort { distance, name }

/// [수업 적용] 06. Monkey-Patching
/// 파이썬은 실행 중에 FrenchDeck.__setitem__ = set_card 처럼 클래스에 메서드를 붙였다.
/// Dart는 실행 중 클래스 수정이 안 되는 대신, extension으로 원본 코드를 고치지 않고
/// 기존 타입(Iterable<Restaurant>)에 메서드를 "덧붙일" 수 있다. (컴파일 시점에 정해짐)
extension RestaurantQuery on Iterable<Restaurant> {
  /// 음식 종류, 검색어, 찜 여부로 거른다. 원본은 건드리지 않고 새 묶음을 만든다.
  RestaurantDeck filter({
    String? category,
    String query = '',
    Set<String>? onlyIds,
  }) {
    final q = query.trim().toLowerCase();
    return RestaurantDeck(where((r) {
      if (category != null && r.category != category) return false;
      if (onlyIds != null && !onlyIds.contains(r.id)) return false;
      if (q.isEmpty) return true;
      return r.name.toLowerCase().contains(q) ||
          r.menu.toLowerCase().contains(q) ||
          r.tags.any((t) => t.toLowerCase().contains(q));
    }));
  }

  /// 정렬한 "새" 목록을 돌려준다.
  ///
  /// [수업 적용] 05. 단순 할당은 사본을 만들지 않는다: `final list = data; list.sort()`는
  /// 원본 data까지 정렬해 버린다(같은 객체를 가리키는 별명이므로). 그래서 반드시
  /// List.of()로 사본을 만든 뒤 정렬한다. (Restaurant.load()가 돌려주는 목록은 수정 불가라
  /// 실수로 원본을 정렬하면 바로 오류가 나서 알 수 있다.)
  RestaurantDeck orderedBy(RestaurantSort sort) {
    final copy = List.of(this); // 얕은 복사: 리스트만 새로, 안의 객체는 공유
    switch (sort) {
      case RestaurantSort.distance:
        copy.sort((a, b) => (a.distanceFromCampus ?? double.infinity)
            .compareTo(b.distanceFromCampus ?? double.infinity));
      case RestaurantSort.name:
        copy.sort((a, b) => a.name.compareTo(b.name));
    }
    return RestaurantDeck(copy);
  }
}
