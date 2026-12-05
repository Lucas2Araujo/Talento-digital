import 'dart:typed_data';

void ensureDirectoryExists(String path) {
  // No-op no navegador Web
}

Future<Uint8List?> readLocalFileBytes(String path) async {
  return null;
}

Future<bool> writeLocalFileBytes(String path, Uint8List bytes) async {
  return false;
}
