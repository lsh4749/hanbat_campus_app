import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../app/app_theme.dart';

enum ChatMessageType {
  text,
  image,
  video,
}

const List<Color> _avatarPalette = [
  Color(0xFF2563EB),
  Color(0xFF16A34A),
  Color(0xFFEA580C),
  Color(0xFF7C3AED),
  Color(0xFF0284C7),
  Color(0xFFD97706),
  Color(0xFFDC2626),
  Color(0xFF0F766E),
];

// 같은 사용자·채팅방이면 기기가 달라도 동일한 아바타 색상을 쓰도록 해시로 매핑.
Color chatAvatarColorForKey(String key) {
  if (key == 'system') return AppColors.blueInk;
  var hash = 0;
  for (final code in key.codeUnits) {
    hash = (hash * 31 + code) & 0x7fffffff;
  }
  return _avatarPalette[hash % _avatarPalette.length];
}

ChatMessageType _parseMessageType(Object? raw) {
  if (raw is String) {
    for (final type in ChatMessageType.values) {
      if (type.name == raw) return type;
    }
  }
  return ChatMessageType.text;
}

DateTime? _parseTimestamp(Object? raw) {
  return raw is Timestamp ? raw.toDate() : null;
}

Color? _parseColor(Object? raw) {
  return raw is int ? Color(raw) : null;
}

class ReplyReference {
  final String messageId;
  final String senderId;
  final String senderName;
  final ChatMessageType type;
  final String textPreview;
  final String? mediaUrl;
  final String? mediaTitle;
  final Color? mediaAccentColor;

  const ReplyReference({
    required this.messageId,
    required this.senderId,
    required this.senderName,
    required this.type,
    required this.textPreview,
    this.mediaUrl,
    this.mediaTitle,
    this.mediaAccentColor,
  });

  bool get isMedia => type != ChatMessageType.text;

  factory ReplyReference.fromMessage(ChatMessage message) {
    final preview = switch (message.type) {
      ChatMessageType.text => message.text,
      ChatMessageType.image => message.text.isNotEmpty ? message.text : '사진',
      ChatMessageType.video => message.text.isNotEmpty ? message.text : '동영상',
    };
    return ReplyReference(
      messageId: message.id,
      senderId: message.senderId,
      senderName: message.senderName,
      type: message.type,
      textPreview: preview,
      mediaUrl: message.mediaUrl,
      mediaTitle: message.mediaTitle,
      mediaAccentColor: message.mediaAccentColor,
    );
  }

  factory ReplyReference.fromMap(Map<String, dynamic> map) {
    return ReplyReference(
      messageId: map['messageId'] as String? ?? '',
      senderId: map['senderUid'] as String? ?? '',
      senderName: map['senderName'] as String? ?? '',
      type: _parseMessageType(map['type']),
      textPreview: map['textPreview'] as String? ?? '',
      mediaUrl: map['mediaUrl'] as String?,
      mediaTitle: map['mediaTitle'] as String?,
      mediaAccentColor: _parseColor(map['mediaAccentColor']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'messageId': messageId,
      'senderUid': senderId,
      'senderName': senderName,
      'type': type.name,
      'textPreview': textPreview,
      if (mediaUrl != null) 'mediaUrl': mediaUrl,
      if (mediaTitle != null) 'mediaTitle': mediaTitle,
      if (mediaAccentColor != null)
        'mediaAccentColor': mediaAccentColor!.toARGB32(),
    };
  }
}

class ChatMessage {
  final String id;
  final String senderId;
  final String senderName;
  final Color senderAvatarColor;
  final ChatMessageType type;
  final String text;
  final String? mediaUrl;
  final String? mediaTitle;
  final String? mediaDuration;
  final Color? mediaAccentColor;
  final DateTime sentAt;
  final ReplyReference? replyTo;
  final List<String> readBy;
  final List<String> readByUids;

  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.senderAvatarColor,
    required this.type,
    required this.text,
    required this.sentAt,
    this.mediaUrl,
    this.mediaTitle,
    this.mediaDuration,
    this.mediaAccentColor,
    this.replyTo,
    this.readBy = const [],
    this.readByUids = const [],
  });

  bool get isMedia => type != ChatMessageType.text;

  String get summaryText => formatSummary(type: type, text: text);

  static String formatSummary({
    required ChatMessageType type,
    required String text,
  }) {
    return switch (type) {
      ChatMessageType.text => text,
      ChatMessageType.image => text.isNotEmpty ? '사진 · $text' : '사진을 보냈습니다.',
      ChatMessageType.video => text.isNotEmpty ? '동영상 · $text' : '동영상을 보냈습니다.',
    };
  }

  String get readStatusText {
    if (readBy.isEmpty) return '읽지 않음';
    return readBy.map((name) => '$name님이 읽음').join(', ');
  }

  // 닉네임을 바꾼 뒤에도 동일 사용자가 readBy에 중복 기록되지 않도록 uid로 우선 판별.
  // [수업 적용] 포함 검사: 닉네임 대신 바뀌지 않는 uid로 읽음 여부를 확인해, 닉네임을 바꿔도 중복 표시되지 않는다.
  bool isReadBy({required String uid, required String nickname}) {
    return readByUids.contains(uid) || readBy.contains(nickname);
  }

  factory ChatMessage.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    final senderUid = data['senderUid'] as String? ?? '';
    final rawReply = data['replyTo'];
    final rawReadBy = data['readBy'];
    final rawReadByUids = data['readByUids'];

    return ChatMessage(
      id: doc.id,
      senderId: senderUid,
      senderName: data['senderName'] as String? ?? '익명',
      senderAvatarColor: chatAvatarColorForKey(senderUid),
      type: _parseMessageType(data['type']),
      text: data['text'] as String? ?? '',
      mediaUrl: data['mediaUrl'] as String?,
      mediaTitle: data['mediaTitle'] as String?,
      mediaDuration: data['mediaDuration'] as String?,
      mediaAccentColor: _parseColor(data['mediaAccentColor']),
      // serverTimestamp() 직후 로컬 스냅샷에서는 null일 수 있어 현재 시각으로 폴백.
      sentAt: _parseTimestamp(data['sentAt']) ?? DateTime.now(),
      replyTo: rawReply is Map<String, dynamic>
          ? ReplyReference.fromMap(rawReply)
          : null,
      readBy: rawReadBy is List
          ? rawReadBy.whereType<String>().toList()
          : const [],
      readByUids: rawReadByUids is List
          ? rawReadByUids.whereType<String>().toList()
          : const [],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'senderUid': senderId,
      'senderName': senderName,
      'type': type.name,
      'text': text,
      if (mediaUrl != null) 'mediaUrl': mediaUrl,
      if (mediaTitle != null) 'mediaTitle': mediaTitle,
      if (mediaDuration != null) 'mediaDuration': mediaDuration,
      if (mediaAccentColor != null)
        'mediaAccentColor': mediaAccentColor!.toARGB32(),
      if (replyTo != null) 'replyTo': replyTo!.toMap(),
      'readBy': readBy,
      'readByUids': readByUids,
      'sentAt': FieldValue.serverTimestamp(),
    };
  }
}

