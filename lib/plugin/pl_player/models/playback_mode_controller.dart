import 'package:PiliPlus/plugin/pl_player/models/play_repeat.dart';
import 'package:flutter/foundation.dart';

/// Shares playback order between the player and its next-video controls.
class PlaybackModeController extends ValueNotifier<PlayRepeat> {
  PlaybackModeController(super.value, {required this.onChanged}) {
    if (_continues(value)) _resumeMode = value;
  }

  final ValueChanged<PlayRepeat> onChanged;
  PlayRepeat _resumeMode = PlayRepeat.autoPlayRelated;

  static bool _continues(PlayRepeat mode) => switch (mode) {
    PlayRepeat.listOrder ||
    PlayRepeat.listCycle ||
    PlayRepeat.autoPlayRelated => true,
    _ => false,
  };

  bool get autoplayNext => _continues(value);

  @override
  set value(PlayRepeat mode) {
    if (mode == value) return;
    if (_continues(mode)) _resumeMode = mode;
    super.value = mode;
    onChanged(mode);
  }

  void setAutoplayNext(bool enabled) {
    value = enabled ? _resumeMode : PlayRepeat.pause;
  }
}
