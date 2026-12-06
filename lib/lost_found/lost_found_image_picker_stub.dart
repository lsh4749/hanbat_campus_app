import 'lost_found_selected_image.dart';

/// 웹도 앱도 아닌 환경용 자리표시 구현.
Future<LostFoundSelectedImage?> pickLostFoundImage() =>
    throw UnsupportedError('이 환경에서는 사진을 첨부할 수 없어요.');
