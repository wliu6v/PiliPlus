import 'dart:async';
import 'dart:io';

import 'package:PiliPlus/common/widgets/flutter/refresh_indicator.dart'
    as custom;
import 'package:PiliPlus/pages/common/common_controller.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';

class _Controller with ScrollOrRefreshMixin {
  @override
  final scrollController = ScrollController();
  int refreshes = 0;
  final completed = Completer<void>();

  @override
  Future<void> onRefresh() {
    refreshes++;
    return completed.future;
  }
}

void main() {
  late Directory directory;
  setUpAll(() async {
    directory = await Directory('build').createTemp('indicator-test-');
    Hive.init(directory.path);
    GStorage.setting = await Hive.openBox('setting');
  });
  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  for (final force in [false, true]) {
    testWidgets(
      'navigation refresh shows and dismisses indicator: force=$force',
      (tester) async {
        final controller = _Controller();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: custom.RefreshIndicator(
                onRefresh: controller.onRefresh,
                child: ListView.builder(
                  controller: controller.scrollController,
                  itemExtent: 100,
                  itemCount: 30,
                  itemBuilder: (_, index) => Text('$index'),
                ),
              ),
            ),
          ),
        );
        expect(find.byType(RefreshProgressIndicator), findsNothing);
        final action = controller.onNavigationGesture(forceRefresh: force);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.byType(RefreshProgressIndicator), findsOneWidget);
        final indicatorRect = tester.getRect(
          find.byType(RefreshProgressIndicator),
        );
        expect(indicatorRect.top, greaterThanOrEqualTo(0));
        expect(indicatorRect.height, greaterThan(0));
        expect(controller.refreshes, 1);
        await controller.onNavigationGesture(forceRefresh: force);
        expect(controller.refreshes, 1);
        controller.completed.complete();
        await tester.pumpAndSettle();
        await action;
        expect(find.byType(RefreshProgressIndicator), findsNothing);
        await tester.pumpWidget(const SizedBox.shrink());
        controller.scrollController.dispose();
      },
    );
  }
}
