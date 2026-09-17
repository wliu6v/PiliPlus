import 'dart:async';

import 'package:PiliPlus/pages/live_room/live_room_monitor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('retries offline rooms and stops after playback is ready', (
    tester,
  ) async {
    var checks = 0;
    final monitor = LiveRoomMonitor(check: (_) async => ++checks == 3);
    addTearDown(monitor.dispose);
    await monitor.refresh();
    expect(checks, 1);
    await tester.pump(const Duration(seconds: 15));
    expect(checks, 2);
    await tester.pump(const Duration(seconds: 15));
    expect(checks, 3);
    await tester.pump(const Duration(minutes: 1));
    expect(checks, 3);
  });

  testWidgets(
    'LIVE checks immediately without restarting successful playback',
    (tester) async {
      final result = Completer<bool>();
      var checks = 0;
      final monitor = LiveRoomMonitor(
        check: (_) {
          checks++;
          return result.future;
        },
      );
      addTearDown(monitor.dispose);
      final request = monitor.refresh();
      await monitor.refresh();
      await monitor.refresh();
      expect(checks, 1);
      result.complete(true);
      await request;
      await tester.pump(const Duration(minutes: 1));
      expect(checks, 1);
    },
  );

  testWidgets('LIVE during an offline request queues one immediate retry', (
    tester,
  ) async {
    final result = Completer<bool>();
    var checks = 0;
    final monitor = LiveRoomMonitor(
      check: (_) => ++checks == 1 ? result.future : Future.value(true),
    );
    addTearDown(monitor.dispose);
    final request = monitor.refresh();
    await monitor.refresh();
    result.complete(false);
    await request;
    await tester.pump(const Duration(milliseconds: 1));
    expect(checks, 2);
  });

  testWidgets('pause invalidates requests and resume checks again', (
    tester,
  ) async {
    final result = Completer<bool>();
    late bool Function() firstIsCurrent;
    var checks = 0;
    final monitor = LiveRoomMonitor(
      check: (isCurrent) {
        if (++checks == 1) {
          firstIsCurrent = isCurrent;
          return result.future;
        }
        return Future.value(true);
      },
    );
    addTearDown(monitor.dispose);
    final request = monitor.refresh();
    expect(firstIsCurrent(), isTrue);
    monitor.pause();
    expect(firstIsCurrent(), isFalse);
    monitor.resume();
    result.complete(true);
    await request;
    await tester.pump(const Duration(milliseconds: 1));
    expect(checks, 2);
  });

  testWidgets('PREPARING invalidates an in-flight successful connection', (
    tester,
  ) async {
    final result = Completer<bool>();
    late bool Function() isCurrent;
    var checks = 0;
    final monitor = LiveRoomMonitor(
      check: (current) {
        if (++checks == 1) {
          isCurrent = current;
          return result.future;
        }
        return Future.value(false);
      },
    );
    addTearDown(monitor.dispose);
    final request = monitor.refresh();
    monitor.invalidateAndRefresh();
    expect(isCurrent(), isFalse);
    result.complete(true);
    await request;
    await tester.pump(const Duration(milliseconds: 1));
    expect(checks, 2);
    await tester.pump(const Duration(seconds: 15));
    expect(checks, 3);
    monitor.dispose();
  });

  testWidgets('returning to a playing room reactivates future live events', (
    tester,
  ) async {
    var checks = 0;
    var ready = true;
    final monitor = LiveRoomMonitor(
      check: (_) async {
        checks++;
        return ready;
      },
    );
    addTearDown(monitor.dispose);
    await monitor.refresh();
    monitor
      ..pause()
      ..resume(checkImmediately: false);
    expect(checks, 1);
    ready = false;
    monitor.invalidateAndRefresh();
    await tester.pump(const Duration(milliseconds: 1));
    expect(checks, 2);
    ready = true;
    await monitor.refresh();
    expect(checks, 3);
    await tester.pump(const Duration(minutes: 1));
    expect(checks, 3);
  });

  testWidgets('dispose cancels retries and invalidates late responses', (
    tester,
  ) async {
    var checks = 0;
    late bool Function() isCurrent;
    final monitor = LiveRoomMonitor(
      check: (current) async {
        isCurrent = current;
        checks++;
        return false;
      },
    );
    await monitor.refresh();
    monitor.dispose();
    expect(isCurrent(), isFalse);
    monitor.resume();
    await tester.pump(const Duration(minutes: 1));
    expect(checks, 1);
  });
}
