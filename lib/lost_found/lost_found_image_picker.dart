import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';

// Flutter Web / Chrome: external dependencies are not needed.
// The browser converts a selected photo to a small JPEG before saving it.
@JS('document.createElement')
external _FileInput _createFileInput(String tagName);

@JS('document.createElement')
external _CanvasElement _createCanvasElement(String tagName);

@JS('createImageBitmap')
external JSPromise<_ImageBitmap> _createImageBitmap(_BrowserFile file);

extension type _FileInput._(JSObject _) implements JSObject {
  external set type(String value);
  external set accept(String value);
  external _BrowserFileList? get files;
  external set onchange(JSFunction? callback);
  external set oncancel(JSFunction? callback);
  external void click();
}

extension type _BrowserFileList._(JSObject _) implements JSObject {
  external _BrowserFile? item(int index);
}

extension type _BrowserFile._(JSObject _) implements JSObject {
  external String get name;
  external int get size;
  external String get type;
}

extension type _ImageBitmap._(JSObject _) implements JSObject {
  external int get width;
  external int get height;
  external void close();
}

extension type _CanvasElement._(JSObject _) implements JSObject {
  external set width(int value);
  external set height(int value);
  external _CanvasContext? getContext(String contextType);
  external String toDataURL(String contentType, double quality);
}

extension type _CanvasContext._(JSObject _) implements JSObject {
  external set fillStyle(String value);
  external void fillRect(double x, double y, double width, double height);
  external void drawImage(
      _ImageBitmap bitmap, double x, double y, double width, double height);
}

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

// A Firestore document has a 1 MiB limit, so store a small photo only.
// A photo below 150 KiB becomes about 200 KiB after Base64 encoding.
const int _targetBytes = 150 * 1024;

// [수업 적용] 반복문 알고리즘 (단계적 축소): 해상도 4단계 × JPEG 품질 5단계를 차례로 시도해
// 150KB 이하가 되는 첫 결과를 쓴다. 유료 Storage 없이 Firestore 문서(1MiB 제한)에 사진을 저장하기 위함.
Future<LostFoundSelectedImage> _shrinkForFirestore(_BrowserFile file) async {
  final bitmap = await _createImageBitmap(file).toDart;
  try {
    var longestSide = 900;
    for (var resolutionAttempt = 0; resolutionAttempt < 4;
        resolutionAttempt++) {
      final ratio = math.min(
        1.0,
        longestSide / math.max(bitmap.width, bitmap.height),
      );
      final width = math.max(1, (bitmap.width * ratio).round());
      final height = math.max(1, (bitmap.height * ratio).round());
      final canvas = _createCanvasElement('canvas');
      canvas.width = width;
      canvas.height = height;
      final context = canvas.getContext('2d');
      if (context == null) {
        throw const FormatException('브라우저에서 사진을 처리할 수 없어요.');
      }
      // JPEG has no transparency: white background for transparent PNG/WebP.
      context.fillStyle = '#ffffff';
      context.fillRect(0.0, 0.0, width.toDouble(), height.toDouble());
      context.drawImage(
        bitmap, 0.0, 0.0, width.toDouble(), height.toDouble(),
      );
      for (final quality in [0.8, 0.65, 0.5, 0.35, 0.2]) {
        final dataUrl = canvas.toDataURL('image/jpeg', quality);
        final comma = dataUrl.indexOf(',');
        if (comma < 0) continue;
        final bytes = base64Decode(dataUrl.substring(comma + 1));
        if (bytes.lengthInBytes <= _targetBytes) {
          return LostFoundSelectedImage(
            bytes: bytes,
            name: file.name,
            contentType: 'image/jpeg',
          );
        }
      }
      longestSide = (longestSide * 0.7).round();
    }
    throw const FormatException('사진을 150KB 이하로 압축하지 못했어요. 다른 사진을 골라 주세요.');
  } finally {
    bitmap.close();
  }
}

/// Opens a Chrome file picker on direct user interaction.
/// JPG/PNG/WebP photos up to 5 MiB are accepted and compressed locally.
Future<LostFoundSelectedImage?> pickLostFoundImage() {
  // [수업 적용] 비동기 처리: 브라우저 파일 선택 이벤트(콜백)를 Completer로 Future로 바꿔 await할 수 있게 한다.
  final completer = Completer<LostFoundSelectedImage?>();
  final input = _createFileInput('input');
  input.type = 'file';
  input.accept = 'image/jpeg,image/png,image/webp';

  void changed(JSAny? _) async {
    final file = input.files?.item(0);
    if (file == null) {
      if (!completer.isCompleted) completer.complete(null);
      return;
    }
    try {
      final name = file.name;
      final ext = name.split('.').last.toLowerCase();
      // [수업 적용] switch 식 (패턴 매칭): 확장자를 MIME 타입으로 바꾸고, 허용하지 않는 형식은 null.
      final mime = switch (ext) {
        'jpg' || 'jpeg' => 'image/jpeg',
        'png' => 'image/png',
        'webp' => 'image/webp',
        _ => null,
      };
      if (mime == null || (file.type.isNotEmpty && file.type != mime)) {
        throw const FormatException('JPG, PNG, WebP 사진만 선택할 수 있어요.');
      }
      if (file.size > 5 * 1024 * 1024) {
        throw const FormatException('원본 사진은 5MB 이하여야 해요.');
      }
      final image = await _shrinkForFirestore(file);
      if (!completer.isCompleted) completer.complete(image);
    } catch (e, stack) {
      if (!completer.isCompleted) completer.completeError(e, stack);
    }
  }

  void cancelled(JSAny? _) {
    if (!completer.isCompleted) completer.complete(null);
  }

  input.onchange = changed.toJS;
  input.oncancel = cancelled.toJS;
  input.click();
  return completer.future;
}
