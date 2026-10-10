import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models_new/live/live_danmaku/danmaku_msg.dart';
import 'package:PiliPlus/pages/danmaku/danmaku_model.dart';
import 'package:PiliPlus/pages/live_room/live_danmaku_send_confirm.dart';
import 'package:flutter_test/flutter_test.dart';

DanmakuMsg _msg({
  required String text,
  required int mid,
  required Object ts,
}) {
  return DanmakuMsg(
    name: 'me',
    text: text,
    extra: LiveDanmaku(
      id: '1',
      mid: mid,
      dmType: 0,
      ts: ts,
      ct: 'ct',
    ),
  );
}

void main() {
  final sentAt = DateTime.fromMillisecondsSinceEpoch(1_780_000_000_000);

  test('API code 0 is not treated as a visible send', () {
    final result = LiveDanmakuSendConfirm.interpretApiResponse({
      'code': 0,
      'message': '0',
      'msg': '0',
      'data': {
        'mode_info': {'extra': '{"content":"晨勃"}'},
      },
    });
    expect(result.isSuccess, isTrue);
  });

  test('API non-zero code is an immediate failure', () {
    final result = LiveDanmakuSendConfirm.interpretApiResponse({
      'code': 10031,
      'message': '弹幕发送过快',
    });
    expect(result, isA<Error>());
    expect(result.toString(), '弹幕发送过快');
  });

  test('matching uses sender and nearby timestamps', () {
    expect(
      LiveDanmakuSendConfirm.hasRecentMatch(
        messages: [
          _msg(text: '晨勃', mid: 42, ts: 1_780_000_001),
        ],
        text: '晨勃',
        mid: 42,
        sentAt: sentAt,
      ),
      isTrue,
    );
    expect(
      LiveDanmakuSendConfirm.hasRecentMatch(
        messages: [
          _msg(text: '晨勃', mid: 99, ts: 1_780_000_001),
        ],
        text: '晨勃',
        mid: 42,
        sentAt: sentAt,
      ),
      isFalse,
    );
    expect(
      LiveDanmakuSendConfirm.hasRecentMatch(
        messages: [
          _msg(text: '晨勃', mid: 42, ts: 1_779_999_990),
        ],
        text: '晨勃',
        mid: 42,
        sentAt: sentAt,
      ),
      isFalse,
    );
  });

  testWidgets('incoming self danmaku confirms a pending send', (tester) async {
    final watcher = LiveDanmakuSendWatcher();
    addTearDown(watcher.dispose);
    // Live danmaku mids are typed ints since 2.1.6; the pending send may still
    // carry a string mid, so the comparison must stay type-tolerant.
    final future = watcher.watch(
      text: 'hello',
      mid: '42',
      sentAt: sentAt,
      existing: const [],
    );
    watcher.onMessage(_msg(text: 'hello', mid: 42, ts: 1_780_000_002));
    expect(await future, LiveDanmakuSendWatchResult.confirmed);
  });

  testWidgets('no matching danmaku within 3 seconds is a miss', (tester) async {
    final watcher = LiveDanmakuSendWatcher();
    addTearDown(watcher.dispose);
    final future = watcher.watch(
      text: '晨勃',
      mid: 42,
      sentAt: sentAt,
      existing: [
        _msg(text: 'other', mid: 42, ts: 1_780_000_001),
      ],
    );
    await tester.pump(const Duration(seconds: 3));
    expect(await future, LiveDanmakuSendWatchResult.missed);
  });

  testWidgets('a danmaku already in the 3s window confirms immediately', (
    tester,
  ) async {
    final watcher = LiveDanmakuSendWatcher();
    addTearDown(watcher.dispose);
    final future = watcher.watch(
      text: 'hello',
      mid: 42,
      sentAt: sentAt,
      existing: [
        _msg(text: 'hello', mid: 42, ts: 1_779_999_998),
      ],
    );
    expect(await future, LiveDanmakuSendWatchResult.confirmed);
    await tester.pump(const Duration(seconds: 3));
  });
}
