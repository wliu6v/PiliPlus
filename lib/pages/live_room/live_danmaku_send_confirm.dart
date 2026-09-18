import 'dart:async';

import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models_new/live/live_danmaku/danmaku_msg.dart';

enum LiveDanmakuSendWatchResult { confirmed, missed, cancelled }

abstract final class LiveDanmakuSendConfirm {
  static const Duration window = Duration(seconds: 3);

  static LoadingState<void> interpretApiResponse(dynamic data) {
    if (data is! Map) {
      return const Error('发送失败');
    }
    final code = data['code'];
    if (code == 0 || code == '0') {
      return const Success(null);
    }
    final message = data['message']?.toString() ?? data['msg']?.toString();
    final codeInt = code is int ? code : int.tryParse('$code');
    if (message == null || message.isEmpty || message == '0') {
      return Error('发送失败', code: codeInt);
    }
    return Error(message, code: codeInt);
  }

  static bool sameMid(Object? left, Object? right) {
    if (left == right) return true;
    if (left == null || right == null) return false;
    return left.toString() == right.toString();
  }

  static bool isSelfMessage({
    required DanmakuMsg msg,
    required String text,
    required Object mid,
  }) {
    return msg.text.trim() == text.trim() && sameMid(msg.extra.mid, mid);
  }

  static int? timestampMillis(Object? ts) {
    final value = switch (ts) {
      int v => v,
      num v => v.toInt(),
      String v => int.tryParse(v),
      _ => null,
    };
    if (value == null) return null;
    return value > 9999999999 ? value : value * 1000;
  }

  static bool isWithinWindow({
    required Object? ts,
    required DateTime sentAt,
    Duration window = window,
  }) {
    final tsMs = timestampMillis(ts);
    if (tsMs == null) return false;
    final delta = tsMs - sentAt.millisecondsSinceEpoch;
    return delta.abs() <= window.inMilliseconds;
  }

  static bool matchesRecent({
    required DanmakuMsg msg,
    required String text,
    required Object mid,
    required DateTime sentAt,
    Duration window = window,
  }) {
    return isSelfMessage(msg: msg, text: text, mid: mid) &&
        isWithinWindow(ts: msg.extra.ts, sentAt: sentAt, window: window);
  }

  static bool hasRecentMatch({
    required Iterable<dynamic> messages,
    required String text,
    required Object mid,
    required DateTime sentAt,
    Duration window = window,
  }) {
    for (final item in messages) {
      if (item is DanmakuMsg &&
          matchesRecent(
            msg: item,
            text: text,
            mid: mid,
            sentAt: sentAt,
            window: window,
          )) {
        return true;
      }
    }
    return false;
  }
}

class LiveDanmakuSendWatcher {
  LiveDanmakuSendWatcher({this.window = LiveDanmakuSendConfirm.window});

  final Duration window;
  Completer<LiveDanmakuSendWatchResult>? _completer;
  Timer? _timer;
  String? _text;
  Object? _mid;

  Future<LiveDanmakuSendWatchResult> watch({
    required String text,
    required Object mid,
    required DateTime sentAt,
    required Iterable<dynamic> existing,
    Duration? timeout,
  }) {
    cancel();
    _text = text;
    _mid = mid;
    if (LiveDanmakuSendConfirm.hasRecentMatch(
      messages: existing,
      text: text,
      mid: mid,
      sentAt: sentAt,
      window: window,
    )) {
      _clear();
      return Future.value(LiveDanmakuSendWatchResult.confirmed);
    }
    final completer = Completer<LiveDanmakuSendWatchResult>();
    _completer = completer;
    _timer = Timer(timeout ?? window, () {
      if (!completer.isCompleted) {
        completer.complete(LiveDanmakuSendWatchResult.missed);
      }
      _clear();
    });
    return completer.future;
  }

  void onMessage(DanmakuMsg msg) {
    final completer = _completer;
    final text = _text;
    final mid = _mid;
    if (completer == null ||
        completer.isCompleted ||
        text == null ||
        mid == null) {
      return;
    }
    if (LiveDanmakuSendConfirm.isSelfMessage(msg: msg, text: text, mid: mid)) {
      completer.complete(LiveDanmakuSendWatchResult.confirmed);
      _timer?.cancel();
      _clear();
    }
  }

  void cancel() {
    _timer?.cancel();
    final completer = _completer;
    if (completer != null && !completer.isCompleted) {
      completer.complete(LiveDanmakuSendWatchResult.cancelled);
    }
    _clear();
  }

  void dispose() => cancel();

  void _clear() {
    _timer = null;
    _completer = null;
    _text = null;
    _mid = null;
  }
}
