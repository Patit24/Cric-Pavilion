import 'dart:io' show Platform;
import 'package:flutter/services.dart';

const MethodChannel _photoChannel = MethodChannel('com.cricpavilion.app/photo_picker');

/// Picks a photo from the device gallery on Android and returns a compressed
/// `data:image/jpeg;base64,...` data URI so it syncs cleanly to Firestore.
Future<String?> pickPlayerPhotoDataUrl() async {
  try {
    if (!Platform.isAndroid) return null;
    final res = await _photoChannel.invokeMethod<String>('pickPhotoDataUrl');
    if (res == null || res.isEmpty) return null;
    return res;
  } catch (_) {
    return null;
  }
}
