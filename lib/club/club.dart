import 'package:cloud_firestore/cloud_firestore.dart';

/// 소모임 모집글 한 건을 나타내는 모델.
///
/// Firestore `clubs` 컬렉션 문서 구조:
/// - category: '운동' | '게임' | '스터디' | '공모전' | '자유'
/// - title, location, description: String
/// - meetAt: 모임 일시 (Timestamp). 이 시간이 지나면 자동으로 '모임 종료'
/// - time: 화면 표시용 일시 문자열 (예전 글 호환용, meetAt이 없으면 이걸 보여줌)
/// - creatorId: 작성자 uid (Firebase 익명 로그인)
/// - creatorNickname: 작성자 익명 닉네임 (예: '용감한 너구리')
/// - participants: 참여자 uid 목록 (작성자 포함)
/// - currentMembers: participants 길이와 항상 같게 유지 (보안 규칙에서 검사)
/// - maxMembers: 정원 (2~30)
/// - isClosedEarly: 모임장 조기 마감 여부
/// - closedAt: 조기 마감한 시각 (서버 시간, 마감을 풀면 삭제)
/// - createdAt, updatedAt: 서버 시간
class Club {
  static const List<String> categories = ['운동', '게임', '스터디', '공모전', '자유'];

  final String id;
  final String category;
  final String title;
  final String location;
  final String time;
  final DateTime? meetAt;
  final String description;
  final String creatorId;
  final String creatorNickname;
  final List<String> participants;
  final int maxMembers;
  final bool isClosedEarly;
  final DateTime? closedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const Club({
    required this.id,
    required this.category,
    required this.title,
    required this.location,
    required this.time,
    required this.description,
    required this.creatorId,
    required this.creatorNickname,
    required this.participants,
    required this.maxMembers,
    required this.isClosedEarly,
    this.meetAt,
    this.closedAt,
    this.createdAt,
    this.updatedAt,
  });

  /// 인원 수는 참여자 목록 길이 하나로만 계산한다.
  int get currentMembers => participants.length;
  bool get isFull => currentMembers >= maxMembers;

  /// 모임 시간이 지났는지 (meetAt이 없는 예전 글은 종료되지 않음)
  bool get isExpired => meetAt != null && DateTime.now().isAfter(meetAt!);

  /// 끝난 모임이 목록에 남아 있는 시간
  static const Duration hideAfter = Duration(hours: 24);

  /// 모임이 끝난 시각.
  /// - 조기 마감했으면 마감한 시각 (모임 일시가 더 이르면 모임 일시)
  /// - 아니면 처음 정한 모임 일시 (정원이 안 찼거나 마감을 안 눌러도 적용)
  DateTime? get endedAt {
    final closed = isClosedEarly ? (closedAt ?? updatedAt) : null;
    if (closed == null) return meetAt;
    if (meetAt == null) return closed;
    return closed.isBefore(meetAt!) ? closed : meetAt;
  }

  /// 끝난 지 24시간이 지나 목록에서 숨길 모임 (문서는 Firestore에 남아 있음)
  bool get isHidden {
    final ended = endedAt;
    return ended != null && DateTime.now().isAfter(ended.add(hideAfter));
  }

  bool get isRecruiting => !isFull && !isClosedEarly && !isExpired;

  /// 정원의 50%를 넘게 모인 인기 모임 (홈 화면 불꽃 표시)
  bool get isHot => maxMembers > 0 && currentMembers / maxMembers > 0.5;

  /// 한 번이라도 수정됐는지 (작성 후 1분 넘게 지나서 바뀐 경우만 표시)
  bool get isEdited =>
      updatedAt != null &&
      createdAt != null &&
      updatedAt!.difference(createdAt!).inMinutes >= 1;

  String get statusLabel {
    if (isExpired) return '모임 종료';
    if (isClosedEarly) return '조기 마감';
    if (isFull) return '모집 마감';
    return '모집중';
  }

  /// 화면에 보여줄 일시. meetAt이 있으면 '11.24(화) 19:00' 형식
  String get timeLabel => meetAt == null ? time : formatMeetAt(meetAt!);

  factory Club.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    return Club(
      id: doc.id,
      category: data['category'] as String? ?? '자유',
      title: data['title'] as String? ?? '제목 없음',
      location: data['location'] as String? ?? '',
      time: data['time'] as String? ?? '',
      meetAt: (data['meetAt'] as Timestamp?)?.toDate(),
      description: data['description'] as String? ?? '',
      creatorId: data['creatorId'] as String? ?? '',
      creatorNickname: data['creatorNickname'] as String? ?? '익명',
      // [수업 적용] 객체 참조와 가변성 (05강): Firestore가 준 리스트를 그대로 쓰지 않고
      // 사본(List.from)을 만들어 저장한다. 원본이 바뀌어도 모델이 같이 바뀌는 별명(alias) 문제를 막는다.
      participants: List<String>.from(data['participants'] ?? const []),
      maxMembers: (data['maxMembers'] as num?)?.toInt() ?? 4,
      isClosedEarly: data['isClosedEarly'] as bool? ?? false,
      closedAt: (data['closedAt'] as Timestamp?)?.toDate(),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }
}

const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

/// 항상 실제 날짜로 표시: '11.24(화) 19:00'
/// ('오늘/내일'은 글을 본 날짜에 따라 의미가 달라져 헷갈리므로 쓰지 않음)
String formatMeetAt(DateTime t) {
  final hm =
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  return '${t.month}.${t.day}(${_weekdays[t.weekday - 1]}) $hm';
}

/// uid로 항상 같은 익명 닉네임을 만든다. (예: '용감한 너구리')
/// 같은 기기(같은 uid)는 앱을 다시 켜도 같은 닉네임이 나온다.
// [수업 적용] 자료구조·알고리즘 (해시): 문자열 다항식 해시(hash*31+글자)를 계산하고
// 나머지 연산으로 형용사 16개 × 동물 16개 = 256가지 중 하나를 고른다.
// 같은 uid는 항상 같은 닉네임 → 닉네임을 DB에 따로 저장할 필요가 없다.
String nicknameFor(String uid) {
  const adjectives = [
    '용감한', '졸린', '배고픈', '신난', '수줍은', '부지런한', '느긋한', '씩씩한',
    '똑똑한', '다정한', '엉뚱한', '활발한', '조용한', '반짝이는', '행복한', '든든한',
  ];
  const nouns = [
    '너구리', '고양이', '펭귄', '다람쥐', '수달', '부엉이', '여우', '판다',
    '토끼', '거북이', '햄스터', '참새', '고슴도치', '돌고래', '코알라', '한밭이',
  ];
  // 간단한 문자열 해시 (기기·실행마다 결과가 같도록 직접 계산)
  var hash = 0;
  for (final code in uid.codeUnits) {
    hash = (hash * 31 + code) & 0x7fffffff;
  }
  final adjective = adjectives[hash % adjectives.length];
  final noun = nouns[(hash ~/ adjectives.length) % nouns.length];
  return '$adjective $noun';
}
