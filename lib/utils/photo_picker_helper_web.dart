import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

@JS('document')
external JSObject get _jsDoc;

@JS('FileReader')
extension type _JSFileReader._(JSObject _) implements JSObject {
  external factory _JSFileReader();
  external void readAsDataURL(JSObject blob);
  external JSString? get result;
}

@JS('Image')
extension type _JSImage._(JSObject _) implements JSObject {
  external factory _JSImage();
  external set src(String value);
  external int get naturalWidth;
  external int get naturalHeight;
}

/// Opens the browser file picker for an image, resizes/compresses it on an
/// offscreen canvas (max 192px, JPEG 0.78) so it stays ~5-15 KB for reliable
/// localStorage & Firestore persistence, and returns a base64 Data URL.
Future<String?> pickPlayerPhotoDataUrl() async {
  final completer = Completer<String?>();
  final input = _jsDoc.callMethod<JSObject>('createElement'.toJS, 'input'.toJS);
  input.setProperty('type'.toJS, 'file'.toJS);
  input.setProperty('accept'.toJS, 'image/*'.toJS);

  input.setProperty(
    'onchange'.toJS,
    ((JSAny? _) {
      final files = input.getProperty<JSObject?>('files'.toJS);
      if (files == null) {
        if (!completer.isCompleted) completer.complete(null);
        return;
      }
      final length = (files.getProperty<JSNumber?>('length'.toJS)?.toDartInt) ?? 0;
      if (length == 0) {
        if (!completer.isCompleted) completer.complete(null);
        return;
      }
      final file = files.callMethod<JSObject>('item'.toJS, 0.toJS);
      final reader = _JSFileReader();
      reader.setProperty(
        'onload'.toJS,
        ((JSAny? _) {
          final rawDataUrl = reader.result?.toDart;
          if (rawDataUrl == null || rawDataUrl.isEmpty) {
            if (!completer.isCompleted) completer.complete(null);
            return;
          }
          _compressDataUrl(rawDataUrl).then((compressed) {
            if (!completer.isCompleted) {
              completer.complete(compressed ?? rawDataUrl);
            }
          });
        }).toJS,
      );
      reader.setProperty(
        'onerror'.toJS,
        ((JSAny? _) {
          if (!completer.isCompleted) completer.complete(null);
        }).toJS,
      );
      reader.readAsDataURL(file);
    }).toJS,
  );

  input.callMethod<JSAny?>('click'.toJS);
  return completer.future.timeout(const Duration(minutes: 2), onTimeout: () => null);
}

Future<String?> _compressDataUrl(String dataUrl) {
  final completer = Completer<String?>();
  try {
    final img = _JSImage();
    img.setProperty(
      'onload'.toJS,
      ((JSAny? _) {
        try {
          const maxDim = 192;
          final w = img.naturalWidth;
          final h = img.naturalHeight;
          if (w <= 0 || h <= 0) {
            if (!completer.isCompleted) completer.complete(dataUrl);
            return;
          }
          int targetW = w;
          int targetH = h;
          if (w > maxDim || h > maxDim) {
            if (w >= h) {
              targetW = maxDim;
              targetH = (h * maxDim / w).round().clamp(1, maxDim);
            } else {
              targetH = maxDim;
              targetW = (w * maxDim / h).round().clamp(1, maxDim);
            }
          }
          final canvas = _jsDoc.callMethod<JSObject>('createElement'.toJS, 'canvas'.toJS);
          canvas.setProperty('width'.toJS, targetW.toJS);
          canvas.setProperty('height'.toJS, targetH.toJS);
          final ctx = canvas.callMethod<JSObject>('getContext'.toJS, '2d'.toJS);
          ctx.callMethodVarArgs<JSAny?>(
            'drawImage'.toJS,
            [img, 0.toJS, 0.toJS, targetW.toJS, targetH.toJS],
          );
          final out = canvas.callMethod<JSString>(
            'toDataURL'.toJS,
            'image/jpeg'.toJS,
            0.78.toJS,
          ).toDart;
          if (!completer.isCompleted) completer.complete(out);
        } catch (_) {
          if (!completer.isCompleted) completer.complete(dataUrl);
        }
      }).toJS,
    );
    img.setProperty(
      'onerror'.toJS,
      ((JSAny? _) {
        if (!completer.isCompleted) completer.complete(dataUrl);
      }).toJS,
    );
    img.src = dataUrl;
  } catch (_) {
    if (!completer.isCompleted) completer.complete(dataUrl);
  }
  return completer.future.timeout(const Duration(seconds: 5), onTimeout: () => dataUrl);
}
