import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../chat/chat_screen.dart';

/// 택시 카풀 · 자차 동승 파티 하나 (Firestore carpool_parties 문서)
class CarpoolParty {
  const CarpoolParty({
    required this.id,
    required this.ref,
    required this.rideType,
    required this.departure,
    required this.destination,
    required this.departureTime,
    required this.openChatUrl,
    required this.note,
    required this.hostId,
    required this.hostNick,
    required this.maxMembers,
    required this.memberIds,
    required this.memberNicks,
    required this.createdAt,
  });

  final String id;
  final DocumentReference<Map<String, dynamic>> ref;

  /// '택시' 또는 '자차'
  final String rideType;
  final String departure;
  final String destination;
  final String departureTime;
  final String openChatUrl;
  final String note;
  final String hostId;
  final String hostNick;
  final int maxMembers;
  final List<String> memberIds;
  final List<String> memberNicks;
  final DateTime? createdAt;

  bool get isCar => rideType == '자차';
  String get typeLabel => isCar ? '자차 동승' : '택시 카풀';
  bool get isFull => memberIds.length >= maxMembers;
  bool isHost(String userId) => userId.isNotEmpty && hostId == userId;
  bool isMember(String userId) =>
      userId.isNotEmpty && (memberIds.contains(userId) || hostId == userId);

  /// 이 파티 전용 채팅방 id (소모임의 `club_<id>`와 같은 방식)
  String get chatRoomId => 'carpool_$id';
  String get chatTitle => '[$typeLabel] $departure → $destination';

  /// 참여자 순번의 닉네임 (예전 문서에 닉네임이 빠졌으면 '익명')
  String nickAt(int index) =>
      index < memberNicks.length ? memberNicks[index] : '익명';

  factory CarpoolParty.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    final created = data['createdAt'];
    return CarpoolParty(
      id: doc.id,
      ref: doc.reference,
      rideType: data['rideType'] as String? ?? '택시',
      departure: data['departure'] as String? ?? '',
      destination: data['destination'] as String? ?? '',
      departureTime: data['departureTime'] as String? ?? '',
      openChatUrl: data['openChatUrl'] as String? ?? '',
      note: data['note'] as String? ?? '',
      hostId: data['hostId'] as String? ?? '',
      hostNick: data['hostNick'] as String? ?? '익명',
      maxMembers: (data['maxMembers'] as num?)?.toInt() ?? 4,
      memberIds: List<String>.from(data['memberIds'] ?? const []),
      memberNicks: List<String>.from(data['memberNicks'] ?? const []),
      createdAt: created is Timestamp ? created.toDate() : null,
    );
  }
}

/// 참여 버튼을 눌렀을 때 실제로 일어난 일
enum JoinResult { joined, left, full, hostCannotLeave, gone, failed }

class CarpoolRepository {
  CarpoolRepository._();
  static final instance = CarpoolRepository._();

  final CollectionReference<Map<String, dynamic>> parties =
      FirebaseFirestore.instance.collection('carpool_parties');

  Stream<List<CarpoolParty>> watchAll() => parties
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((snap) => snap.docs.map(CarpoolParty.fromDoc).toList());

  Stream<CarpoolParty?> watch(String id) => parties
      .doc(id)
      .snapshots()
      .map((doc) => doc.exists ? CarpoolParty.fromDoc(doc) : null);

  /// 참여 중이면 취소하고, 아니면 참여한다. 정원 확인은 트랜잭션 안에서 한다.
  Future<JoinResult> toggleJoin(
    CarpoolParty party, {
    required String userId,
    required String nickname,
  }) async {
    if (userId.isEmpty) return JoinResult.failed;
    try {
      final result =
          await FirebaseFirestore.instance.runTransaction<JoinResult>((tx) async {
        final fresh = await tx.get(party.ref);
        if (!fresh.exists) return JoinResult.gone;
        final p = CarpoolParty.fromDoc(fresh);

        final ids = [...p.memberIds];
        final nicks = [...p.memberNicks];
        final index = ids.indexOf(userId);

        final JoinResult outcome;
        if (index != -1) {
          // 방장이 빠지면 파티를 관리할 사람이 없어져서 막는다 (방장은 삭제로 정리).
          if (p.isHost(userId)) return JoinResult.hostCannotLeave;
          ids.removeAt(index);
          if (index < nicks.length) nicks.removeAt(index);
          outcome = JoinResult.left;
        } else {
          if (ids.length >= p.maxMembers) return JoinResult.full;
          ids.add(userId);
          nicks.add(nickname);
          outcome = JoinResult.joined;
        }

        tx.update(party.ref, {
          'memberIds': ids,
          'memberNicks': nicks,
          'isClosed': ids.length >= p.maxMembers,
        });
        return outcome;
      });

      if (result == JoinResult.left) await _leaveChatRoom(party.chatRoomId);
      return result;
    } on FirebaseException {
      return JoinResult.failed;
    }
  }

  /// 파티와 그 채팅방을 함께 지운다.
  Future<void> delete(CarpoolParty party) async {
    await party.ref.delete();
    try {
      await FirebaseFirestore.instance
          .collection('chat_rooms')
          .doc(party.chatRoomId)
          .delete();
    } on FirebaseException {
      // 채팅방이 아직 없거나 지우지 못해도 파티 삭제는 이미 끝났다.
    }
  }

  /// 참여를 취소하면 그 파티 채팅방 목록에서도 빠진다.
  Future<void> _leaveChatRoom(String roomId) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      await FirebaseFirestore.instance.collection('chat_rooms').doc(roomId).update({
        'memberUids': FieldValue.arrayRemove([uid]),
      });
    } on FirebaseException {
      // 채팅방에 한 번도 안 들어갔으면 문서가 없다. 무시해도 된다.
    }
  }
}

/// 파티 전용 채팅방으로 이동한다. 처음 들어가면 채팅 화면이 방을 만든다.
void openCarpoolChat(BuildContext context, CarpoolParty party) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => ChatRoomScreen(
        roomId: party.chatRoomId,
        roomTitle: party.chatTitle,
      ),
    ),
  );
}

/// 참여·취소 결과를 화면 아래 알림으로 보여준다.
void showJoinResult(BuildContext context, JoinResult result, CarpoolParty party) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();

  final (String text, bool offerChat) = switch (result) {
    JoinResult.joined => ('동승 파티에 참여했어요! 채팅방에서 인사해 보세요.', true),
    JoinResult.left => ('참여를 취소했어요.', false),
    JoinResult.full => ('정원이 다 찼어요. 다른 파티를 찾아보세요.', false),
    JoinResult.hostCannotLeave => ('방장은 참여를 취소할 수 없어요. 파티를 삭제해 주세요.', false),
    JoinResult.gone => ('이미 삭제된 파티예요.', false),
    JoinResult.failed => ('참여 처리에 실패했어요. 네트워크를 확인해 주세요.', false),
  };

  messenger.showSnackBar(
    SnackBar(
      content: Text(text),
      duration: const Duration(seconds: 3),
      action: offerChat
          ? SnackBarAction(
              label: '채팅방',
              onPressed: () => openCarpoolChat(context, party),
            )
          : null,
    ),
  );
}

/// 삭제 전에 한 번 더 묻는다.
Future<bool> confirmDeleteParty(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('파티를 삭제할까요?'),
      content: const Text('참여자 목록과 파티 채팅방이 함께 사라지고, 되돌릴 수 없어요.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('취소'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Colors.red),
          onPressed: () => Navigator.pop(context, true),
          child: const Text('삭제'),
        ),
      ],
    ),
  );
  return ok ?? false;
}
