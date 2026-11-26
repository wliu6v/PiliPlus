import 'dart:async' show Timer, StreamSubscription;
import 'dart:convert' show jsonDecode;
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:PiliPlus/common/widgets/dialog/report.dart';
import 'package:PiliPlus/common/widgets/flutter/text_field/controller.dart';
import 'package:PiliPlus/http/constants.dart';
import 'package:PiliPlus/http/live.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/http/video.dart';
import 'package:PiliPlus/models/common/super_chat_type.dart';
import 'package:PiliPlus/models/common/video/base_quality.dart';
import 'package:PiliPlus/models/model_owner.dart';
import 'package:PiliPlus/models_new/live/live_danmaku/danmaku_msg.dart';
import 'package:PiliPlus/models_new/live/live_danmaku/live_emote.dart';
import 'package:PiliPlus/models_new/live/live_dm_info/data.dart';
import 'package:PiliPlus/models_new/live/live_info_by_user/medal.dart';
import 'package:PiliPlus/models_new/live/live_medal_wall/uinfo_medal.dart';
import 'package:PiliPlus/models_new/live/live_room_info_h5/data.dart';
import 'package:PiliPlus/models_new/live/live_room_play_info/codec.dart';
import 'package:PiliPlus/models_new/live/live_room_play_info/stream.dart';
import 'package:PiliPlus/models_new/live/live_superchat/item.dart';
import 'package:PiliPlus/models_new/live/live_trace/data.dart';
import 'package:PiliPlus/pages/danmaku/danmaku_model.dart';
import 'package:PiliPlus/pages/fans_medal/controller.dart';
import 'package:PiliPlus/pages/live_room/send_danmaku/route.dart';
import 'package:PiliPlus/pages/live_room/live_danmaku_backfill.dart';
import 'package:PiliPlus/pages/live_room/live_danmaku_send_confirm.dart';
import 'package:PiliPlus/pages/live_room/live_playback_watchdog.dart';
import 'package:PiliPlus/pages/live_room/live_room_monitor.dart';
import 'package:PiliPlus/pages/live_room/send_danmaku/view.dart';
import 'package:PiliPlus/pages/video/widgets/header_control.dart';
import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:PiliPlus/plugin/pl_player/models/data_source.dart';
import 'package:PiliPlus/plugin/pl_player/models/pause_cause.dart';
import 'package:PiliPlus/plugin/pl_player/utils/danmaku_options.dart';
import 'package:PiliPlus/services/logger.dart' show logger;
import 'package:PiliPlus/services/service_locator.dart';
import 'package:PiliPlus/tcp/live.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/accounts/account.dart';
import 'package:PiliPlus/utils/android/bindings.g.dart';
import 'package:PiliPlus/utils/connectivity_utils.dart';
import 'package:PiliPlus/utils/danmaku_utils.dart';
import 'package:PiliPlus/utils/duration_utils.dart';
import 'package:PiliPlus/utils/extension/get_ext.dart';
import 'package:PiliPlus/utils/extension/iterable_ext.dart';
import 'package:PiliPlus/utils/extension/rx_ext.dart';
import 'package:PiliPlus/utils/global_data.dart';
import 'package:PiliPlus/utils/ios/pip_helper.dart';
import 'package:PiliPlus/utils/num_utils.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:PiliPlus/utils/theme_utils.dart';
import 'package:PiliPlus/utils/utils.dart';
import 'package:PiliPlus/utils/video_utils.dart';
import 'package:canvas_danmaku/canvas_danmaku.dart';
import 'package:collection/collection.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:easy_debounce/easy_throttle.dart';
import 'package:flutter/foundation.dart' show kDebugMode, kReleaseMode;
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

part 'package:PiliPlus/pages/live_room/controller_mixin/block.dart';
part 'package:PiliPlus/pages/live_room/controller_mixin/data.dart';
part 'package:PiliPlus/pages/live_room/controller_mixin/dm.dart';
part 'package:PiliPlus/pages/live_room/controller_mixin/dm_stream.dart';
part 'package:PiliPlus/pages/live_room/controller_mixin/dm_trim.dart';
part 'package:PiliPlus/pages/live_room/controller_mixin/like.dart';
part 'package:PiliPlus/pages/live_room/controller_mixin/medal.dart';
part 'package:PiliPlus/pages/live_room/controller_mixin/sc.dart';
part 'package:PiliPlus/pages/live_room/controller_mixin/size.dart';
part 'package:PiliPlus/pages/live_room/controller_mixin/time.dart';
part 'package:PiliPlus/pages/live_room/controller_mixin/trace.dart';

