class ChatTimeFormatter {
  ChatTimeFormatter._();

  static String formatAmPmTime(DateTime dateTime) {
    final period = dateTime.hour >= 12 ? '오후' : '오전';
    // 0시(자정)와 12시(정오)는 0이 아닌 12시로 표기.
    final hour12 = dateTime.hour % 12 == 0 ? 12 : dateTime.hour % 12;
    final minute = dateTime.minute.toString().padLeft(2, '0');
    return '$period $hour12:$minute';
  }

  static String formatRelativeTime(DateTime dateTime, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final dayDiff = _calendarDayDiff(from: dateTime, to: current);

    // 시계 오차로 미래 시각이 들어와도 오늘 시각으로 처리.
    if (dayDiff <= 0) return formatAmPmTime(dateTime);
    if (dayDiff == 1) return '어제';
    if (dayDiff <= 6) return '$dayDiff일 전';
    if (dayDiff < 28) return '${dayDiff ~/ 7}주 전';

    // 4주(28일) 이상은 년 단위로 올리지 않고 계속 'N달 전'으로 표기.
    return '${_monthsBetween(from: dateTime, to: current)}달 전';
  }

  static String formatDateDivider(DateTime dateTime) {
    return '${dateTime.month}월 ${dateTime.day}일 ${formatAmPmTime(dateTime)}';
  }

  static bool shouldShowDateDivider(DateTime? previous, DateTime current) {
    if (previous == null) return true;
    if (_isDifferentDate(previous, current)) return true;
    return current.difference(previous).inMinutes.abs() >= 30;
  }

  static int _calendarDayDiff({required DateTime from, required DateTime to}) {
    final fromDate = DateTime(from.year, from.month, from.day);
    final toDate = DateTime(to.year, to.month, to.day);
    return toDate.difference(fromDate).inDays;
  }

  static int _monthsBetween({required DateTime from, required DateTime to}) {
    var months = (to.year - from.year) * 12 + (to.month - from.month);
    // 아직 해당 월의 일자에 도달하지 않았으면 1달 덜 지난 것으로 보정.
    if (to.day < from.day) {
      months -= 1;
    }
    // 28~30일 경계에서 0달로 떨어지는 경우 최소 1달로 보장.
    return months < 1 ? 1 : months;
  }

  static bool _isDifferentDate(DateTime a, DateTime b) {
    return a.year != b.year || a.month != b.month || a.day != b.day;
  }
}
