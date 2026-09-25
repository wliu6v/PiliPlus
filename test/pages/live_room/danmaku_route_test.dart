import 'package:PiliPlus/pages/live_room/send_danmaku/route.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'one player swipe dismisses composer and reaches fullscreen gesture',
    (tester) async {
      final playerKey = GlobalKey();
      final navigatorKey = GlobalKey<NavigatorState>();
      LiveDanmakuRoute<void>? route;
      var fullscreen = false;
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigatorKey,
          home: Scaffold(
            body: Align(
              alignment: Alignment.topCenter,
              child: Listener(
                onPointerDown: (_) => route?.dismissFromPlayer(),
                child: GestureDetector(
                  onVerticalDragUpdate: (details) {
                    if (details.delta.dy < 0) fullscreen = true;
                  },
                  child: Container(
                    key: playerKey,
                    height: 240,
                    color: Colors.black,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      route = LiveDanmakuRoute<void>(
        playerKey: playerKey,
        transitionDuration: const Duration(milliseconds: 400),
        pageBuilder: (_, _, _) => const Align(
          alignment: Alignment.bottomCenter,
          child: Material(
            child: SizedBox(height: 200, child: TextField(autofocus: true)),
          ),
        ),
      );
      navigatorKey.currentState!.push(route);
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'draft');
      // Editing the composer must not reach the player or dismiss the route.
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      expect(route.isCurrent, isTrue);
      expect(find.text('draft'), findsOneWidget);
      expect(fullscreen, isFalse);

      // Swiping outside the player must not trigger its fullscreen gesture.
      await tester.dragFrom(const Offset(400, 350), const Offset(0, -50));
      await tester.pumpAndSettle();
      expect(route.isCurrent, isTrue);
      expect(fullscreen, isFalse);

      // The original pointer stream survives composer dismissal and animation.
      final gesture = await tester.startGesture(const Offset(400, 180));
      await tester.pump(const Duration(milliseconds: 450));
      await gesture.moveBy(const Offset(0, -40));
      await gesture.moveBy(const Offset(0, -60));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(fullscreen, isTrue);
      expect(find.byType(TextField), findsNothing);
      expect(navigatorKey.currentState!.canPop(), isFalse);

      // The usual outside tap still dismisses the composer.
      final nextRoute = LiveDanmakuRoute<void>(
        playerKey: playerKey,
        pageBuilder: (_, _, _) => const Align(
          alignment: Alignment.bottomCenter,
          child: Material(
            child: SizedBox(height: 150, child: Text('composer')),
          ),
        ),
      );
      navigatorKey.currentState!.push(nextRoute);
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(400, 350));
      await tester.pumpAndSettle();
      expect(navigatorKey.currentState!.canPop(), isFalse);
      expect(tester.takeException(), isNull);
    },
  );
}
