import 'package:PiliPlus/plugin/pl_player/models/play_repeat.dart';
import 'package:PiliPlus/plugin/pl_player/models/playback_mode_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('pause enables recommendations and persists only actual changes', () {
    final writes = <PlayRepeat>[];
    final mode = PlaybackModeController(
      PlayRepeat.pause,
      onChanged: writes.add,
    );
    addTearDown(mode.dispose);
    expect(mode.autoplayNext, isFalse);
    mode.setAutoplayNext(true);
    expect(mode.value, PlayRepeat.autoPlayRelated);
    mode
      ..setAutoplayNext(true)
      ..setAutoplayNext(false);
    expect(mode.value, PlayRepeat.pause);
    expect(writes, [PlayRepeat.autoPlayRelated, PlayRepeat.pause]);
  });

  for (final initial in [
    PlayRepeat.listOrder,
    PlayRepeat.listCycle,
    PlayRepeat.autoPlayRelated,
  ]) {
    test('quick toggle restores ${initial.name}', () {
      final mode = PlaybackModeController(initial, onChanged: (_) {});
      addTearDown(mode.dispose);
      expect(mode.autoplayNext, isTrue);
      mode.setAutoplayNext(false);
      expect(mode.value, PlayRepeat.pause);
      mode.setAutoplayNext(true);
      expect(mode.value, initial);
    });
  }

  test('advanced playback order remains authoritative', () {
    final mode = PlaybackModeController(PlayRepeat.pause, onChanged: (_) {});
    addTearDown(mode.dispose);
    var notifications = 0;
    mode
      ..addListener(() => notifications++)
      ..value = PlayRepeat.listCycle;
    expect(mode.autoplayNext, isTrue);
    mode
      ..setAutoplayNext(false)
      ..setAutoplayNext(true);
    expect(mode.value, PlayRepeat.listCycle);
    expect(notifications, 3);
    mode.value = PlayRepeat.singleCycle;
    expect(mode.autoplayNext, isFalse);
  });

  test('single repeat does not count as continuing to the next video', () {
    final mode = PlaybackModeController(
      PlayRepeat.singleCycle,
      onChanged: (_) {},
    );
    addTearDown(mode.dispose);
    expect(mode.autoplayNext, isFalse);
    mode.setAutoplayNext(true);
    expect(mode.value, PlayRepeat.autoPlayRelated);
  });
}
