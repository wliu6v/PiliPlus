import 'package:PiliPlus/plugin/pl_player/models/play_repeat.dart';
import 'package:flutter/foundation.dart';

/// Persists playback policy while preserving legacy playback modes.
class PlaybackModeController extends ValueNotifier<PlayRepeat> {
  PlaybackModeController(super.value, {required this.onChanged});

  final ValueChanged<PlayRepeat> onChanged;

  @override
  set value(PlayRepeat mode) {
    if (mode == value) return;
    super.value = mode;
    onChanged(mode);
  }

  String get label =>
      value == PlayRepeat.autoPlayRelated ? '完整自动连播' : value.label;

  void cycle() {
    value = switch (value) {
      PlayRepeat.pause => PlayRepeat.autoPlayRelated,
      PlayRepeat.autoPlayRelated => PlayRepeat.autoPlayQueue,
      _ => PlayRepeat.pause,
    };
  }
}
