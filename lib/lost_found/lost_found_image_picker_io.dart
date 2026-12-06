import 'package:image_picker/image_picker.dart';

import 'lost_found_selected_image.dart';

// Firestore 문서는 1MiB 제한이 있어서 웹과 같은 기준(150KB 이하)으로 맞춘다.
const int _targetBytes = 150 * 1024;

/// 안드로이드·iOS: 갤러리에서 사진을 고르고, 고를 때 크기·품질을 줄여 JPEG로 받는다.
/// 별도 압축 패키지 없이 image_picker의 maxWidth·imageQuality로 줄인다.
Future<LostFoundSelectedImage?> pickLostFoundImage() async {
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 800,
    maxHeight: 800,
    imageQuality: 60,
  );
  if (file == null) return null; // 사용자가 취소

  final bytes = await file.readAsBytes();
  if (bytes.lengthInBytes > _targetBytes) {
    throw const FormatException('사진이 너무 커요. 다른 사진을 골라 주세요.');
  }
  return LostFoundSelectedImage(
    bytes: bytes,
    name: file.name,
    contentType: 'image/jpeg',
  );
}
