import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/app_theme.dart';
import '../club/club.dart' show nicknameFor;
import 'models/chat_models.dart';

class ChatException implements Exception {
  final String message;

  const ChatException(this.message);

  @override
  String toString() => message;
}

class ChatRepository {
  ChatRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  static final ChatRepository instance = ChatRepository();
  static const String _pinnedPrefsKey = 'chat_pinned_rooms_v1';
  static const String _customNicknamePrefsKey = 'chat_custom_nickname_v1';
  static const int maxNicknameLength = 20;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;
  final Color myAvatarColor = AppColors.primary;

  // 상단 고정·채팅 닉네임은 개인 설정이므로 기기 로컬(SharedPreferences)에 보관.
  final ValueNotifier<Map<String, DateTime>> _pinnedRooms =
      ValueNotifier<Map<String, DateTime>>(const {});
  final ValueNotifier<String?> _customNickname = ValueNotifier<String?>(null);
  bool _pinsLoaded = false;
  bool _nicknameLoaded = false;

  CollectionReference<Map<String, dynamic>> get _rooms =>
      _db.collection('chat_rooms');

  CollectionReference<Map<String, dynamic>> _messagesOf(String roomId) =>
      _rooms.doc(roomId).collection('messages');

  String? get currentUid => _auth.currentUser?.uid;

  // 익명 로그인 전(uid == null)에만 기본 닉네임을 표시.
  String get defaultNickname {
    final uid = currentUid;
    return uid == null ? '한밭_익명' : nicknameFor(uid);
  }

  String get myNickname => _customNickname.value ?? defaultNickname;

  bool get hasCustomNickname => _customNickname.value != null;

  ValueListenable<String?> get customNicknameListenable => _customNickname;

  ValueListenable<Map<String, DateTime>> get pinnedRoomsListenable =>
      _pinnedRooms;

  bool isRoomPinned(String roomId) => _pinnedRooms.value.containsKey(roomId);

  String _requireUid() {
    final uid = currentUid;
    if (uid == null) {
      throw const ChatException('사용자 정보를 불러오지 못했어요. 앱을 다시 실행해 주세요.');
    }
    return uid;
  }

  // [핵심 기능] 실시간 채팅 (담당: 여창건)
  // 내가 참여한 방(memberUids에 내 uid 포함)만 Firestore snapshots()로 구독한다.
  // 다른 사람이 메시지를 보내면 방 문서가 바뀌고, 화면의 StreamBuilder가 자동으로 다시 그린다.
  Stream<List<ChatRoom>> watchMyRooms() {
    final uid = currentUid;
    if (uid == null) return Stream.value(const []);

    // orderBy를 빼고 Dart에서 정렬해 Firestore 복합 인덱스 없이 바로 동작하도록 함.
    return _rooms
        .where('memberUids', arrayContains: uid)
        .snapshots()
        .map((snap) => snap.docs.map(ChatRoom.fromDoc).toList());
  }

  Stream<ChatRoom?> watchRoom(String roomId) {
    return _rooms
        .doc(roomId)
        .snapshots()
        .map((doc) => doc.exists ? ChatRoom.fromDoc(doc) : null);
  }

  Stream<List<ChatMessage>> watchMessages(String roomId, {int limit = 100}) {
    // 최신 limit개만 구독한 뒤 화면 표시 순서(오래된→최신)로 뒤집음.
    return _messagesOf(roomId)
        .orderBy('sentAt', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (snap) => snap.docs.map(ChatMessage.fromDoc).toList().reversed.toList(),
        );
  }

  List<ChatRoom> applyPinsAndSort(
    List<ChatRoom> rooms,
    Map<String, DateTime> pinnedMap,
  ) {
    final merged = rooms.map((room) {
      final pinnedAt = pinnedMap[room.id];
      return pinnedAt == null
          ? room.copyWith(clearPinnedAt: true)
          : room.copyWith(pinnedAt: pinnedAt);
    }).toList();

    merged.sort(_compareRooms);
    return merged;
  }

