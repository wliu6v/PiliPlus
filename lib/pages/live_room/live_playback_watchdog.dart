import 'dart:async';

/// A reading of the player while the stream is expected to be playing.
typedef LivePlaybackSample = ({bool playing, int position});

/// Notices a live stream that should be playing but has stopped advancing.
class LivePlaybackWatchdog {
  LivePlaybackWatchdog({
    required this.sample,
    required this.recover,
    this.interval = const Duration(seconds: 3),
    this.stoppedTicks = 2,
    this.stalledTicks = 5,
  });

  /// Returns null while playback is not expected, e.g. after a manual pause.
  final LivePlaybackSample? Function() sample;
  final void Function() recover;
  final Duration interval;

  /// Idle ticks tolerated when the player is not playing at all.
  final int stoppedTicks;

  /// Idle ticks tolerated when the player is playing but buffering.
  final int stalledTicks;

  Timer? _timer;
  int? _lastPosition;
  int _idleTicks = 0;
  bool _hurried = false;

  void start() {
    _timer ??= Timer.periodic(interval, (_) => _tick());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _reset();
  }

  /// Uses the shorter limit until the stream advances again. Call when a
  /// stall is likely, such as right after returning from the background.
  void hurry() => _hurried = true;

  void _reset() {
    _lastPosition = null;
    _idleTicks = 0;
    _hurried = false;
  }

  void _tick() {
    final current = sample();
    if (current == null) {
      _lastPosition = null;
      _idleTicks = 0;
      return;
    }
    final last = _lastPosition;
    _lastPosition = current.position;
    if (current.playing && last != null && current.position != last) {
      _idleTicks = 0;
      _hurried = false;
      return;
    }
    final limit = current.playing && !_hurried ? stalledTicks : stoppedTicks;
    if (++_idleTicks >= limit) {
      _reset();
      recover();
    }
  }
}
