import 'dart:io';

/// Probes hardware characteristics on IO platforms (Linux/Windows/Android/macOS)
/// to detect low-end CPUs (e.g. Intel Atom, Celeron, low-core/low-RAM devices).
Future<bool> detectLowEndHardware() async {
  try {
    if (Platform.numberOfProcessors <= 2) {
      return true;
    }

    if (Platform.isLinux) {
      try {
        final cpuInfo = await File('/proc/cpuinfo').readAsString();
        final lower = cpuInfo.toLowerCase();
        if (lower.contains('atom') ||
            lower.contains('celeron') ||
            lower.contains('pentium') ||
            lower.contains('amd e-') ||
            lower.contains('amd c-') ||
            lower.contains('geode')) {
          return true;
        }
      } catch (_) {}

      try {
        final memInfo = await File('/proc/meminfo').readAsString();
        final match = RegExp(r'MemTotal:\s+(\d+)\s+kB').firstMatch(memInfo);
        if (match != null) {
          final kb = int.tryParse(match.group(1) ?? '');
          // <= 3.5 GB RAM (3670016 kB)
          if (kb != null && kb <= 3670016) {
            return true;
          }
        }
      } catch (_) {}
    } else if (Platform.isWindows) {
      final procId =
          (Platform.environment['PROCESSOR_IDENTIFIER'] ?? '').toLowerCase();
      if (procId.contains('atom') ||
          procId.contains('celeron') ||
          procId.contains('pentium')) {
        return true;
      }
    }
  } catch (_) {}
  return false;
}
