import 'dart:async';

import 'package:PiliPlus/pages/common/common_controller.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _Controller with ScrollOrRefreshMixin {
  @override
  final scrollController = ScrollController();
  int refreshes = 0;
  double? offsetOnRefresh;
  Completer<void>? refreshCompletion;

  @override
  Future<void> onRefresh() async {
    refreshes++;
    offsetOnRefresh = scrollController.offset;
    await refreshCompletion?.future;
  }
}

void main() {
  Future<_Controller> mount(WidgetTester tester) async {
    final controller = _Controller();
    addTearDown(controller.scrollController.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ListView.builder(
          controller: controller.scrollController,
          itemExtent: 100,
          itemCount: 100,
          itemBuilder: (_, index) => Text('$index'),
        ),
      ),
    );
    return controller;
  }

  for (final screens in [0.0, 0.5, 1.0, 2.0]) {
    testWidgets('double tap at $screens screens', (tester) async {
      final controller = await mount(tester);
      controller.scrollController.jumpTo(
        screens * controller.scrollController.position.viewportDimension,
      );
      final action = controller.onNavigationGesture(forceRefresh: false);
      await tester.pumpAndSettle();
      await action;
      expect(controller.scrollController.offset, 0);
      expect(controller.refreshes, screens < 1 ? 1 : 0);
      if (screens < 1) expect(controller.offsetOnRefresh, 0);
    });
  }

  testWidgets('long press at any depth returns to top before refreshing', (
    tester,
  ) async {
    final controller = await mount(tester);
    controller.scrollController.jumpTo(5000);
    final action = controller.onNavigationGesture(forceRefresh: true);
    await tester.pumpAndSettle();
    await action;
    expect(controller.offsetOnRefresh, 0);
    expect(controller.refreshes, 1);
  });

  testWidgets('repeated gestures do not overlap refresh requests', (
    tester,
  ) async {
    final controller = await mount(tester);
    controller.refreshCompletion = Completer<void>();
    final action = controller.onNavigationGesture(forceRefresh: true);
    await tester.pumpAndSettle();
    await controller.onNavigationGesture(forceRefresh: true);
    expect(controller.refreshes, 1);
    controller.refreshCompletion!.complete();
    await action;
  });

  testWidgets('switching tabs during return to top skips the old refresh', (
    tester,
  ) async {
    final controller = await mount(tester);
    controller.scrollController.jumpTo(200);
    var current = true;
    final action = controller.onNavigationGesture(
      forceRefresh: true,
      isCurrent: () => current,
    );
    current = false;
    await tester.pumpAndSettle();
    await action;
    expect(controller.refreshes, 0);
  });

  test('unattached pages are skipped', () async {
    final controller = _Controller();
    addTearDown(controller.scrollController.dispose);
    await controller.onNavigationGesture(forceRefresh: true);
    expect(controller.refreshes, 0);
  });
}
