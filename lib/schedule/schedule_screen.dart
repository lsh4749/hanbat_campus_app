import 'package:flutter/material.dart';

import '../app/app_theme.dart';
import '../app/widgets/page_header.dart';
import '../app/widgets/pill_chip.dart';
import '../notifications/notification_center.dart';
import 'academic_event.dart';

/// 전체 학사일정 화면.
/// - 월별로 흰 카드 하나에 묶어서 보여주고, 종류(수강·등록금·성적…)별로 걸러 볼 수 있다.
/// - 지난 일정은 기본으로 숨기고, 맨 위 버튼으로 펼쳐 볼 수 있다 (펼치면 흐리게 표시).
class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  late final Future<List<AcademicEvent>> _future =
      AcademicScheduleRepository.instance.loadAll();

  /// 선택한 일정 종류 (null이면 전체)
  String? _type;
  bool _showPast = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const AppPageHeader(subtitle: '수강신청 · 등록금 · 성적', title: '학사일정'),
            _buildFilters(),
            Expanded(child: _buildList()),
          ],
        ),
      ),
    );
  }

  Widget _buildFilters() {
    return SizedBox(
      height: 46,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
        children: [
          PillChip(
            label: '전체',
            selected: _type == null,
            onTap: () => setState(() => _type = null),
          ),
          for (final (type, label) in AcademicEvent.filterTypes) ...[
            const SizedBox(width: 6),
            PillChip(
              label: label,
              selected: _type == type,
              onTap: () => setState(() => _type = _type == type ? null : type),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildList() {
    return FutureBuilder<List<AcademicEvent>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('일정을 불러오지 못했어요.\n${snapshot.error}'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final now = DateTime.now();
        final ofType = snapshot.data!
            .where((e) => _type == null || e.type == _type)
            .toList();
        final pastCount = ofType.where((e) => e.isPast(now)).length;
        final events =
            _showPast ? ofType : ofType.where((e) => !e.isPast(now)).toList();

        // 시작한 달별로 묶기 (정렬은 저장소에서 이미 시작일 순)
        final months = <String, List<AcademicEvent>>{};
        for (final e in events) {
          months.putIfAbsent('${e.start.year}년 ${e.start.month}월', () => []).add(e);
        }

        final children = <Widget>[];
        if (pastCount > 0) {
          children.add(Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => _showPast = !_showPast),
              icon: Icon(_showPast
                  ? Icons.expand_less_rounded
                  : Icons.history_rounded),
              label: Text(_showPast ? '지난 일정 숨기기' : '지난 일정 $pastCount개 보기'),
            ),
          ));
        }
        if (events.isEmpty) {
          children.add(const Padding(
            padding: EdgeInsets.only(top: 48),
            child: Center(
              child: Text('다가오는 일정이 없어요.',
                  style: TextStyle(color: AppColors.muted)),
            ),
          ));
        }
        months.forEach((month, list) {
          children.add(Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
            child: Text(month,
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink)),
          ));
          children.add(Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                children: [
                  for (var i = 0; i < list.length; i++) ...[
                    if (i > 0) const Divider(height: 1, color: AppColors.divider),
                    _EventRow(event: list[i], now: now),
                  ],
                ],
              ),
            ),
          ));
        });
        children.add(const _SourceNote());

        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: children,
        );
      },
    );
  }
}

/// 한글이 글자 중간에서 줄바꿈되지 않도록(예: "등록\n금") 단어 안 글자 사이에
/// 줄바꿈 금지 문자(U+2060)를 넣는다. 줄바꿈은 띄어쓰기에서만 일어난다.
String keepAll(String text) => text
    .split(' ')
    .map((word) => word.split('').join('\u2060'))
    .join(' ');

class _EventRow extends StatelessWidget {
  const _EventRow({required this.event, required this.now});

  final AcademicEvent event;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final past = event.isPast(now);
    final dDay = event.dDayLabel(now);
    final strong = dDay == 'D-Day' || dDay == '진행중';
    return Opacity(
      opacity: past ? 0.45 : 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Row(
          children: [
            Container(
              width: 52,
              padding: const EdgeInsets.symmetric(vertical: 5),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: strong
                    ? event.typeColor
                    : event.typeColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(dDay,
                  maxLines: 1,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: strong ? Colors.white : event.typeColor)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(keepAll(event.title),
                        style: const TextStyle(
                            fontSize: 14,
                            height: 1.4,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink)),
                    const SizedBox(height: 2),
                    Text('${event.typeLabel} · ${event.periodLabel}',
                        style: const TextStyle(
                            fontSize: 13, color: AppColors.muted)),
                  ],
                ),
              ),
            ),
            if (!past) _AlarmButton(event: event),
          ],
        ),
      ),
    );
  }
}

/// 목록 맨 아래 출처 표시: 어디서 가져온 일정인지, 언제 기준인지
class _SourceNote extends StatelessWidget {
  const _SourceNote();

  @override
  Widget build(BuildContext context) {
    final repo = AcademicScheduleRepository.instance;
    final name = repo.sourceName ?? '국립한밭대학교 홈페이지 학사일정';
    final date = repo.updatedAt?.replaceAll('-', '.');
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 0),
      child: Text(
        '출처: $name${date == null ? '' : ' ($date 기준)'}\n'
        '${repo.sourceUrl ?? ''}\n'
        '학교 사정에 따라 일정이 바뀔 수 있으니 중요한 일정은 학교 공지를 함께 확인해 주세요.',
        style: const TextStyle(fontSize: 11, height: 1.5, color: AppColors.muted),
      ),
    );
  }
}

/// 일정 알림 켜기/끄기 버튼. 켜 두면 시작 하루 전(그리고 당일)에 알림함으로 알려준다.
class _AlarmButton extends StatelessWidget {
  const _AlarmButton({required this.event});

  final AcademicEvent event;

  @override
  Widget build(BuildContext context) {
    final center = NotificationCenter.instance;
    return ListenableBuilder(
      listenable: center,
      builder: (context, _) {
        final on = center.isAlarmOn(event);
        return IconButton(
          tooltip: on ? '알림 끄기' : '하루 전에 알림 받기',
          isSelected: on,
          icon: const Icon(Icons.notifications_none_rounded),
          selectedIcon: const Icon(Icons.notifications_active_rounded),
          color: on ? AppColors.navy : const Color(0xFF9CA3AF),
          onPressed: () async {
            final nowOn = await center.toggleAlarm(event);
            if (!context.mounted) return;
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(
                content: Text(nowOn
                    ? "'${event.title}' 하루 전에 알려드릴게요."
                    : "'${event.title}' 알림을 껐어요."),
              ));
          },
        );
      },
    );
  }
}

/// 'D-3', '진행중' 같은 남은 날짜 배지 (다른 화면에서 쓸 수 있게 남겨 둠)
class DDayBadge extends StatelessWidget {
  const DDayBadge({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final strong = label == 'D-Day' || label == '진행중';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: strong ? color : color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: strong ? Colors.white : color,
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
      ),
    );
  }
}