const int _kMaxChatCount = 500;
const int _kTrimCount = _kMaxChatCount + 50;
const int _kSafeTrimIndex = 200;

class LiveRoomController extends GetxController
    with
        _LiveDataMixin,
        _LiveSCMixin,
        _LiveTimeMixin,
        _LiveTraceMixin,
        _LiveMedalMixin,
        _LiveBlockMixin,
        _LiveDMMixin,
        _LiveDMTrimMixin,
        _LiveDMStreamMixin,
        _LiveSizeMixin,
        _LiveLikeMixin {
  LiveRoomController(this.heroTag);
  final String heroTag;

  @override
  int roomId = Get.arguments;
  @override
  final plPlayerController = PlPlayerController.getInstance(isLive: true);

  final isWaitingForLive = false.obs;
  final composerHeight = 0.0.obs;
  bool composerOpen = false;
  final _sendWatcher = LiveDanmakuSendWatcher();
  final connectionMessage = '正在连接直播间…'.obs;
  late final LiveRoomMonitor _roomMonitor;
  late final LivePlaybackWatchdog _watchdog;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  bool _roomActive = true;
  bool _autoFullScreenFlag = false;
  // 本次重连由自动恢复触发，期间用户手动暂停则不再自动播放
  bool _autoRecovering = false;
  bool _recoveryNotified = false;
  // 回到前台时仍停留在非手动暂停，允许自动恢复
  bool _resumeOnForeground = false;
  // 离开页面期间播放器可能被其他页面使用，返回时还原暂停来源
  PauseCause? _suspendedPauseCause;

  void suspendRoom() {
    if (_roomActive) {
      _suspendedPauseCause = plPlayerController.pauseCause;
    }
    _roomActive = false;
    _roomMonitor.pause();
    stopService();
  }

  void resumeRoom() {
    if (isClosed) return;
    if (!_roomActive) {
      plPlayerController.pauseCause = _suspendedPauseCause;
    }
    _roomActive = true;
    final shouldCheck = isWaitingForLive.value || !isLoaded.value;
    _roomMonitor.resume(checkImmediately: shouldCheck);
    if (shouldCheck) {
      startLiveMsgStream();
    }
  }

  /// 播放停止时是否保留弹幕连接：等待开播、异常中断、重连中都不断开
  bool get keepsDanmakuOnStop =>
      isWaitingForLive.value ||
      !isLoaded.value ||
      plPlayerController.pauseCause == null ||
      _roomMonitor.isBusy;

  bool get _backgroundPlayAllowed =>
      PlatformUtils.isDesktop ||
      plPlayerController.continuePlayInBackground.value ||
      (Platform.isIOS && IOSPipHelper.isActive);

  void onAppLifecycleChanged(AppLifecycleState state) {
    switch (state) {
      case .resumed:
        final cause = plPlayerController.pauseCause;
        _resumeOnForeground = cause == .system || cause == .interrupt;
        _watchdog.hurry();
        retryMsgStreamNow();
      case .paused || .detached:
        _resumeOnForeground = false;
        // 不允许后台播放时，避免重连在后台开始播放
        if (!_backgroundPlayAllowed && isLoaded.value) {
          _roomMonitor.pause();
        }
      default:
    }
  }

  // 返回 null 表示当前不应处于播放状态
  LivePlaybackSample? _playbackSample() {
    if (isClosed || !_roomActive) return null;
    if (isWaitingForLive.value || !isLoaded.value || _roomMonitor.isBusy) {
      return null;
    }
    final player = plPlayerController;
    if (!player.isLive || player.dataStatus.value == .loading) return null;
    final playing = player.playerStatus.isPlaying;
    final cause = playing ? null : player.pauseCause;
    if (playing) {
      _resumeOnForeground = false;
    } else if (cause == .user || (cause != null && !_resumeOnForeground)) {
      return null;
    }
    final inBackground = switch (WidgetsBinding.instance.lifecycleState) {
      .hidden || .paused || .detached => true,
      _ => false,
    };
    if (inBackground && (cause != null || !_backgroundPlayAllowed)) {
      return null;
    }
    return (playing: playing, position: player.positionInMilliseconds);
  }

  Future<void> _recoverPlayback() async {
    final player = plPlayerController;
    final cause = player.pauseCause;
    if (cause == .interrupt) {
      // 通话等占用期间无法取回音频焦点，等下次再试
      final granted = await audioSessionHandler?.setActive(true) ?? true;
      if (!granted) return;
      if (_playbackSample() == null || player.playerStatus.isPlaying) return;
    }
    if (kDebugMode) debugPrint('Live playback stopped ($cause), reconnecting');
    if (cause == null && !_recoveryNotified) {
      _recoveryNotified = true;
      SmartDialog.showToast('直播中断，正在自动恢复…');
    }
    _autoRecovering = true;
    _roomMonitor.refresh();
  }

  void _onConnectivityChanged(List<ConnectivityResult> result) {
    if (isClosed || !_roomActive) return;
    if (result.every((e) => e == ConnectivityResult.none)) return;
    // 网络恢复或切换后不必等下一次重试
    if (_roomMonitor.isBusy) _roomMonitor.refresh();
    retryMsgStreamNow();
    _watchdog.hurry();
  }

  void _waitForLive() {
    _autoRecovering = false;
    isWaitingForLive.value = true;
    isLoaded.value = false;
    connectionMessage.value = '当前直播间未开播，开播后将自动播放';
    videoUrl = null;
    liveTime.value = null;
    _stopLiveTimeTimer();
    _stopSizeSub();
    plPlayerController.pause();
    startLiveMsgStream();
  }

  void startService({bool startDM = true}) {
    _startLiveTimeTimer();
    _startLiveTraceTimer();
    if (startDM) startLiveMsgStream();
  }

  void stopService({bool stopDM = true}) {
    _stopLiveTimeTimer();
    _stopLiveTraceTimer();
    if (stopDM) stopLiveMsgStream();
  }

  @override
  void onInit() {
    super.onInit();
    _roomMonitor = LiveRoomMonitor(check: _checkLiveRoom);
    _watchdog = LivePlaybackWatchdog(
      sample: _playbackSample,
      recover: _recoverPlayback,
    )..start();
    if (PlatformUtils.isMobile) {
      _connectivitySub = Connectivity().onConnectivityChanged.listen(
        _onConnectivityChanged,
        onError: (_) {},
      );
    }
    Future.wait(
      [queryLiveUrl(autoFullScreenFlag: true), queryLiveInfoH5()],
    ).whenComplete(_initLiveTraceIfNeeded);
    if (heartbeat.isLogin && !Pref.historyPause) {
      VideoHttp.roomEntryAction(roomId: roomId);
    }
  }

  Future<void>? playerInit({
    bool autoplay = true,
    bool autoFullScreenFlag = false,
  }) {
    if (videoUrl == null) {
      return null;
    }
    return plPlayerController.setDataSource(
      NetworkSource(videoSource: videoUrl!, audioSource: null),
      isLive: true,
      autoplay: autoplay,
      isVertical: isPortrait.value,
      autoFullScreenFlag: autoFullScreenFlag,
    );
  }

  Future<void> queryLiveUrl({bool autoFullScreenFlag = false}) {
    _autoFullScreenFlag = autoFullScreenFlag;
    _autoRecovering = false;
    return _roomMonitor.refresh();
  }

  bool _codecHasUrl(CodecItem codec) => codec.urlInfo.isNotEmpty;

  bool _streamHasUrl(Stream item) => item.format.any(
    (format) => format.codec.any(_codecHasUrl),
  );

  Future<bool> _checkLiveRoom(bool Function() isCurrent) async {
    try {
      currentQn.value ??= .fromCode(
        await ConnectivityUtils.isWiFi
            ? Pref.liveQuality
            : Pref.liveQualityCellular,
      );
      if (!isCurrent()) return false;
      final res = await LiveHttp.liveRoomInfo(
        roomId: roomId,
        qn: currentQn.value!.code,
        onlyAudio: plPlayerController.onlyPlayAudio.value,
      );
      if (!isCurrent()) return false;
      if (res case Success(:final response)) {
        ruid = response.uid;
        if (response.roomId case final roomId?) {
          this.roomId = roomId;
        }
        if (!isLoaded.value && isMainLogin) {
          await _fetchBlockRules();
        }
        if (!isCurrent()) return false;
        startLiveMsgStream();
        if (response.liveStatus != 1) {
          _waitForLive();
          return false;
        }
        final available = response.playurlInfo?.playurl?.stream;
        if (available == null ||
            available.isEmpty ||
            !available.any(_streamHasUrl)) {
          connectionMessage.value = '主播已开播，正在获取播放地址…';
          return false;
        }
        stream = available.where(_streamHasUrl).toList();
        for (final item in stream) {
          item.format.removeWhere((format) => !format.codec.any(_codecHasUrl));
          for (final format in item.format) {
            format.codec.removeWhere((codec) => !_codecHasUrl(codec));
          }
        }
        isPortrait.value = response.isPortrait ?? false;
        streamIndex = formatIndex = codecIndex = liveUrlIndex = 0;
        _initStreamIndex();
        final fullscreen = _autoFullScreenFlag;
        _autoFullScreenFlag = false;
        await initLiveUrl(
          streamIndex: streamIndex,
          formatIndex: formatIndex,
          codecIndex: codecIndex,
          liveUrlIndex: liveUrlIndex,
          autoplay: false,
          autoFullScreenFlag: fullscreen,
        );
        if (!isCurrent()) return false;
        if (plPlayerController.dataStatus.value != .loaded) {
          connectionMessage.value = '播放连接失败，正在重试…';
          return false;
        }
        if (!_autoRecovering || plPlayerController.pauseCause != .user) {
          await plPlayerController.play();
          if (!isCurrent()) return false;
        }
        _autoRecovering = false;
        _recoveryNotified = false;
        liveTime.value = response.liveTime;
        _startLiveTimeTimer();
        isWaitingForLive.value = false;
        isLoaded.value = true;
        return true;
      }
      connectionMessage.value = isWaitingForLive.value
          ? '当前直播间未开播，连接暂时失败，正在重试…'
          : '直播间连接失败，正在重试…';
    } catch (error) {
      if (isCurrent()) {
        connectionMessage.value = '直播间连接失败，正在重试…';
        if (kDebugMode) debugPrint('Live room connection failed: $error');
      }
    }
    return false;
  }

  late List<Stream> stream;
  int streamIndex = 0;
  int formatIndex = 0;
  int codecIndex = 0;
  int liveUrlIndex = 0;

  void _initStreamIndex() {
    final pref = Pref.liveStream;
    if (pref != null) {
      try {
        final String protocolName = pref[0];
        final String formatName = pref[1];
        final String codecName = pref[2];
        for (var (i, s) in stream.indexed) {
          if (s.protocolName == protocolName) {
            streamIndex = i;
            for (var (j, f) in s.format.indexed) {
              if (f.formatName == formatName) {
                formatIndex = j;
                for (var (k, c) in f.codec.indexed) {
                  if (c.codecName == codecName) {
                    codecIndex = k;
                    return;
                  }
                }
              }
            }
          }
        }
      } catch (_) {}
    }
  }

  Future<void>? initLiveUrl({
    int streamIndex = 0,
    int formatIndex = 0,
    int codecIndex = 0,
    int liveUrlIndex = 0,
    bool autoplay = true,
    bool autoFullScreenFlag = false,
  }) {
    this.streamIndex = streamIndex;
    this.formatIndex = formatIndex;
    this.codecIndex = codecIndex;
    this.liveUrlIndex = liveUrlIndex;

    final CodecItem item = stream
        .getOrFirst(streamIndex)
        .format
        .getOrFirst(formatIndex)
        .codec
        .getOrFirst(codecIndex);
    acceptQnList = item.acceptQn;
    // 以服务端返回的码率为准
    currentQn.value = item.currentQn;
    videoUrl = VideoUtils.getLiveCdnUrl(item, index: liveUrlIndex);
    return playerInit(
      autoplay: autoplay,
      autoFullScreenFlag: autoFullScreenFlag,
    )?.whenComplete(() {
      if (!isClosed && _roomActive) _startSizeSub();
    });
  }

  Future<void> queryLiveInfoH5() async {
    final res = await LiveHttp.liveRoomInfoH5(roomId: roomId);
    if (res case Success(:final response)) {
      roomInfoH5.value = response;
      title.value = response.roomInfo?.title ?? '';
      watchedShow.value = response.watchedShow?.textLarge;
      videoPlayerServiceHandler?.onVideoDetailChange(response, roomId, heroTag);
    } else {
      res.toast();
    }
  }

  @override
  void _danmakuListener(dynamic obj) {
    try {
      if (!_roomActive) return;
      switch (obj['cmd']) {
        case 'LIVE':
          if (isWaitingForLive.value || !isLoaded.value) {
            connectionMessage.value = '主播已开播，正在连接…';
            _roomMonitor.refresh();
          }
          return;
        case 'PREPARING':
          _waitForLive();
          _roomMonitor.invalidateAndRefresh();
          return;
      }
    } catch (error) {
      if (kDebugMode) debugPrint('Live room event failed: $error');
      return;
    }
    super._danmakuListener(obj);
  }

  @override
  void addDm(dynamic msg, [DanmakuContentItem<DanmakuExtra>? item]) {
    if (msg is DanmakuMsg) {
      _sendWatcher.onMessage(msg);
    }
    super.addDm(msg, item);
  }

  Future<LiveDanmakuSendWatchResult> watchSelfDanmaku({
    required String text,
    required DateTime sentAt,
  }) {
    return _sendWatcher.watch(
      text: text,
      mid: mid,
      sentAt: sentAt,
      existing: messages,
    );
  }

  void restoreFailedDanmaku(List<RichTextItem> draft) {
    if (isClosed || draft.isEmpty) return;
    List<RichTextItem> copy() => [
      for (final item in draft)
        RichTextItem.fromStart(
          item.text,
          rawText: item.rawText,
          type: item.type,
          emote: item.emote,
          id: item.id,
        ),
    ];
    savedDanmaku = copy();
    void reopen() {
      if (isClosed) return;
      savedDanmaku = copy();
      onSendDanmaku();
    }

    if (composerOpen) {
      Get.back();
      WidgetsBinding.instance.addPostFrameCallback((_) => reopen());
    } else {
      reopen();
    }
  }

  @override
  void onClose() {
    _roomActive = false;
    _watchdog.stop();
    _connectivitySub?.cancel();
    _roomMonitor.dispose();
    _sendWatcher.dispose();
    stopService();
    super.onClose();
  }

  // 修改画质
  Future<void>? changeQn(LiveQuality qn) {
    if (currentQn.value == qn) {
      return null;
    }
    currentQn.value = qn;
    return queryLiveUrl();
  }

  void toastNotLogin() {
    SmartDialog.showToast('账号未登录');
  }

  final playerKey = GlobalKey();
  LiveDanmakuRoute<void>? _composerRoute;

  void dismissComposerFromPlayer() => _composerRoute?.dismissFromPlayer();

  void onSendDanmaku([bool fromEmote = false]) {
    if (kReleaseMode && !isMainLogin) {
      toastNotLogin();
      return;
    }
    if (composerOpen) return;
    getUserMedal();
    final route = LiveDanmakuRoute<void>(
      playerKey: playerKey,
      pageBuilder: (context, animation, secondaryAnimation) {
        return Theme(
          data: ThemeUtils.darkTheme,
          child: LiveSendDmPanel(
            liveRoomController: this,
            items: savedDanmaku,
            autofocus: !fromEmote,
            panelType: fromEmote ? .emoji : .none,
            onSave: (msg) {
              if (msg.isEmpty) {
                savedDanmaku?.clear();
                savedDanmaku = null;
              } else {
                savedDanmaku = msg.toList();
              }
            },
          ),
        );
      },
      transitionDuration: fromEmote
          ? const Duration(milliseconds: 400)
          : PlatformUtils.isDesktop
          ? const Duration(milliseconds: 350)
          : const Duration(milliseconds: 400),
    );
    _composerRoute = route;
    Get.key.currentState!.push(route).whenComplete(() {
      if (identical(_composerRoute, route)) _composerRoute = null;
    });
  }

  void onAtUser(DanmakuMsg item) {
    savedDanmaku = [
      RichTextItem.fromStart(
        '@${item.name} ',
        rawText: item.extra.mid.toString(),
        type: .at,
        id: item.extra.id.toString(),
      ),
    ];
    onSendDanmaku();
  }

  void reportSC(SuperChatItem item) {
    if (!isMainLogin) {
      toastNotLogin();
      return;
    }
    autoWrapReportDialog(
      Get.context!,
      ReportOptions.liveDanmakuReport,
      withContent: ReportOptions.liveDanmakuReportCheck,
      contentRequired: ReportOptions.liveDanmakuReportCheck,
      (reasonType, reasonDesc, banUid) {
        return LiveHttp.superChatReport(
          id: item.id,
          roomId: roomId,
          uid: item.uid,
          msg: item.message,
          reason: ReportOptions.liveDanmakuReport['']![reasonType]!,
          ts: item.ts,
          token: item.token,
        );
      },
    );
  }

  void toggleDanmaku() {
    final newVal = !plPlayerController.enableShowLiveDanmaku.rawValue;
    plPlayerController.enableShowLiveDanmaku.value = newVal;
    if (!plPlayerController.tempPlayerConf) {
      GStorage.setting.put(
        SettingBoxKey.enableShowLiveDanmaku,
        newVal,
      );
    }
  }
}
