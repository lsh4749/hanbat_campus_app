import 'dart:typed_data';

/// 분실물 사진 선택 결과 (웹·앱 공통).
class LostFoundSelectedImage {
  const LostFoundSelectedImage({
    required this.bytes,
    required this.name,
    required this.contentType,
  });

  final Uint8List bytes;
  final String name;
  final String contentType;
}
