import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:hanbat_campus_app/restaurant/tombola.dart';

/// [수업 적용] 06. Tombola Runner (강의 예제 15)
/// 세 가지 구현(BingoCage, LotteryBlower, TomboList)이 같은 규약을 지키는지
/// 같은 테스트로 한꺼번에 검사한다.
void main() {
  final factories = <String, Tombola<int> Function(Iterable<int>)>{
    'BingoCage': (items) => BingoCage(items, math.Random(1)),
    'LotteryBlower': (items) => LotteryBlower(items, math.Random(1)),
    'TomboList': (items) => TomboList(items, math.Random(1)),
  };

  for (final MapEntry(key: name, value: make) in factories.entries) {
    group(name, () {
      test('Tombola 타입으로 검사된다 (가상 서브클래스 포함)', () {
        expect(make([1]), isA<Tombola<int>>());
      });

      test('중복 없이 전부 한 번씩 뽑힌다', () {
        final t = make(List.generate(10, (i) => i));
        final picked = [for (var i = 0; i < 10; i++) t.pick()];
        expect(picked.toSet(), Set.of(List.generate(10, (i) => i)));
        expect(t.loaded, isFalse);
      });

      test('비었을 때 pick()은 TombolaEmptyError', () {
        final t = make(const []);
        expect(t.pick, throwsA(isA<TombolaEmptyError>()));
      });

      test('inspect()는 남은 항목을 주고, 추첨기 상태를 바꾸지 않는다', () {
        final t = make([3, 1, 2]);
        expect(t.inspect().toSet(), {1, 2, 3});
        expect(t.inspect().length, 3); // 다시 불러도 그대로
        expect(t.loaded, isTrue);
      });

      test('load()로 다시 채울 수 있다', () {
        final t = make([1]);
        t.pick();
        t.load([7, 8]);
        expect(t.inspect().toSet(), {7, 8});
      });
    });
  }

  test('[05] 방어적 복사: 뽑아도 넘겨준 원본 리스트는 줄어들지 않는다', () {
    final source = [1, 2, 3];
    final cage = BingoCage(source);
    cage.pick();
    cage.pick();
    expect(source, [1, 2, 3]);
  });
}
