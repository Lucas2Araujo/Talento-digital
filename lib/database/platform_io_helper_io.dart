import 'dart:io';
import 'package:flutter/foundation.dart';

void ensureDirectoryExists(String path) {
  if (!kIsWeb) {
    final dir = Directory(path);
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }
  }
}

Future<Uint8List?> readLocalFileBytes(String path) async {
  if (kIsWeb) return null;
  final file = File(path.trim());
  if (!await file.exists()) return null;
  return await file.readAsBytes();
}

Future<bool> writeLocalFileBytes(String path, Uint8List bytes) async {
  if (kIsWeb) return false;
  final file = File(path.trim());
  await file.writeAsBytes(bytes, flush: true);
  return true;
}
