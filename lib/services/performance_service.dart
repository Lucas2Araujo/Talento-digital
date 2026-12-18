import 'dart:collection';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'performance_probe_stub.dart'
    if (dart.library.io) 'performance_probe_io.dart'
    if (dart.library.js_interop) 'performance_probe_web.dart';

/// Automatic hardware & frame-timing performance detector.
/// Enables [isLowEndMode] automatically on modest hardware (e.g. Intel Atom,
/// low-RAM netbooks, or devices experiencing sustained frame jank) with zero UI toggles.
class PerformanceService {
  PerformanceService._();

  static final PerformanceService instance = PerformanceService._();

  final ValueNotifier<bool> isLowEndMode = ValueNotifier<bool>(false);

  bool _started = false;
  bool _timingsRegistered = false;
  final ListQueue<int> _recentFrameMs = ListQueue<int>();
  static const int _windowSize = 15;
  static const int _jankThresholdMs = 34;
  static const int _jankTriggerCount = 8;

  Future<void> detectAndStart() async {
    if (_started) return;
    _started = true;

    try {
      final lowEnd = await detectLowEndHardware();
      if (lowEnd) {
        isLowEndMode.value = true;
        return;
      }
    } catch (_) {}

    _registerFrameTimingsFallback();
  }

  void _registerFrameTimingsFallback() {
    if (_timingsRegistered || isLowEndMode.value) return;
    try {
      _timingsRegistered = true;
      SchedulerBinding.instance.addTimingsCallback(_onFrameTimings);
    } catch (_) {
      _timingsRegistered = false;
    }
  }

  void _onFrameTimings(List<FrameTiming> timings) {
    if (isLowEndMode.value) {
      _unregisterTimings();
      return;
    }

    for (final timing in timings) {
      final ms = timing.totalSpan.inMilliseconds;
      _recentFrameMs.addLast(ms);
      if (_recentFrameMs.length > _windowSize) {
        _recentFrameMs.removeFirst();
      }
    }

    if (_recentFrameMs.length >= _windowSize) {
      final jankyFrames =
          _recentFrameMs.where((ms) => ms > _jankThresholdMs).length;
      if (jankyFrames >= _jankTriggerCount) {
        isLowEndMode.value = true;
        _unregisterTimings();
      }
    }
  }

  void _unregisterTimings() {
    if (!_timingsRegistered) return;
    _timingsRegistered = false;
    try {
      SchedulerBinding.instance.removeTimingsCallback(_onFrameTimings);
    } catch (_) {}
  }

  @visibleForTesting
  void resetForTest() {
    _unregisterTimings();
    _started = false;
    _recentFrameMs.clear();
    isLowEndMode.value = false;
  }
}
