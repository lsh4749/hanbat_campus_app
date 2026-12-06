import 'dart:math' as math;

/// [수업 적용] 06. Interface: From Protocols to ABCs — Tombola 예제를 Dart로 옮긴 것.
///
/// "중복 없이 무작위로 하나씩 뽑는 추첨기"의 규약(ABC)이다.
/// 맛집 화면의 [오늘의 맛집 뽑기]가 이 추첨기를 쓴다. 한 번 나온 맛집은
/// 목록을 다 돌 때까지 다시 나오지 않는다.
///
/// | 파이썬 (강의)                    | Dart (이 파일)                       |
/// | ------------------------------- | ----------------------------------- |
/// | class Tombola(abc.ABC)          | abstract class Tombola<T>           |
/// | @abstractmethod load / pick     | 몸통 없는 메서드 load / pick         |
/// | 구상 메서드 loaded / inspect     | 몸통 있는 메서드 loaded / inspect    |
/// | 비어 있으면 LookupError          | 비어 있으면 [TombolaEmptyError]      |
/// | 서브클래스 BingoCage            | class BingoCage extends Tombola      |
/// | register 한 가상 서브클래스      | class TomboList implements Tombola   |
abstract class Tombola<T> {
  /// 항목들을 추첨기에 넣는다.
  void load(Iterable<T> items);

  /// 무작위로 하나를 꺼내 돌려준다. 비어 있으면 [TombolaEmptyError]를 던진다.
  T pick();

  /// 구상 메서드: 하나라도 남아 있는가?
  ///
  /// 강의의 Tombola.loaded()처럼 inspect()를 불러 확인한다. 전부 꺼냈다가
  /// 다시 넣으므로 느리다. 서브클래스가 더 빠르게 오버라이드하면 된다.
  bool get loaded => inspect().isNotEmpty;

  /// 구상 메서드: 남은 항목을 (꺼낸 순서와 무관하게) 돌려준다.
  ///
  /// 규약에 있는 load/pick만으로 구현했기 때문에 어떤 서브클래스든 그대로 쓸 수 있다.
  /// 대신 모두 꺼냈다가 다시 넣어서 비효율적이다 (강의 29p).
  List<T> inspect() {
    final items = <T>[];
    while (true) {
      try {
        items.add(pick());
      } on TombolaEmptyError {
        break;
      }
    }
    load(items);
    return List.unmodifiable(items);
  }
}

/// 추첨기가 비었을 때 던지는 예외.
///
/// 파이썬에서 LookupError가 IndexError·KeyError를 모두 감싸듯, 서브클래스가
/// 리스트(RangeError)든 맵이든 무엇을 쓰든 바깥에서는 이 예외 하나만 잡으면 된다.
class TombolaEmptyError extends StateError {
  TombolaEmptyError([super.message = '추첨기가 비었어요']);
}

/// 구현 1: 리스트를 섞어 두고 끝에서부터 꺼낸다 (강의 예제 12, bingo.py).
///
/// load·pick만 구현하고 loaded·inspect는 Tombola의 것을 그대로 물려받는다
/// (lazy inheritance).
class BingoCage<T> extends Tombola<T> {
  BingoCage([Iterable<T> items = const [], math.Random? random])
      : _random = random ?? math.Random() {
    load(items);
  }

  final math.Random _random;
  final List<T> _items = [];

  @override
  void load(Iterable<T> items) {
    // [수업 적용] 05. 방어적 프로그래밍: 받은 리스트를 그대로 쓰지 않고 복사해서 넣는다.
    // 그래서 pick()이 항목을 꺼내도 호출자의 원본 리스트는 줄어들지 않는다
    // (강의의 TwilightBus 문제 예방).
    _items.addAll(items);
    _items.shuffle(_random);
  }

  @override
  T pick() {
    // 빈 리스트에서 removeLast()를 하면 RangeError가 난다.
    // 그 오류 대신 규약에 정한 예외로 바꿔 던진다 (강의: IndexError → LookupError).
    if (_items.isEmpty) throw TombolaEmptyError();
    return _items.removeLast();
  }

  /// 파이썬의 __call__ 처럼 cage() 로도 뽑을 수 있다.
  T call() => pick();
}

/// 구현 2: 무작위 위치에서 꺼낸다 (강의 예제 13, lotto.py).
///
/// loaded·inspect를 오버라이드해서 Tombola의 비효율적인 기본 구현을 피한다.
class LotteryBlower<T> extends Tombola<T> {
  LotteryBlower([Iterable<T> items = const [], math.Random? random])
      : _random = random ?? math.Random(),
        _balls = List.of(items); // 복사본을 만든다 (원본과 별명 X)

  final math.Random _random;
  final List<T> _balls;

  @override
  void load(Iterable<T> items) => _balls.addAll(items);

  @override
  T pick() {
    if (_balls.isEmpty) throw TombolaEmptyError();
    return _balls.removeAt(_random.nextInt(_balls.length));
  }

  @override
  bool get loaded => _balls.isNotEmpty;

  @override
  List<T> inspect() => List.unmodifiable(_balls);
}

/// 구현 3: 가상 서브클래스 (강의 예제 14, tombolist.py).
///
/// 파이썬의 `@Tombola.register`는 상속 없이 "Tombola 규약을 지킨다"고 등록만 한다.
/// Dart의 `implements`가 같은 역할이다.
/// - `x is Tombola`가 true가 된다 (isinstance처럼 타입 검사 통과).
/// - 하지만 Tombola의 구상 메서드(loaded, inspect)는 물려받지 못하므로
///   모든 메서드를 직접 구현해야 한다. (빠뜨리면 컴파일 오류 = Fail Fast)
class TomboList<T> implements Tombola<T> {
  TomboList([Iterable<T> items = const [], math.Random? random])
      : _random = random ?? math.Random(),
        _items = List.of(items);

  final math.Random _random;
  final List<T> _items;

  @override
  void load(Iterable<T> items) => _items.addAll(items);

  @override
  T pick() {
    if (_items.isEmpty) throw TombolaEmptyError();
    return _items.removeAt(_random.nextInt(_items.length));
  }

  @override
  bool get loaded => _items.isNotEmpty;

  @override
  List<T> inspect() => List.unmodifiable(_items);
}
