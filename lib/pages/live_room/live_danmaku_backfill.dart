import 'package:PiliPlus/models_new/live/live_danmaku/danmaku_msg.dart';

/// Picks the recent-history danmaku that the chat list does not show yet, so a
/// reconnect can fill the gap without repeating messages.
abstract final class LiveDanmakuBackfill {
  /// How many of the latest shown messages are compared against the history.
  static const int lookback = 200;

  static String _idKey(DanmakuMsg msg) => msg.extra.id.toString();

  static String _contentKey(DanmakuMsg msg) =>
      '${msg.extra.mid}|${msg.extra.ts}|${msg.text}';

  static List<DanmakuMsg> missing({
    required List<dynamic> shown,
    required Iterable<DanmakuMsg> history,
  }) {
    final ids = <String>{};
    final contents = <String>{};
    final start = shown.length > lookback ? shown.length - lookback : 0;
    for (var i = start; i < shown.length; i++) {
      final item = shown[i];
      if (item is DanmakuMsg) {
        final id = _idKey(item);
        if (id.isNotEmpty) ids.add(id);
        contents.add(_contentKey(item));
      }
    }
    final result = <DanmakuMsg>[];
    for (final item in history) {
      final id = _idKey(item);
      final content = _contentKey(item);
      // History can repeat itself too, so remember what was just accepted.
      if ((id.isNotEmpty && !ids.add(id)) || !contents.add(content)) {
        continue;
      }
      result.add(item);
    }
    return result;
  }
}
