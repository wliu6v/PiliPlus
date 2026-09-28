import 'package:PiliPlus/plugin/pl_player/models/play_repeat.dart';
import 'package:PiliPlus/plugin/pl_player/models/playback_mode_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('cycles pause, existing autoplay, queue only and persists changes', () {
    final writes = <PlayRepeat>[];
    final mode = PlaybackModeController(
      PlayRepeat.pause,
      onChanged: writes.add,
    );
    addTearDown(mode.dispose);
    mode.cycle();
    expect(mode.value, PlayRepeat.autoPlayRelated);
    expect(mode.label, '完整自动连播');
    mode.cycle();
    expect(mode.value, PlayRepeat.autoPlayQueue);
    mode.cycle();
    expect(mode.value, PlayRepeat.pause);
    mode.value = PlayRepeat.pause;
    expect(writes, [
      PlayRepeat.autoPlayRelated,
      PlayRepeat.autoPlayQueue,
      PlayRepeat.pause,
    ]);
  });

  test('legacy stored indices and advanced modes stay unchanged', () {
    expect(PlayRepeat.values.take(5), [
      PlayRepeat.pause,
      PlayRepeat.listOrder,
      PlayRepeat.singleCycle,
      PlayRepeat.listCycle,
      PlayRepeat.autoPlayRelated,
    ]);
    for (final initial in [
      PlayRepeat.listOrder,
      PlayRepeat.singleCycle,
      PlayRepeat.listCycle,
    ]) {
      final mode = PlaybackModeController(initial, onChanged: (_) {});
      expect(mode.value, initial);
      expect(mode.label, initial.label);
      mode.cycle();
      expect(mode.value, PlayRepeat.pause);
      mode.dispose();
    }
  });
}
