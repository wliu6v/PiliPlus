part of 'package:PiliPlus/pages/live_room/controller.dart';

mixin _LiveDMMixin
    on GetxController, _LiveDataMixin, _LiveSCMixin, _LiveBlockMixin {
  LiveDmInfoData? dmInfo;
  List<RichTextItem>? savedDanmaku;

  int builtLength = 0;
  final messages = <dynamic>[].obs;
  bool get shouldRefresh => builtLength != messages.length;

  bool autoScroll = true;
  late final disableAutoScroll = false.obs;
  late final ScrollController scrollController;
  // startLiveMsgStream can fire twice before the first history response lands
  bool _prefetchInFlight = false;

  @override
  void onInit() {
    scrollController = ScrollController()..addListener(_scrollListener);
    super.onInit();
  }

  Future<void> prefetchDM() async {
    if (_prefetchInFlight) return;
    _prefetchInFlight = true;
    try {
      final res = await LiveHttp.liveRoomDmPrefetch(roomId: roomId);
      if (isClosed) return;
      if (res case Success(:final response)) {
        if (response != null && response.isNotEmpty) {
          final missing = LiveDanmakuBackfill.missing(
            shown: messages,
            history: response.where(
              (item) => !isBlocked(item.text, item.extra.mid),
            ),
          );
          if (missing.isEmpty) return;
          messages.addAll(missing);
          scrollToBottom();
        }
      } else {
        if (kDebugMode) {
          Utils.reportError(res.toString());
        }
      }
    } finally {
      _prefetchInFlight = false;
    }
  }

  void refreshMsgIfNeeded() {
    if (shouldRefresh) {
      WidgetsBinding.instance.addPostFrameCallback((_) => messages.refresh());
    }
  }

  void scrollToBottom() {
    EasyThrottle.throttle(
      'liveDm',
      const Duration(milliseconds: 500),
      () => WidgetsBinding.instance.addPostFrameCallback(_scrollToBottom),
    );
  }

  void _scrollToBottom([_]) {
    if (scrollController.hasClients) {
      scrollController.animateTo(
        scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 500),
        curve: Curves.linearToEaseOut,
      );
    }
  }

  void handleJumpToBottom() {
    disableAutoScroll.value = false;
    if (shouldRefresh) {
      messages.refresh();
      WidgetsBinding.instance.addPostFrameCallback(_jumpToBottom);
    } else {
      _jumpToBottom();
    }
  }

  void _jumpToBottom([_]) {
    if (scrollController.hasClients) {
      scrollController.jumpTo(scrollController.position.maxScrollExtent);
    }
  }

  void _scrollListener() {
    final userScrollDirection = scrollController.position.userScrollDirection;
    if (userScrollDirection == .forward) {
      disableAutoScroll.value = true;
    } else if (userScrollDirection == .reverse) {
      final pos = scrollController.position;
      if (pos.maxScrollExtent - pos.pixels <= 100 && disableAutoScroll.value) {
        disableAutoScroll.value = false;
        refreshMsgIfNeeded();
      }
    }
  }

  @override
  void onClose() {
    messages.clear();
    savedDanmaku?.clear();
    savedDanmaku = null;
    scrollController
      ..removeListener(_scrollListener)
      ..dispose();
    super.onClose();
  }
}
