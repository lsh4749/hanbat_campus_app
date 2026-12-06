import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../app/widgets/hanbat_ui.dart';
import '../academic_event.dart';
import '../schedule_screen.dart';

/// 홈 화면의 "학사일정" 카드. 다가오는 일정 2개를 D-day와 함께 보여준다.
/// (공휴일은 빼고 수강신청·등록금 같은 학사 일정 위주)
class SchedulePreviewCard extends StatefulWidget {
  const SchedulePreviewCard({super.key, this.onOpen});

  /// 카드를 눌렀을 때 동작. 없으면 일정 화면을 새로 연다.
  final VoidCallback? onOpen;

  @override
  State<SchedulePreviewCard> createState() => _SchedulePreviewCardState();
}

class _SchedulePreviewCardState extends State<SchedulePreviewCard> {
  late final Future<List<AcademicEvent>> _future = AcademicScheduleRepository
      .instance
      .loadUpcoming(limit: 2, includeHolidays: false);

  void _open() {
    if (widget.onOpen != null) {
      widget.onOpen!();
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ScheduleScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return WhiteCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.all(16),
      semanticLabel: '학사일정 전체보기',
      onTap: _open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Expanded(
                child: Text('학사일정',
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink)),
              ),
              Icon(Icons.chevron_right_rounded, color: Color(0xFF9CA3AF)),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: FutureBuilder<List<AcademicEvent>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const _Note('일정을 불러오지 못했어요');
                }
                if (!snapshot.hasData) return const SizedBox.shrink();
                final events = snapshot.data!;
                if (events.isEmpty) return const _Note('다가오는 일정 없음');
                final now = DateTime.now();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < events.length; i++) ...[
                      if (i > 0)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Divider(height: 1, color: AppColors.divider),
                        ),
                      _Item(event: events[i], now: now),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({required this.event, required this.now});

  final AcademicEvent event;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(event.dDayLabel(now),
                style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: AppColors.navy)),
            const Spacer(),
            Text(formatShortDate(event.start),
                style: const TextStyle(fontSize: 12, color: AppColors.muted)),
          ],
        ),
        const SizedBox(height: 2),
        Text(event.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.ink)),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(text,
        style: const TextStyle(fontSize: 13, color: AppColors.muted));
  }
}
