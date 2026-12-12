import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';

final Map<String, Uint8List> _decodedDataUriCache = {};

/// Returns a [MemoryImage] for `data:image/...;base64,...` URIs (so base64 team
/// logos and profile photos render on Android/iOS APK as well as Web), or a
/// [NetworkImage] for standard HTTP/HTTPS URLs. Returns `null` if empty/invalid.
ImageProvider? safeImageProvider(String? rawUrl) {
  if (rawUrl == null) return null;
  final url = rawUrl.trim();
  if (url.isEmpty) return null;

  if (url.startsWith('data:image')) {
    final commaIdx = url.indexOf('base64,');
    if (commaIdx == -1) return null;
    try {
      final cached = _decodedDataUriCache[url];
      if (cached != null) return MemoryImage(cached);
      final b64 = url.substring(commaIdx + 7).replaceAll(RegExp(r'\s+'), '');
      final bytes = base64Decode(b64);
      if (_decodedDataUriCache.length > 150) {
        _decodedDataUriCache.clear();
      }
      _decodedDataUriCache[url] = bytes;
      return MemoryImage(bytes);
    } catch (_) {
      return null;
    }
  }

  return NetworkImage(url);
}
