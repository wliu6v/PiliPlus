part of 'package:PiliPlus/pages/live_room/controller.dart';

mixin _LiveDMStreamMixin
    on
        GetxController,
        _LiveDMTrimMixin,
        _LiveSCMixin,
        _LiveDMMixin,
        _LiveBlockMixin {
  LiveMessageStream? _msgStream;
  LiveMessageStream? get msgStream => _msgStream;

  late final headerKey = GlobalKey<TimeBatteryMixin>();
  late final RxString title = ''.obs;
  late final RxnString onlineCount = RxnString();
  late final RxnString watchedShow = RxnString();
  Widget get watchedWidget => Obx(() {
    if (watchedShow.value case final watchedShow?) {
      return Text(
        watchedShow,
        style: const TextStyle(
          fontSize: 12,
          color: Colors.white,
        ),
      );
    }
    return const SizedBox.shrink();
  });

  // The stream is wanted from start until stop, including while reconnecting.
  bool _wantMsgStream = false;
  bool _fetchingDmInfo = false;
  // Set when a connection ends, so the next one fills the gap from history.
  bool _dmNeedsBackfill = false;
  Timer? _dmRetryTimer;
  int _dmRetryCount = 0;

  void startLiveMsgStream() {
    _wantMsgStream = true;
    // Prefetch is guarded against overlapping calls; only kick it when the
    // chat is still empty so a later reconnect uses backfill instead.
    if (messages.isEmpty) {
      prefetchDM();
      if (showSuperChat) getSuperChatMsg();
    }
    if (_msgStream != null || _fetchingDmInfo || _dmRetryTimer != null) {
      return;
    }
    _connectMsgStream();
  }

  Future<void> _connectMsgStream() async {
    if (dmInfo == null) {
      _fetchingDmInfo = true;
      final res = await LiveHttp.liveRoomGetDanmakuToken(roomId: roomId);
      _fetchingDmInfo = false;
      if (isClosed) return;
      final info = res.dataOrNull;
      dmInfo = info;
      if (!_wantMsgStream || _msgStream != null) return;
      if (info == null) {
        _retryMsgStream();
        return;
      }
    }
    initDm(dmInfo!);
  }

  Future<void> initDm(LiveDmInfoData info) async {
    if (info.hostList.isEmpty) {
      dmInfo = null;
      _retryMsgStream();
      return;
    }
    final stream = LiveMessageStream(
      streamToken: info.token,
      roomId: roomId,
      uid: Accounts.heartbeat.mid,
      servers: info.hostList
          .map((host) => 'wss://${host.host}:${host.wssPort}/sub')
          .toList(),
    )..addEventListener(_danmakuListener);
    stream
      ..onReady = () {
        if (identical(_msgStream, stream)) _onMsgStreamReady();
      }
      ..onDisconnected = () {
        if (identical(_msgStream, stream)) _onMsgStreamDisconnected();
      };
    _msgStream = stream;
    // Only the first failure is worth a toast; retries stay quiet.
    stream.init(silent: _dmRetryCount > 0);
  }

  void _onMsgStreamReady() {
    _dmRetryCount = 0;
    if (_dmNeedsBackfill) {
      _dmNeedsBackfill = false;
      _backfillDm();
    }
  }

  void _onMsgStreamDisconnected() {
    _msgStream = null;
    _dmNeedsBackfill = true;
    // The token and hosts may have expired along with the connection.
    dmInfo = null;
    if (isClosed || !_wantMsgStream) return;
    _retryMsgStream();
  }

  void _retryMsgStream() {
    _dmRetryTimer?.cancel();
    // 2s, 4s, 8s, 16s, then every 30s.
    final seconds = _dmRetryCount < 4 ? 2 << _dmRetryCount : 30;
    _dmRetryCount++;
    _dmRetryTimer = Timer(Duration(seconds: seconds), () {
      _dmRetryTimer = null;
      if (isClosed || !_wantMsgStream || _msgStream != null) return;
      _connectMsgStream();
    });
  }

  /// Skips the remaining backoff, e.g. when the app returns to the foreground.
  void retryMsgStreamNow() {
    if (_dmRetryTimer == null) return;
    _dmRetryTimer!.cancel();
    _dmRetryTimer = null;
    _connectMsgStream();
  }

  // The server only keeps the latest few messages, so a long gap stays partial.
  Future<void> _backfillDm() async {
    if (messages.isEmpty) return;
    final res = await LiveHttp.liveRoomDmPrefetch(roomId: roomId);
    if (isClosed) return;
    if (res case Success(:final response?)) {
      final missing = LiveDanmakuBackfill.missing(
        shown: messages,
        history: response.where(
          (item) => !isBlocked(item.text, item.extra.mid),
        ),
      );
      for (final item in missing) {
        addDm(item);
      }
    }
  }

  void addDm(dynamic msg, [DanmakuContentItem<DanmakuExtra>? item]) {
    _trimDm();

    if (plPlayerController.showDanmaku) {
      if (item != null && plPlayerController.enableShowLiveDanmaku.value) {
        danmakuController?.addDanmaku(item);
      }
      if (autoScroll && !disableAutoScroll.value) {
        messages.add(msg);
        scrollToBottom();
        return;
      }
    }

    messages.addOnly(msg);
  }

  @pragma('vm:notify-debugger-on-exception')
  void _danmakuListener(dynamic obj) {
    try {
      // logger.i(' 原始弹幕消息 ======> ${jsonEncode(obj)}');
      switch (obj['cmd']) {
        case 'DANMU_MSG':
          final info = obj['info'];
          final first = info[0];
          final content = first[15];
          final user = content['user'];
          // final midHash = first[7];
          final uid = user['uid'] as int;
          final msg = info[1];
          if (isBlocked(msg, uid)) {
            return;
          }
          final Map<String, dynamic> extra = jsonDecode(content['extra']);
          final name = user['base']['name'];
          BaseEmote? uemote;
          if (first[13] case Map<String, dynamic> map) {
            uemote = BaseEmote.fromJson(map);
          }
          final checkInfo = info[9];
          final liveExtra = LiveDanmaku(
            id: extra['id_str'],
            mid: uid,
            dmType: extra['dm_type'],
            ts: checkInfo['ts'],
            ct: checkInfo['ct'],
          );
          Owner? reply;
          final replyMid = extra['reply_mid'];
          if (replyMid != null && replyMid != 0) {
            reply = Owner(
              mid: replyMid,
              name: extra['reply_uname'],
            );
          }
          addDm(
            DanmakuMsg(
              name: name,
              text: msg,
              emots: (extra['emots'] as Map<String, dynamic>?)?.map(
                (k, v) => MapEntry(k, BaseEmote.fromJson(v)),
              ),
              uemote: uemote,
              extra: liveExtra,
              reply: reply,
              medalInfo: GlobalData().showMedal
                  ? UinfoMedal.lightMedal(user['medal'])
                  : null,
            ),
            DanmakuContentItem(
              msg,
              color: DanmakuOptions.blockColorful
                  ? Colors.white
                  : DmUtils.decimalToColor(extra['color']),
              type: DmUtils.getPosition(extra['mode']),
              // extra['send_from_me'] is invalid
              selfSend: isMainLogin && uid == mid,
              extra: liveExtra,
            ),
          );
          break;
        case 'SUPER_CHAT_MESSAGE' when showSuperChat:
          final item = SuperChatItem.fromJson(obj['data'], roomId);
          superChatMsg.insert(0, item);
          addDm(item);
          if (!enableFSSC) return;
          if (Platform.isAndroid && AndroidHelper.isPipMode) return;
          if (plPlayerController.showDanmaku &&
              (isFullScreen || plPlayerController.isDesktopPip)) {
            fsSC.value = item.copyWith(
              endTime: math.min(
                item.endTime,
                DateTime.now().millisecondsSinceEpoch ~/ 1000 + 10,
              ),
            );
          }
          break;
        // case 'SUPER_CHAT_MESSAGE_DELETE' when showSuperChat:
        //   if (obj['roomid'] == roomId) {
        //     final ids = obj['data']?['ids'] as List?;
        //     if (ids != null && ids.isNotEmpty) {
        //       if (superChatType == .valid) {
        //         superChatMsg.removeWhere((e) => ids.contains(e.id));
        //       } else {
        //         bool? refresh;
        //         for (final id in ids) {
        //           if (superChatMsg.firstWhereOrNull((e) => e.id == id)
        //               case final item?) {
        //             item.deleted = true;
        //             refresh ??= true;
        //           }
        //         }
        //         if (refresh ?? false) {
        //           superChatMsg.refresh();
        //         }
        //       }
        //     }
        //   }
        case 'WATCHED_CHANGE':
          watchedShow.value = obj['data']['text_large'];
          break;
        case 'ONLINE_RANK_COUNT':
          onlineCount.value = NumUtils.numFormat(obj['data']['count']);
          break;
        case 'ROOM_CHANGE':
          title.value = obj['data']['title'];
          break;
        case 'MESSAGEBOX_USER_MEDAL_CHANGE':
          if (kDebugMode) {
            debugPrint(Utils.jsonEncoder.convert(obj));
          }
          if (isMainLogin) {
            final json = obj['data']['uinfo_medal'];
            final updateRuid = json['ruid'];
            final medalRuid = medal.rawValue?.ruid;
            if (medalRuid == updateRuid ||
                (medalRuid == null && updateRuid == ruid)) {
              medal.value = .fromJson(json);
            }
          }
          break;
      }
    } catch (e, s) {
      if (kDebugMode) {
        Utils.reportError(e, s);
      }
    }
  }

  void stopLiveMsgStream() {
    _wantMsgStream = false;
    _dmRetryTimer?.cancel();
    _dmRetryTimer = null;
    _dmRetryCount = 0;
    if (_msgStream != null) {
      _dmNeedsBackfill = true;
      _msgStream!.close();
      _msgStream = null;
    }
  }
}
