import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../chat/chat_repository.dart';
import 'carpool_party.dart';

/// 파티 모집(새로 만들기) 또는 수정 창.
/// 새로 만들면 파티 전용 채팅방도 함께 만들고 방장을 넣어 둔다.
Future<void> showCarpoolPartyForm(
  BuildContext context, {
  CarpoolParty? existing,
  required String userId,
  required String nickname,
}) {
  final isEdit = existing != null;
  String rideType = existing?.rideType ?? '택시';
  final departureCtrl =
      TextEditingController(text: existing?.departure ?? '유성온천역 7번 출구');
  final destinationCtrl =
      TextEditingController(text: existing?.destination ?? '한밭대 정문');
  final timeCtrl =
      TextEditingController(text: existing?.departureTime ?? '10분 뒤 출발');
  final openChatCtrl = TextEditingController(text: existing?.openChatUrl ?? '');
  final noteCtrl = TextEditingController(text: existing?.note ?? '');
  int maxMembers = existing?.maxMembers ?? 4;

  // 수정할 때 정원은 지금 인원보다 적게 줄일 수 없다.
  final minMembers = existing == null ? 2 : existing.memberIds.length.clamp(2, 4);
  final memberOptions = [for (var n = minMembers; n <= 4; n++) n];
  if (!memberOptions.contains(maxMembers)) maxMembers = memberOptions.last;

  bool saving = false;

  return showDialog(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          Future<void> submit() async {
            final departure = departureCtrl.text.trim();
            final destination = destinationCtrl.text.trim();
            if (departure.isEmpty || destination.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('출발지와 도착지를 입력해 주세요.')),
              );
              return;
            }
            setDialogState(() => saving = true);

            final fields = {
              'rideType': rideType,
              'departure': departure,
              'destination': destination,
              'departureTime': timeCtrl.text.trim(),
              'maxMembers': maxMembers,
              'openChatUrl': openChatCtrl.text.trim(),
              'note': noteCtrl.text.trim(),
            };

            try {
              if (existing != null) {
                await existing.ref.update({
                  ...fields,
                  'isClosed': existing.memberIds.length >= maxMembers,
                });
              } else {
                final ref = await CarpoolRepository.instance.parties.add({
                  ...fields,
                  'memberIds': [userId],
                  'memberNicks': [nickname],
                  'hostId': userId,
                  'hostNick': nickname,
                  'isClosed': false,
                  'createdAt': FieldValue.serverTimestamp(),
                });
                // 파티 채팅방을 미리 만들어 둔다. 실패해도 처음 입장할 때 다시 만든다.
                final typeLabel = rideType == '자차' ? '자차 동승' : '택시 카풀';
                try {
                  await ChatRepository.instance.ensureRoom(
                    roomId: 'carpool_${ref.id}',
                    roomTitle: '[$typeLabel] $departure → $destination',
                  );
                } catch (_) {}
              }
            } on FirebaseException {
              setDialogState(() => saving = false);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('저장하지 못했어요. 네트워크를 확인해 주세요.')),
                );
              }
              return;
            }

            if (dialogContext.mounted) Navigator.pop(dialogContext);
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(isEdit
                      ? '파티 정보를 수정했어요.'
                      : '파티를 만들었어요! 파티 채팅방도 열렸어요.'),
                ),
              );
            }
          }

          return AlertDialog(
            title: Text(isEdit ? '동승 파티 수정' : '택시·자차 파티 모집'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                        value: '택시',
                        icon: Icon(Icons.local_taxi),
                        label: Text('택시 카풀'),
                      ),
                      ButtonSegment(
                        value: '자차',
                        icon: Icon(Icons.directions_car),
                        label: Text('자차 동승'),
                      ),
                    ],
                    selected: {rideType},
                    onSelectionChanged: (selected) {
                      setDialogState(() => rideType = selected.first);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: departureCtrl,
                    decoration: const InputDecoration(labelText: '출발지'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: destinationCtrl,
                    decoration: const InputDecoration(labelText: '도착지'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: timeCtrl,
                    decoration: const InputDecoration(
                      labelText: '출발 예정 시간',
                      hintText: '예: 08:40 또는 10분 뒤',
                    ),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<int>(
                    initialValue: maxMembers,
                    decoration: InputDecoration(
                      labelText: '모집 정원',
                      helperText: existing != null && minMembers > 2
                          ? '지금 참여 인원(${existing.memberIds.length}명)보다 줄일 수 없어요'
                          : null,
                    ),
                    items: [
                      for (final n in memberOptions)
                        DropdownMenuItem(value: n, child: Text('$n명')),
                    ],
                    onChanged: (val) {
                      if (val != null) setDialogState(() => maxMembers = val);
                    },
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: noteCtrl,
                    decoration: InputDecoration(
                      labelText:
                          rideType == '자차' ? '차량 정보 / 유류비 분담 안내' : '합류 위치 / 메모',
                      hintText: rideType == '자차'
                          ? '예: 아반떼 흰색, 유류비 2천원'
                          : '예: 7번 출구 편의점 앞 대기',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: openChatCtrl,
                    decoration: const InputDecoration(
                      labelText: '카카오톡 오픈채팅 링크 (선택)',
                      hintText: '앱 채팅방이 기본으로 열려요',
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(dialogContext),
                child: const Text('취소'),
              ),
              FilledButton(
                onPressed: saving ? null : submit,
                child: Text(isEdit ? '수정 완료' : '파티 등록'),
              ),
            ],
          );
        },
      );
    },
  );
}
