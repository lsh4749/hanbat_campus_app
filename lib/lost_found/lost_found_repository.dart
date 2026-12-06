import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'lost_found_item.dart';

/// 등록·수정·삭제 실패 원인을 화면에서 안내하기 위한 예외.
class LostFoundException implements Exception {
  const LostFoundException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Firestore-only version: no Firebase Storage, no paid service setup.
class LostFoundRepository {
  LostFoundRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _items =>
      _db.collection('lost_items');

  String? get currentUid => _auth.currentUser?.uid;

  Stream<List<LostFoundItem>> watchAll() => _items
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((snapshot) => snapshot.docs.map(LostFoundItem.fromDoc).toList());

  void _validateData({
    required String title,
    required String category,
    required String buildingCode,
    required String description,
    required DateTime eventTime,
    Uint8List? imageBytes,
    String? imageContentType,
  }) {
    if (title.trim().isEmpty || category.trim().isEmpty ||
        buildingCode.trim().isEmpty || description.trim().isEmpty) {
      throw const LostFoundException('필수 입력값을 모두 입력해 주세요.');
    }
    if (eventTime.isAfter(DateTime.now())) {
      throw const LostFoundException('분실·습득 시간은 현재보다 늦을 수 없어요.');
    }
    if (imageBytes != null) {
      if (imageBytes.lengthInBytes > 150 * 1024) {
        throw const LostFoundException('사진을 150KB 이하로 줄여야 해요. 다시 선택해 주세요.');
      }
      if (imageContentType != 'image/jpeg') {
        throw const LostFoundException('압축된 JPG 사진만 저장할 수 있어요.');
      }
    }
  }

  LostFoundException _writeError(FirebaseException e, String action) {
    if (e.code == 'permission-denied' || e.code == 'unauthenticated') {
      return LostFoundException(
        '$action 권한이 없어요. Firebase 인증과 Firestore 규칙을 확인해 주세요.',
      );
    }
    if (e.code == 'unavailable') {
      return const LostFoundException('네트워크 연결을 확인해 주세요.');
    }
    return LostFoundException('$action 실패: ${e.message ?? e.code}');
  }

  Future<void> create({
    required String type,
    required String title,
    required String category,
    required String buildingCode,
    required String location,
    required DateTime eventTime,
    required String description,
    Uint8List? imageBytes,
    String? imageContentType,
  }) async {
    final uid = currentUid;
    if (uid == null) {
      throw const LostFoundException(
        '로그인 정보를 찾지 못했어요. 페이지를 새로고침한 뒤 다시 시도해 주세요.',
      );
    }
    if (type != '분실물' && type != '습득물') {
      throw const LostFoundException('등록 유형을 확인해 주세요.');
    }
    _validateData(
      title: title, category: category, buildingCode: buildingCode,
      description: description, eventTime: eventTime,
      imageBytes: imageBytes, imageContentType: imageContentType,
    );

    try {
      await _items.add({
        'type': type,
        'title': title.trim(),
        'category': category.trim(),
        'buildingCode': buildingCode.trim(),
        'location': location.trim(),
        'eventTime': Timestamp.fromDate(eventTime),
        'description': description.trim(),
        'status': 'open',
        'authorId': uid,
        // Fields also used by the team's notification features.
        'createdAt': FieldValue.serverTimestamp(),
        // [수업 적용] 컬렉션 if: 사진이 있을 때만 Map에 사진 필드를 넣는다.
        if (imageBytes != null) 'imageData': base64Encode(imageBytes),
        if (imageBytes != null) 'imageContentType': 'image/jpeg',
      });
    } on FirebaseException catch (e) {
      throw _writeError(e, '게시물 등록');
    }
  }

  // [핵심 기능] 본인 글 수정·반환 완료·삭제 (담당: 권수웅)
  // 트랜잭션 안에서 최신 문서를 다시 읽어 ① 존재 여부 ② 작성자 본인 ③ 진행 중 상태를 확인한 뒤
  // 바꿀 내용(change)을 실행한다. 수정·반환·삭제가 이 함수 하나를 같이 쓴다.
  // [수업 적용] 고차 함수·일급 함수: 무엇을 바꿀지(change)를 함수로 받아서 넘겨받은 대로 실행한다.
  /// Check ownership and state using the latest document in the transaction.
  /// Security must additionally be enforced in the team's Firestore rules.
  Future<void> _mutateOwned(
    LostFoundItem item,
    void Function(Transaction, DocumentReference<Map<String, dynamic>>) change, {
    bool onlyIfOpen = false,
    String action = '처리',
  }) async {
    final uid = currentUid;
    if (uid == null) {
      throw const LostFoundException('로그인 정보를 찾지 못했어요. 다시 로그인해 주세요.');
    }
    try {
      final ref = _items.doc(item.id);
      await _db.runTransaction<void>((transaction) async {
        final snapshot = await transaction.get(ref);
        if (!snapshot.exists) {
          throw const LostFoundException('이미 삭제된 게시물이에요.');
        }
        final data = snapshot.data()!;
        if (data['authorId'] != uid) {
          throw const LostFoundException('본인이 작성한 게시물만 변경할 수 있어요.');
        }
        if (onlyIfOpen && data['status'] != 'open') {
          throw const LostFoundException('반환 완료된 게시물은 수정할 수 없어요.');
        }
        change(transaction, ref);
      });
    } on LostFoundException {
      rethrow;
    } on FirebaseException catch (e) {
      throw _writeError(e, action);
    }
  }

  Future<void> update({
    required LostFoundItem item,
    required String title,
    required String category,
    required String buildingCode,
    required String location,
    required DateTime eventTime,
    required String description,
    Uint8List? imageBytes,
    String? imageContentType,
    bool removeImage = false,
  }) async {
    _validateData(
      title: title, category: category, buildingCode: buildingCode,
      description: description, eventTime: eventTime,
      imageBytes: imageBytes, imageContentType: imageContentType,
    );
    await _mutateOwned(
      item,
      (tx, ref) => tx.update(ref, {
        'title': title.trim(),
        'category': category.trim(),
        'buildingCode': buildingCode.trim(),
        'location': location.trim(),
        'eventTime': Timestamp.fromDate(eventTime),
        'description': description.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
        if (imageBytes != null) 'imageData': base64Encode(imageBytes),
        if (imageBytes != null) 'imageContentType': 'image/jpeg',
        if (imageBytes != null || removeImage)
          'imageUrl': FieldValue.delete(),
        if (imageBytes != null || removeImage)
          'imagePath': FieldValue.delete(),
        if (imageBytes == null && removeImage)
          'imageData': FieldValue.delete(),
        if (imageBytes == null && removeImage)
          'imageContentType': FieldValue.delete(),
      }),
      onlyIfOpen: true,
      action: '게시물 수정',
    );
  }

  Future<void> markReturned(LostFoundItem item) async {
    await _mutateOwned(
      item,
      (tx, ref) => tx.update(ref, {
        'status': 'returned',
        'returnedAt': FieldValue.serverTimestamp(),
      }),
      onlyIfOpen: true,
      action: '반환 완료 처리',
    );
  }

  Future<void> delete(LostFoundItem item) async {
    await _mutateOwned(
      item,
      (tx, ref) => tx.delete(ref),
      action: '게시물 삭제',
    );
  }
}
