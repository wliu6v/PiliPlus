import 'package:PiliPlus/models_new/live/live_danmaku/danmaku_msg.dart';
import 'package:PiliPlus/pages/danmaku/danmaku_model.dart';
import 'package:PiliPlus/pages/live_room/live_danmaku_backfill.dart';
import 'package:flutter_test/flutter_test.dart';

DanmakuMsg _msg(String id, String text, {int mid = 1, int ts = 100}) =>
    DanmakuMsg(
      name: 'user$mid',
      text: text,
      extra: LiveDanmaku(id: id, mid: mid, dmType: 0, ts: ts, ct: ''),
    );

List<String> _texts(List<DanmakuMsg> items) => [
  for (final item in items) item.text,
];

void main() {
  test('keeps only the history that is not shown yet, in order', () {
    final missing = LiveDanmakuBackfill.missing(
      shown: [_msg('a', 'one'), _msg('b', 'two')],
      history: [_msg('b', 'two'), _msg('c', 'three'), _msg('d', 'four')],
    );
    expect(_texts(missing), ['three', 'four']);
  });

  test('matches by sender, time and text when ids differ', () {
    final missing = LiveDanmakuBackfill.missing(
      shown: [_msg('live-1', 'hello', mid: 7, ts: 200)],
      history: [
        _msg('history-1', 'hello', mid: 7, ts: 200),
        _msg('history-2', 'hello', mid: 8, ts: 200),
        _msg('history-3', 'hello', mid: 7, ts: 201),
      ],
    );
    expect(missing.map((e) => e.extra.id), ['history-2', 'history-3']);
  });

  test('ignores chat entries that are not danmaku', () {
    final missing = LiveDanmakuBackfill.missing(
      shown: ['notice', 42, _msg('a', 'one')],
      history: [_msg('a', 'one'), _msg('b', 'two')],
    );
    expect(_texts(missing), ['two']);
  });

  test('drops repeats inside the history itself', () {
    final missing = LiveDanmakuBackfill.missing(
      shown: const [],
      history: [_msg('a', 'one'), _msg('a', 'one'), _msg('b', 'two')],
    );
    expect(_texts(missing), ['one', 'two']);
  });

  test('a second identical prefetch adds nothing', () {
    final history = [_msg('a', 'one'), _msg('b', 'two'), _msg('c', 'three')];
    final first = LiveDanmakuBackfill.missing(shown: const [], history: history);
    expect(_texts(first), ['one', 'two', 'three']);
    final second = LiveDanmakuBackfill.missing(shown: first, history: history);
    expect(second, isEmpty);
  });

  test('messages without an id still dedupe by content', () {
    final missing = LiveDanmakuBackfill.missing(
      shown: [_msg('', 'one')],
      history: [_msg('', 'one'), _msg('', 'two'), _msg('', 'three', ts: 101)],
    );
    expect(_texts(missing), ['two', 'three']);
  });

  test('only compares against the latest shown messages', () {
    final shown = [
      for (var i = 0; i <= LiveDanmakuBackfill.lookback; i++)
        _msg('$i', 'text$i', ts: i),
    ];
    final missing = LiveDanmakuBackfill.missing(
      shown: shown,
      history: [_msg('0', 'text0', ts: 0), _msg('1', 'text1', ts: 1)],
    );
    // The oldest entry has scrolled out of the comparison window.
    expect(_texts(missing), ['text0']);
  });
}
