import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hanbat_campus_app/restaurant/favorite_store.dart';
import 'package:hanbat_campus_app/restaurant/restaurant_deck.dart';
import 'package:hanbat_campus_app/restaurant/restaurant_model.dart';

Restaurant _r(String id, {String category = '한식', double? lat, double? lng}) =>
    Restaurant(
      id: id,
      name: '가게$id',
      category: category,
      menu: '메뉴',
      hours: '11:00~21:00',
      lat: lat,
      lng: lng,
    );

void main() {
  group('[05] 정체성·동질성·불변성', () {
    test('== 는 값(id) 비교, identical 은 정체성 비교', () {
      final a = _r('1');
      final b = _r('1');
      expect(a == b, isTrue); // 동질성
      expect(identical(a, b), isFalse); // 정체성은 다름
    });

    test('tags: 넘겨준 리스트를 나중에 바꿔도 맛집은 바뀌지 않는다', () {
      final tags = ['혼밥'];
      final r = Restaurant(
          id: '1', name: 'a', category: '한식', menu: '', hours: '', tags: tags);
      tags.add('심야');
      expect(r.tags, ['혼밥']);
      expect(() => r.tags.add('x'), throwsUnsupportedError);
    });

    test('copyWith 는 원본을 그대로 두고 새 객체를 만든다', () {
      final r = _r('1');
      final r2 = r.copyWith(menu: '새 메뉴');
      expect(r.menu, '메뉴');
      expect(r2.menu, '새 메뉴');
      expect(identical(r, r2), isFalse);
    });
  });

  group('[06] 시퀀스 프로토콜 (RestaurantDeck)', () {
    final deck = RestaurantDeck([_r('1'), _r('2', category: '중식'), _r('3')]);

    test('length와 []만 구현해도 반복·contains·sublist(슬라이싱)를 쓸 수 있다', () {
      expect([for (final r in deck) r.id], ['1', '2', '3']);
      expect(deck.contains(_r('2')), isTrue);
      expect(deck.sublist(0, 2).length, 2);
    });

    test('불변 시퀀스라 shuffle 은 안 된다 (FrenchDeck 과 같음)', () {
      expect(() => deck.shuffle(), throwsUnsupportedError);
    });

    test('filter / countByCategory', () {
      expect(deck.filter(category: '한식').length, 2);
      expect(deck.countByCategory(), {'한식': 2, '중식': 1});
    });
  });

  test('[05] orderedBy 는 원본 순서를 바꾸지 않는다', () {
    final far = _r('far', lat: 36.36, lng: 127.31);
    final near = _r('near', lat: 36.3512, lng: 127.3008);
    final original = List<Restaurant>.unmodifiable([far, near]);
    final sorted = original.orderedBy(RestaurantSort.distance);
    expect(sorted.map((r) => r.id), ['near', 'far']);
    expect(original.map((r) => r.id), ['far', 'near']);
  });

  test('[05] FavoriteStore: 넘겨준 Set을 바꿔도 저장소는 그대로, ids 는 읽기 전용', () {
    final initial = {'r1'};
    final store = FavoriteStore(initial: initial);
    initial.add('r2');
    expect(store.ids, {'r1'});
    expect(() => store.ids.add('r3'), throwsUnsupportedError);
  });

  test('맛집 데이터: id 중복 없음, 종류는 룰렛 칸 중 하나, 좌표는 학교 3km 안', () {
    final list = Restaurant.parseList(
        File('assets/data/restaurants.json').readAsStringSync());
    expect(list.map((r) => r.id).toSet().length, list.length);
    for (final r in list) {
      expect(foodCategories, contains(r.category), reason: r.name);
      final d = r.distanceFromCampus;
      if (d != null) expect(d, lessThan(3000), reason: r.name);
    }
  });
}
