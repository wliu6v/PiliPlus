import 'dart:async';

import 'package:PiliPlus/common/widgets/flutter/refresh_indicator.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/utils/extension/scroll_controller_ext.dart';
import 'package:easy_debounce/easy_throttle.dart';
import 'package:flutter/widgets.dart' show ScrollController, GlobalKey, Curves;
import 'package:get/get.dart';

mixin RefreshImplMixin on ScrollOrRefreshMixin {
  @override
  final GlobalKey<RefreshIndicatorState> refreshKey = .new();

  @override
  Future<void> showRefresh() => refreshKey.currentState?.show() ?? onRefresh();
}

mixin ScrollOrRefreshMixin {
  ScrollController get scrollController;

  GlobalKey<RefreshIndicatorState>? get refreshKey => null;

  // Ordered from the content viewport to any outer collapsing header.
  List<ScrollController> get navigationScrollControllers => [scrollController];

  bool _navigationGestureRunning = false;

  Future<void> onNavigationGesture({
    required bool forceRefresh,
    bool Function()? isCurrent,
  }) async {
    if (_navigationGestureRunning) return;
    final positions = navigationScrollControllers
        .expand((controller) => controller.positions)
        .where((position) => position.hasContentDimensions)
        .toSet()
        .toList();
    if (positions.isEmpty) return;
    final viewport = positions.first.viewportDimension;
    final distance = positions.fold<double>(
      0,
      (total, position) =>
          total +
          (position.pixels - position.minScrollExtent).clamp(
            0,
            double.infinity,
          ),
    );
    final refresh = forceRefresh || distance < viewport || distance == 0;
    _navigationGestureRunning = true;
    try {
      await Future.wait(
        positions.map((position) {
          final top = position.minScrollExtent;
          if ((position.pixels - top).abs() >= viewport * 7) {
            position.jumpTo(top);
            return Future<void>.value();
          }
          return position.animateTo(
            top,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
          );
        }),
      );
      // A route or nested tab may have changed during the animation.
      final current = navigationScrollControllers
          .expand((controller) => controller.positions)
          .toSet();
      if (refresh &&
          (isCurrent?.call() ?? true) &&
          positions.every(current.contains)) {
        // Use the visible page's refresh callback and animation together.
        // The first position belongs to the active content in nested pages.
        for (final position in positions) {
          final indicator = position.context.notificationContext
              ?.findAncestorStateOfType<RefreshIndicatorState>();
          if (indicator != null) {
            await indicator.show();
            return;
          }
        }
        await onRefresh();
      }
    } finally {
      _navigationGestureRunning = false;
    }
  }

  void animateToTop() => scrollController.animToTop();

  Future<void> onRefresh();

  Future<void> showRefresh() => onRefresh();

  void toTopOrRefresh() {
    if (scrollController.hasClients) {
      if (scrollController.position.pixels == 0) {
        EasyThrottle.throttle(
          'topOrRefresh',
          const Duration(milliseconds: 500),
          showRefresh,
        );
      } else {
        animateToTop();
      }
    }
  }
}

abstract class CommonController<R, T> extends GetxController
    with ScrollOrRefreshMixin {
  @override
  final ScrollController scrollController = ScrollController();

  bool isLoading = false;
  Rx<LoadingState> get loadingState;

  Future<LoadingState<R>> customGetData();

  Future<void> queryData([bool isRefresh = true]);

  bool customHandleResponse(bool isRefresh, Success<R> response) {
    return false;
  }

  bool handleError(String? errMsg) {
    return false;
  }

  @override
  Future<void> onRefresh() {
    return queryData();
  }

  Future<void> onLoadMore() {
    return queryData(false);
  }

  Future<void> onReload() {
    return onRefresh();
  }

  @override
  void onClose() {
    scrollController.dispose();
    super.onClose();
  }
}
