/// 분실물 사진 선택: 실행하는 플랫폼에 맞는 구현을 골라 쓴다.
///
/// [수업 적용] 인터페이스 (06강): 화면은 pickLostFoundImage() 하나만 부르고,
/// 실제 구현은 조건부 import로 바뀐다. (같은 규약, 다른 구현)
/// - 웹(Chrome): 브라우저 파일 선택 + canvas로 JPEG 압축 (lost_found_image_picker_web.dart)
/// - 안드로이드·iOS: image_picker 갤러리 선택 + 크기·품질 지정 압축 (lost_found_image_picker_io.dart)
library;

export 'lost_found_selected_image.dart';
export 'lost_found_image_picker_stub.dart'
    if (dart.library.js_interop) 'lost_found_image_picker_web.dart'
    if (dart.library.io) 'lost_found_image_picker_io.dart';