  // [수업 적용] 정렬 (다중 기준 비교 함수): 1순위 고정 여부 → 2순위 고정한 시각 → 3순위 최근 메시지 시각.
  // 이 비교 함수를 merged.sort(_compareRooms)처럼 값으로 넘긴다. (일급 함수·고차 함수)
  int _compareRooms(ChatRoom a, ChatRoom b) {
    if (a.isPinned != b.isPinned) {
      // 음수(-1)를 반환하면 a가 앞에 오므로 고정된 방이 항상 상단에 위치.
      return a.isPinned ? -1 : 1;
    }
    if (a.isPinned && b.isPinned) {
      final aPin = a.pinnedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bPin = b.pinnedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      // b.compareTo(a)는 내림차순 → 더 최근에 고정한 방이 위로 옴.
      return bPin.compareTo(aPin);
    }
    // b.compareTo(a)는 내림차순 → 최신 메시지가 있는 방이 위로 옴.
    return b.sortTimestamp.compareTo(a.sortTimestamp);
  }

  Future<void> loadPinnedRooms() async {
    if (_pinsLoaded) return;
    _pinsLoaded = true;

    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_pinnedPrefsKey);
      if (raw == null || raw.isEmpty) return;

      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;

      final loaded = <String, DateTime>{};
      for (final entry in decoded.entries) {
        final key = entry.key;
        final value = entry.value;
        if (key is String && value is int) {
          loaded[key] = DateTime.fromMillisecondsSinceEpoch(value);
        }
      }
      _pinnedRooms.value = Map.unmodifiable(loaded);
    } catch (_) {
      // 손상된 로컬 캐시는 무시하고 빈 고정 목록으로 시작.
    }
  }

  Future<bool> togglePin(String roomId) async {
    await loadPinnedRooms();

    // [수업 적용] 객체 참조·가변성 (05강): 원본 Map을 직접 고치지 않고 사본을 만들어 수정한 뒤 통째로 교체한다.
    // ValueNotifier는 새 객체가 들어와야 변경을 알아채므로, 사본을 써야 화면이 갱신된다.
    final next = Map<String, DateTime>.from(_pinnedRooms.value);
    final willPin = !next.containsKey(roomId);
    if (willPin) {
      next[roomId] = DateTime.now();
    } else {
      next.remove(roomId);
    }

    _pinnedRooms.value = Map.unmodifiable(next);

    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(
      next.map((id, time) => MapEntry(id, time.millisecondsSinceEpoch)),
    );
    await prefs.setString(_pinnedPrefsKey, encoded);
    return willPin;
  }

  Future<void> loadCustomNickname() async {
    if (_nicknameLoaded) return;
    _nicknameLoaded = true;

    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = _normalizeNickname(
        prefs.getString(_customNicknamePrefsKey) ?? '',
      );
      if (saved.isNotEmpty && saved.length <= maxNicknameLength) {
        _customNickname.value = saved;
      }
    } catch (_) {
      // 로컬 저장소 읽기 실패 시 기본 익명 닉네임을 그대로 사용.
    }
  }

  Future<void> updateNickname(String rawInput) async {
    final normalized = _normalizeNickname(rawInput);
    if (normalized.isEmpty) {
      throw const ChatException('닉네임을 입력해 주세요.');
    }
    if (normalized.length > maxNicknameLength) {
      throw const ChatException('닉네임은 최대 $maxNicknameLength자까지 입력할 수 있어요.');
    }
    if (normalized == '모임장') {
      throw const ChatException('시스템 이름(모임장)은 사용할 수 없어요.');
    }

    if (normalized == defaultNickname) {
      await resetNickname();
      return;
    }

    _nicknameLoaded = true;
    _customNickname.value = normalized;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_customNicknamePrefsKey, normalized);
  }

  Future<void> resetNickname() async {
    _nicknameLoaded = true;
    _customNickname.value = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_customNicknamePrefsKey);
  }

  String _normalizeNickname(String raw) {
    return raw.replaceAll(RegExp(r'[\r\n]+'), ' ').trim();
  }

  // [수업 적용] 트랜잭션: 방 문서를 읽어서 없으면 새로 만들고, 있으면 내 uid만 참여자에 추가한다.
  // 두 사람이 동시에 처음 입장해도 방이 두 번 만들어지지 않는다. (소모임 참여와 같은 패턴)
  Future<void> ensureRoom({
    required String roomId,
    required String roomTitle,
    bool isGroup = true,
    List<String> memberUids = const [],
  }) async {
    final uid = _requireUid();
    // 내 uid와 함께 초대할 상대 uid를 빈 값·중복 없이 합침.
    final members = <String>{
      uid,
      ...memberUids.map((id) => id.trim()).where((id) => id.isNotEmpty),
    }.toList();
    final roomRef = _rooms.doc(roomId);
    final welcomeRef = _messagesOf(roomId).doc('welcome');
    final welcomeText = isGroup
        ? '$roomTitle 채팅방에 오신 걸 환영해요!'
        : '$roomTitle 대화가 시작되었어요.';

    try {
      await _db.runTransaction((tx) async {
        final snap = await tx.get(roomRef);
        if (!snap.exists) {
          tx.set(roomRef, {
            'title': roomTitle,
            'isGroup': isGroup,
            'avatarKey': isGroup ? 'group' : 'dm',
            'memberUids': members,
            'lastMessageText': welcomeText,
            'lastMessageSenderId': 'system',
            'lastMessageAt': FieldValue.serverTimestamp(),
            'lastReadAt': {uid: FieldValue.serverTimestamp()},
            'createdAt': FieldValue.serverTimestamp(),
          });
          tx.set(welcomeRef, {
            'senderUid': 'system',
            'senderName': isGroup ? '모임장' : '안내',
            'type': ChatMessageType.text.name,
            'text': welcomeText,
            'readBy': const <String>[],
            'readByUids': const <String>[],
            'sentAt': FieldValue.serverTimestamp(),
          });
          return;
        }

        // 이미 존재하는 방이면 나와 전달된 참여자 uid를 목록에 병합하고 내 읽은 시각을 갱신.
        tx.set(
          roomRef,
          {
            'memberUids': FieldValue.arrayUnion(members),
            'lastReadAt': {uid: FieldValue.serverTimestamp()},
          },
          SetOptions(merge: true),
        );
      });
    } on FirebaseException {
      throw const ChatException('채팅방에 입장하지 못했어요. 잠시 후 다시 시도해 주세요.');
    }
  }

  Future<void> sendMessage({
    required String roomId,
    required ChatMessageType type,
    required String text,
    ReplyReference? replyTo,
    String? mediaTitle,
    String? mediaDuration,
    Color? mediaAccentColor,
  }) async {
    final uid = _requireUid();
    await loadCustomNickname();
    final senderName = myNickname;
    final summary = ChatMessage.formatSummary(type: type, text: text);

    final message = ChatMessage(
      id: '',
      senderId: uid,
      senderName: senderName,
      senderAvatarColor: myAvatarColor,
      type: type,
      text: text,
      mediaTitle: mediaTitle,
      mediaDuration: mediaDuration,
      mediaAccentColor: mediaAccentColor,
      sentAt: DateTime.now(),
      replyTo: replyTo,
      readBy: const [],
    );

    // [핵심 기능] 메시지 저장 + 방 목록 미리보기 갱신을 WriteBatch로 한 번에 커밋한다.
    // 둘 중 하나만 저장되는 일이 없어서, 목록의 마지막 메시지와 실제 대화가 항상 일치한다.
    final batch = _db.batch();
    batch.set(_messagesOf(roomId).doc(), message.toMap());
    batch.set(
      _rooms.doc(roomId),
      {
        'lastMessageText': summary,
        'lastMessageSenderId': uid,
        'lastMessageAt': FieldValue.serverTimestamp(),
        'memberUids': FieldValue.arrayUnion([uid]),
        'lastReadAt': {uid: FieldValue.serverTimestamp()},
      },
      SetOptions(merge: true),
    );

    try {
      await batch.commit();
    } on FirebaseException {
      throw const ChatException('메시지를 보내지 못했어요. 네트워크를 확인해 주세요.');
    }
  }

  Future<void> markRoomAsRead(
    String roomId, {
    List<ChatMessage> unreadMessages = const [],
  }) async {
    final uid = currentUid;
    if (uid == null) return;

    await loadCustomNickname();
    final nickname = myNickname;
    final batch = _db.batch();

    batch.set(
      _rooms.doc(roomId),
      {
        'lastReadAt': {uid: FieldValue.serverTimestamp()},
      },
      SetOptions(merge: true),
    );

    // Firestore 단일 배치 한도(500)를 넘지 않도록 최근 미읽음 메시지 일부만 갱신.
    for (final msg in unreadMessages.take(200)) {
      batch.update(_messagesOf(roomId).doc(msg.id), {
        'readBy': FieldValue.arrayUnion([nickname]),
        'readByUids': FieldValue.arrayUnion([uid]),
      });
    }

    try {
      await batch.commit();
    } on FirebaseException {
      // 읽음 기록 실패는 치명적이지 않으므로 조용히 무시하고 다음 진입 시 재시도.
    }
  }
}
