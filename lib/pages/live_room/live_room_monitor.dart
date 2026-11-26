import 'dart:async';

/// Serializes room checks and retries while waiting for a usable live stream.
class LiveRoomMonitor {
  LiveRoomMonitor({
    required this.check,
    this.retryDelay = const Duration(seconds: 15),
  });

  // Return true once playback is initialized. Check isCurrent after each await.
  final Future<bool> Function(bool Function() isCurrent) check;
  final Duration retryDelay;
  Timer? _timer;
  bool _active = true;
  bool _disposed = false;
  bool _running = false;
  bool _pending = false;
  int _generation = 0;

  /// Whether a check is in flight or a retry is scheduled.
  bool get isBusy => _running || (_timer?.isActive ?? false);

  void pause() {
    _active = false;
    _generation++;
    _pending = false;
    _timer?.cancel();
  }

  void resume({bool checkImmediately = true}) {
    if (_disposed) return;
    _active = true;
    if (checkImmediately) refresh();
  }

  void invalidateAndRefresh() {
    _generation++;
    refresh();
  }

  Future<void> refresh() async {
    if (!_active || _disposed) return;
    _timer?.cancel();
    if (_running) {
      _pending = true;
      return;
    }
    _running = true;
    final generation = _generation;
    bool isCurrent() => !_disposed && _active && generation == _generation;
    bool ready = false;
    try {
      ready = await check(isCurrent);
    } finally {
      _running = false;
      if (!_disposed && _active) {
        if (_pending && (!ready || generation != _generation)) {
          _pending = false;
          _timer = Timer(Duration.zero, refresh);
        } else if (!ready) {
          _timer = Timer(retryDelay, refresh);
        }
        _pending = false;
      }
    }
  }

  void dispose() {
    pause();
    _disposed = true;
  }
}
