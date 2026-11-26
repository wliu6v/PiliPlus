import 'package:PiliPlus/pages/live_room/live_playback_watchdog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const tick = Duration(seconds: 3);

  testWidgets('leaves an advancing stream alone', (tester) async {
    var position = 0;
    var recoveries = 0;
    final watchdog = LivePlaybackWatchdog(
      sample: () => (playing: true, position: position += 3000),
      recover: () => recoveries++,
    )..start();
    await tester.pump(const Duration(minutes: 1));
    expect(recoveries, 0);
    watchdog.stop();
  });

  testWidgets('recovers a stream that stopped by itself', (tester) async {
    var recoveries = 0;
    final watchdog = LivePlaybackWatchdog(
      sample: () => (playing: false, position: 1000),
      recover: () => recoveries++,
    )..start();
    await tester.pump(tick);
    expect(recoveries, 0);
    await tester.pump(tick);
    expect(recoveries, 1);
    watchdog.stop();
  });

  testWidgets('gives a buffering stream longer before recovering', (
    tester,
  ) async {
    var recoveries = 0;
    final watchdog = LivePlaybackWatchdog(
      sample: () => (playing: true, position: 1000),
      recover: () => recoveries++,
    )..start();
    await tester.pump(tick * 4);
    expect(recoveries, 0);
    await tester.pump(tick);
    expect(recoveries, 1);
    watchdog.stop();
  });

  testWidgets('never recovers while playback is not expected', (tester) async {
    var recoveries = 0;
    final watchdog = LivePlaybackWatchdog(
      sample: () => null,
      recover: () => recoveries++,
    )..start();
    await tester.pump(const Duration(minutes: 1));
    expect(recoveries, 0);
    watchdog.stop();
  });

  testWidgets('a manual pause discards the idle time counted so far', (
    tester,
  ) async {
    var expected = true;
    var recoveries = 0;
    final watchdog = LivePlaybackWatchdog(
      sample: () => expected ? (playing: false, position: 1000) : null,
      recover: () => recoveries++,
    )..start();
    await tester.pump(tick);
    expected = false;
    await tester.pump(tick);
    expected = true;
    await tester.pump(tick);
    expect(recoveries, 0);
    await tester.pump(tick);
    expect(recoveries, 1);
    watchdog.stop();
  });

  testWidgets(
    'hurry shortens the wait for a stalled stream until it advances',
    (
      tester,
    ) async {
      var position = 1000;
      var recoveries = 0;
      final watchdog =
          LivePlaybackWatchdog(
              sample: () => (playing: true, position: position),
              recover: () => recoveries++,
            )
            ..start()
            ..hurry();
      await tester.pump(tick * 2);
      expect(recoveries, 1);

      watchdog.hurry();
      await tester.pump(tick);
      position = 4000;
      await tester.pump(tick);
      // Advanced once, so the stream is back on the longer limit.
      await tester.pump(tick * 4);
      expect(recoveries, 1);
      await tester.pump(tick);
      expect(recoveries, 2);
      watchdog.stop();
    },
  );

  testWidgets('keeps recovering while the stream stays down', (tester) async {
    var recoveries = 0;
    final watchdog = LivePlaybackWatchdog(
      sample: () => (playing: false, position: 0),
      recover: () => recoveries++,
    )..start();
    await tester.pump(tick * 6);
    expect(recoveries, 3);
    watchdog.stop();
  });

  testWidgets('stop ends the checks', (tester) async {
    var recoveries = 0;
    final watchdog = LivePlaybackWatchdog(
      sample: () => (playing: false, position: 0),
      recover: () => recoveries++,
    )..start();
    await tester.pump(tick);
    watchdog.stop();
    await tester.pump(const Duration(minutes: 1));
    expect(recoveries, 0);
  });
}
