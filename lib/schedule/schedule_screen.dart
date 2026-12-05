import 'package:flutter/material.dart';

import '../app/app_theme.dart';
import '../app/widgets/page_header.dart';
import '../app/widgets/pill_chip.dart';
import '../notifications/notification_center.dart';
import 'academic_event.dart';

/// 전체 학사일정 화면.
/// - 월별로 묶어서 보여주고, 종류(수강·등록금·성적…)별로 걸러 볼 수 있다.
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
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const AppPageHeader(subtitle: '수강신청 · 등록금 · 성적', title: '학교 주요 일정'),
            _buildFilters(),
            Expanded(child: _buildList()),
          ],
        ),
      ),
    );
  }

  Widget _buildFilters() {
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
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
              child: Center(child: Text('다가오는 일정이 없어요.')),
            ));
          }

          String? currentMonth;
          for (final e in events) {
            final month = '${e.start.year}년 ${e.start.month}월';
            if (month != currentMonth) {
              currentMonth = month;
              children.add(Padding(
                padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
                child: Text(
                  month,
                  style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink),
                ),
              ));
            }
            children.add(_EventTile(event: e, now: now));
          }
          children.add(const _SourceNote());

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: children,
          );
        },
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
        style: const TextStyle(fontSize: 11, height: 1.5, color: AppColors.inkSub),
      ),
    );
  }
}

class _EventTile extends StatelessWidget {
  const _EventTile({required this.event, required this.now});

  final AcademicEvent event;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final past = event.isPast(now);
    final highlight = event.isOngoing(now);
    return Opacity(
      opacity: past ? 0.45 : 1,
      child: Card(
        margin: const EdgeInsets.only(bottom: 8),
        color: highlight
            ? event.typeColor.withValues(alpha: 0.10)
            : const Color(0xFFF5F6F8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: highlight
              ? BorderSide(color: event.typeColor, width: 1.5)
              : BorderSide.none,
        ),
        child: ListTile(
          contentPadding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(event.typeIcon, color: event.typeColor, size: 22),
          ),
          title: Text(event.title,
              style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text('${event.typeLabel} · ${event.periodLabel}'),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              DDayBadge(label: event.dDayLabel(now), color: event.typeColor),
              if (!past) _AlarmButton(event: event),
            ],
          ),
        ),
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
          color: on ? event.typeColor : const Color(0xFF6B7280),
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

/// 'D-3', '진행중' 같은 남은 날짜 배지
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
