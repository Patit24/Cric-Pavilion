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

/// Opens the browser file picker for an image and returns a base64 Data URL.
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
          final str = reader.result?.toDart;
          if (!completer.isCompleted) completer.complete(str);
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
