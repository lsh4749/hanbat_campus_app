import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 찜한 맛집 id 목록. 기기에 저장돼서 앱을 껐다 켜도 남는다.
///
/// [수업 적용] 05. 객체 참조·가변성·재활용 — "가변 매개변수에 대한 방어적 프로그래밍"
/// 1) 가변형을 기본값으로 쓰지 않는다: `initial`의 기본값은 null이고, 매번 새 Set을 만든다.
///    (파이썬 `def __init__(self, passengers=[])` 의 "유령 승객" 문제 예방)
/// 2) 받은 컬렉션을 그대로 저장하지 않고 복사한다: 호출자가 넘긴 Set을 나중에 바꿔도
///    이 객체의 상태는 바뀌지 않는다. (TwilightBus 문제 예방)
/// 3) 밖으로 내보낼 때는 수정할 수 없는 뷰를 준다: 화면이 실수로 ids.add()를 해도
///    UnsupportedError가 나서 저장소를 거치지 않은 변경을 막는다.
class FavoriteStore extends ChangeNotifier {
  FavoriteStore({Iterable<String>? initial})
      : _ids = initial == null ? <String>{} : Set.of(initial);

  static const _prefsKey = 'restaurant_favorites';

  final Set<String> _ids;

  /// 읽기 전용 뷰 (원본 Set과 같은 객체를 가리키지만 수정은 막혀 있다)
  Set<String> get ids => UnmodifiableSetView(_ids);

  bool contains(String id) => _ids.contains(id);

  int get length => _ids.length;

  /// 저장된 찜 목록을 불러온다.
  static Future<FavoriteStore> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return FavoriteStore(initial: prefs.getStringList(_prefsKey));
    } catch (_) {
      // 저장소를 못 쓰는 환경(테스트 등)에서는 빈 목록으로 시작
      return FavoriteStore();
    }
  }

  /// 찜/찜 해제를 바꾸고, 바뀐 뒤의 상태(찜이면 true)를 돌려준다.
  bool toggle(String id) {
    final added = _ids.add(id);
    if (!added) _ids.remove(id);
    notifyListeners();
    _save();
    return added;
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // toList()로 복사본을 넘긴다. 저장 도중 _ids가 바뀌어도 영향이 없다.
      await prefs.setStringList(_prefsKey, _ids.toList());
    } catch (_) {
      // 저장 실패는 조용히 넘긴다 (다음 변경 때 다시 저장됨)
    }
  }
}
