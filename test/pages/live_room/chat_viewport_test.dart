import 'package:PiliPlus/common/widgets/flutter/live_list_view.dart';
import 'package:PiliPlus/pages/live_room/widgets/chat_viewport.dart';
import 'package:PiliPlus/pages/live_room/widgets/composer_size_reporter.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final size in [const Size(402, 874), const Size(375, 667)]) {
    testWidgets('composer keeps latest chat visible on $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final scroll = ScrollController();
      final composerHeight = ValueNotifier(0.0);
      addTearDown(scroll.dispose);
      addTearDown(composerHeight.dispose);
      var followLatest = true;
      Future<void> show(double height) async {
        if (height == 0) composerHeight.value = 0;
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Stack(
              children: [
                Column(
                  children: [
                    SizedBox(
                      key: const ValueKey('player'),
                      height: 100 + size.width * 9 / 16,
                    ),
                    Expanded(
                      child: ValueListenableBuilder(
                        valueListenable: composerHeight,
                        builder: (_, value, _) => LiveChatViewport(
                          composerHeight: value,
                          input: const SizedBox(
                            key: ValueKey('input'),
                            height: 90,
                          ),
                          chat: LiveListView.separated(
                            controller: scroll,
                            physics: LiveChatScrollPhysics(
                              followLatest: () => followLatest,
                            ),
                            itemCount: 30,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, i) => SizedBox(
                              height: i.isEven ? 24 : 32,
                              child: Text('Message $i'),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (height > 0)
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: LiveComposerSizeReporter(
                      onHeightChanged: (value) => composerHeight.value = value,
                      child: SizedBox(
                        key: const ValueKey('composer'),
                        height: height,
                        width: size.width,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await show(0);
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
      final player = tester.getRect(find.byKey(const ValueKey('player')));
      final initialViewport = scroll.position.viewportDimension;
      // Keyboard animation, taller keyboard, emoji panel, and keyboard dismissal.
      for (final height in [180.0, 280.0, 320.0, 240.0, 48.0, 0.0]) {
        await show(height);
        expect(find.byKey(const ValueKey('input')), findsOneWidget);
        expect(tester.getRect(find.byKey(const ValueKey('player'))), player);
        final chatBottom = tester.getBottomLeft(find.text('Message 29')).dy;
        final inputTop = tester
            .getTopLeft(find.byKey(const ValueKey('input')))
            .dy;
        final availableBottom = height == 0
            ? size.height - 90
            : tester.getTopLeft(find.byKey(const ValueKey('composer'))).dy;
        if (height > 90) {
          expect(inputTop, closeTo(availableBottom, 0.5));
        } else {
          expect(inputTop, closeTo(size.height - 90, 0.5));
        }
        expect(chatBottom, lessThanOrEqualTo(availableBottom));
        expect(scroll.position.extentAfter, lessThanOrEqualTo(1));
        expect(tester.takeException(), isNull);
      }
      expect(scroll.position.viewportDimension, initialViewport);

      // Reading history must not be mistaken for live following.
      followLatest = false;
      scroll.jumpTo(100);
      await tester.pumpAndSettle();
      await show(280);
      expect(scroll.offset, 100);
      expect(scroll.position.extentAfter, greaterThan(100));

      // An exceptionally tall keyboard can consume all chat space.
      await show(size.height);
      expect(tester.takeException(), isNull);
      expect(tester.getRect(find.byKey(const ValueKey('player'))), player);
    });
  }
}
