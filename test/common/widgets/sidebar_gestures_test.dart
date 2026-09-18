import 'package:PiliPlus/common/widgets/navigation_bar_gestures.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final drawer in [false, true]) {
    testWidgets('sidebar full destination gestures: drawer=$drawer', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1194, 834));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final keys = List.generate(3, (_) => GlobalKey());
      final gestures = <(int, bool)>[];
      var taps = 0;
      Widget icon(int i) => SizedBox(
        key: keys[i],
        width: 24,
        height: 24,
        child: const Icon(Icons.home),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Row(
              children: [
                TooltipVisibility(
                  visible: false,
                  child: NavigationBarGestures(
                    count: 3,
                    destinationKeys: keys,
                    onGesture: (i, force) => gestures.add((i, force)),
                    child: drawer
                        ? SizedBox(
                            width: 180,
                            child: NavigationDrawer(
                              selectedIndex: 0,
                              onDestinationSelected: (_) => taps++,
                              children: [
                                const SizedBox(
                                  height: 150,
                                  child: Center(child: Text('Header')),
                                ),
                                for (var i = 0; i < 3; i++)
                                  NavigationDrawerDestination(
                                    icon: icon(i),
                                    selectedIcon: icon(i),
                                    label: Text('Tab $i'),
                                  ),
                              ],
                            ),
                          )
                        : NavigationRail(
                            groupAlignment: 0.5,
                            selectedIndex: 0,
                            leading: const SizedBox(
                              height: 150,
                              child: Text('Header'),
                            ),
                            labelType: NavigationRailLabelType.selected,
                            onDestinationSelected: (_) => taps++,
                            destinations: [
                              for (var i = 0; i < 3; i++)
                                NavigationRailDestination(
                                  icon: icon(i),
                                  selectedIcon: icon(i),
                                  label: Text('Tab $i'),
                                ),
                            ],
                          ),
                  ),
                ),
                const Expanded(child: SizedBox()),
              ],
            ),
          ),
        ),
      );
      // Exercise tile padding, outside the icon itself.
      final tile = find
          .ancestor(
            of: find.byKey(keys[1]),
            matching: find.byWidgetPredicate((w) => w is InkResponse),
          )
          .first;
      final rect = tester.getRect(tile);
      final point = Offset(rect.right - 8, rect.center.dy);
      await tester.tapAt(point);
      await tester.pump(kDoubleTapMinTime);
      await tester.tapAt(point);
      await tester.pumpAndSettle();
      expect(gestures, [(1, false)]);
      expect(taps, 0);
      await tester.longPress(find.byKey(keys[2]));
      await tester.pumpAndSettle();
      expect(gestures, [(1, false), (2, true)]);
      await tester.longPress(find.text('Header'));
      await tester.pumpAndSettle();
      expect(gestures.length, 2);
      await tester.tap(find.byKey(keys[0]));
      await tester.pump(kDoubleTapTimeout);
      await tester.pumpAndSettle();
      expect(taps, 1);
    });
  }
}