class ChatRoom {
  final String id;
  final String title;
  final bool isGroup;
  final Color avatarColor;
  final IconData avatarIcon;
  final List<String> memberUids;
  final String? lastMessageText;
  final String? lastMessageSenderId;
  final DateTime? lastMessageAt;
  final DateTime? createdAt;
  final Map<String, DateTime> lastReadAtByUid;
  final DateTime? pinnedAt;

  const ChatRoom({
    required this.id,
    required this.title,
    required this.isGroup,
    required this.avatarColor,
    required this.avatarIcon,
    this.memberUids = const [],
    this.lastMessageText,
    this.lastMessageSenderId,
    this.lastMessageAt,
    this.createdAt,
    this.lastReadAtByUid = const {},
    this.pinnedAt,
  });

  bool get isPinned => pinnedAt != null;

  String get lastMessagePreview {
    final text = lastMessageText;
    if (text == null || text.isEmpty) return '아직 대화가 없습니다.';
    return text;
  }

  // 메시지가 없는 방은 생성 시각, 그마저 없으면 0으로 두어 정렬 시 맨 아래로 보냄.
  DateTime get sortTimestamp =>
      lastMessageAt ?? createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);

  bool hasUnreadFor(String? uid) {
    if (uid == null) return false;
    final lastAt = lastMessageAt;
    if (lastAt == null) return false;
    // 내가 보낸 마지막 메시지나 초기 시스템 환영 메시지는 안 읽음으로 치지 않음.
    if (lastMessageSenderId == uid || lastMessageSenderId == 'system') {
      return false;
    }
    final myReadAt = lastReadAtByUid[uid];
    if (myReadAt == null) return true;
    return lastAt.isAfter(myReadAt);
  }

  factory ChatRoom.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc, {
    DateTime? pinnedAt,
  }) {
    final data = doc.data() ?? const <String, dynamic>{};
    final isGroup = data['isGroup'] as bool? ?? true;
    final rawMembers = data['memberUids'];
    final rawReadMap = data['lastReadAt'];

    final lastReadAtByUid = <String, DateTime>{};
    if (rawReadMap is Map) {
      for (final entry in rawReadMap.entries) {
        final key = entry.key;
        final value = _parseTimestamp(entry.value);
        if (key is String && value != null) {
          lastReadAtByUid[key] = value;
        }
      }
    }

    return ChatRoom(
      id: doc.id,
      title: data['title'] as String? ?? '익명 채팅방',
      isGroup: isGroup,
      avatarColor: chatAvatarColorForKey(doc.id),
      avatarIcon: isGroup ? Icons.groups_rounded : Icons.person_rounded,
      memberUids: rawMembers is List
          ? rawMembers.whereType<String>().toList()
          : const [],
      lastMessageText: data['lastMessageText'] as String?,
      lastMessageSenderId: data['lastMessageSenderId'] as String?,
      lastMessageAt: _parseTimestamp(data['lastMessageAt']),
      createdAt: _parseTimestamp(data['createdAt']),
      lastReadAtByUid: lastReadAtByUid,
      pinnedAt: pinnedAt,
    );
  }

  ChatRoom copyWith({
    String? title,
    DateTime? pinnedAt,
    // copyWith에 null을 넘기면 기존 값을 유지하므로 고정 해제 시 명시적으로 비움.
    bool clearPinnedAt = false,
  }) {
    return ChatRoom(
      id: id,
      title: title ?? this.title,
      isGroup: isGroup,
      avatarColor: avatarColor,
      avatarIcon: avatarIcon,
      memberUids: memberUids,
      lastMessageText: lastMessageText,
      lastMessageSenderId: lastMessageSenderId,
      lastMessageAt: lastMessageAt,
      createdAt: createdAt,
      lastReadAtByUid: lastReadAtByUid,
      pinnedAt: clearPinnedAt ? null : (pinnedAt ?? this.pinnedAt),
    );
  }
}
