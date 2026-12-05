import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

/// 학사일정 한 건 (assets/data/academic_schedule.json)
class AcademicEvent {
  final String title;
  final DateTime start;
  final DateTime end; // 하루짜리 일정이면 start와 같음
  final String type;

  const AcademicEvent({
    required this.title,
    required this.start,
    required this.end,
    required this.type,
  });

  factory AcademicEvent.fromJson(Map<String, dynamic> json) {
    final start = DateTime.parse(json['start'] as String);
    final endText = json['end'] as String?;
    return AcademicEvent(
      title: json['title'] as String,
      start: start,
      end: endText == null ? start : DateTime.parse(endText),
      type: json['type'] as String? ?? 'event',
    );
  }

  bool get isSingleDay => _dateOnly(start) == _dateOnly(end);

  bool isOngoing(DateTime now) {
    final today = _dateOnly(now);
    return !today.isBefore(_dateOnly(start)) && !today.isAfter(_dateOnly(end));
  }

  bool isPast(DateTime now) => _dateOnly(now).isAfter(_dateOnly(end));

  /// 'D-3', 'D-Day', '진행중', '종료'
  String dDayLabel(DateTime now) {
    if (isPast(now)) return '종료';
    if (isOngoing(now)) return isSingleDay ? 'D-Day' : '진행중';
    final days = _dateOnly(start).difference(_dateOnly(now)).inDays;
    return 'D-$days';
  }

  /// '12.14(월)' 또는 '12.14(월) ~ 12.18(금)'
  String get periodLabel {
    if (isSingleDay) return formatShortDate(start);
    return '${formatShortDate(start)} ~ ${formatShortDate(end)}';
  }

  String get typeLabel => _typeInfo[type]?.label ?? '일정';
  Color get typeColor => _typeInfo[type]?.color ?? Colors.blueGrey;
  IconData get typeIcon => _typeInfo[type]?.icon ?? Icons.event;

  static const Map<String, _TypeInfo> _typeInfo = {
    'course': _TypeInfo('수강', Colors.indigo, Icons.menu_book),
    'tuition': _TypeInfo('등록금', Colors.teal, Icons.payments_outlined),
    'grade': _TypeInfo('성적', Color(0xFF7C3AED), Icons.fact_check_outlined),
    'event': _TypeInfo('행사', Color(0xFF004098), Icons.celebration_outlined),
    'vacation': _TypeInfo('계절학기', Colors.orange, Icons.beach_access),
    'holiday': _TypeInfo('공휴일', Color(0xFFDC2626), Icons.flag_outlined),
    'exam': _TypeInfo('시험', Colors.red, Icons.edit_note),
  };

  /// 일정 화면 필터 칩 순서 (type, 라벨)
  static const List<(String, String)> filterTypes = [
    ('course', '수강'),
    ('tuition', '등록금'),
    ('grade', '성적'),
    ('event', '행사'),
    ('vacation', '계절학기'),
    ('holiday', '공휴일'),
  ];

  bool get isHoliday => type == 'holiday';
}

class _TypeInfo {
  final String label;
  final Color color;
  final IconData icon;
  const _TypeInfo(this.label, this.color, this.icon);
}

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

String formatShortDate(DateTime d) =>
    '${d.month}.${d.day}(${_weekdays[d.weekday - 1]})';

/// JSON을 읽어 시작일 순으로 정렬해 돌려준다. 앱 실행 중 한 번만 읽는다.
class AcademicScheduleRepository {
  AcademicScheduleRepository._();
  static final instance = AcademicScheduleRepository._();

  static const _assetPath = 'assets/data/academic_schedule.json';
  Future<List<AcademicEvent>>? _cache;

  /// 출처 표시용 (JSON의 sourceName, source, updatedAt). loadAll() 후에 채워진다.
  String? sourceName;
  String? sourceUrl;
  String? updatedAt;

  Future<List<AcademicEvent>> loadAll() {
    return _cache ??= _load();
  }

  /// 아직 끝나지 않은 일정 중 가까운 순으로 [limit]개.
  /// 홈 타일에서는 공휴일을 빼서 수강신청·등록금 같은 학사 일정이 먼저 보이게 한다.
  Future<List<AcademicEvent>> loadUpcoming({
    int limit = 3,
    bool includeHolidays = true,
  }) async {
    final now = DateTime.now();
    final all = await loadAll();
    return all
        .where((e) => !e.isPast(now))
        .where((e) => includeHolidays || !e.isHoliday)
        .take(limit)
        .toList();
  }

  Future<List<AcademicEvent>> _load() async {
    final text = await rootBundle.loadString(_assetPath);
    final json = jsonDecode(text) as Map<String, dynamic>;
    sourceName = json['sourceName'] as String?;
    sourceUrl = json['source'] as String?;
    updatedAt = json['updatedAt'] as String?;
    final events = (json['events'] as List)
        .map((e) => AcademicEvent.fromJson(e as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    return events;
  }
}
