import 'package:PiliPlus/common/widgets/navigation_bar_gestures.dart';
import 'package:PiliPlus/common/widgets/floating_navigation_bar.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final style in ['material3', 'material2', 'floating']) {
    testWidgets('full destination gestures with $style', (
      tester,
    ) async {
      final gestures = <(int, bool)>[];
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: TooltipVisibility(
              visible: false,
              child: NavigationBarGestures(
                count: 3,
                onGesture: (index, force) => gestures.add((index, force)),
                child: style == 'floating'
                    ? FloatingNavigationBar(
                        onDestinationSelected: (_) => taps++,
                        selectedIndex: 0,
                        destinations: const [
                          FloatingNavigationDestination(
                            icon: Icon(Icons.home),
                            label: 'Home',
                          ),
                          FloatingNavigationDestination(
                            icon: Icon(Icons.history),
                            label: 'Later',
                          ),
                          FloatingNavigationDestination(
                            icon: Icon(Icons.person),
                            label: 'Mine',
                          ),
                        ],
                      )
                    : style == 'material3'
                    ? NavigationBar(
                        selectedIndex: 0,
                        onDestinationSelected: (_) => taps++,
                        destinations: const [
                          NavigationDestination(
                            icon: Icon(Icons.home),
                            label: 'Home',
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.history),
                            label: 'Later',
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.person),
                            label: 'Mine',
                          ),
                        ],
                      )
                    : BottomNavigationBar(
                        onTap: (_) => taps++,
                        type: BottomNavigationBarType.fixed,
                        items: const [
                          BottomNavigationBarItem(
                            icon: Icon(Icons.home),
                            label: 'Home',
                          ),
                          BottomNavigationBarItem(
                            icon: Icon(Icons.history),
                            label: 'Later',
                          ),
                          BottomNavigationBarItem(
                            icon: Icon(Icons.person),
                            label: 'Mine',
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      );
      final label = find.text('Later');
      await tester.tap(label);
      await tester.pump(kDoubleTapMinTime);
      await tester.tap(label);
      await tester.pumpAndSettle();
      expect(gestures, [(1, false)]);
      expect(taps, 0);
      await tester.longPress(find.text('Mine'));
      await tester.pumpAndSettle();
      expect(gestures, [(1, false), (2, true)]);
      expect(taps, 0);
      await tester.tap(find.text('Home'));
      await tester.pump(kDoubleTapTimeout);
      await tester.pumpAndSettle();
      expect(taps, 1);
    });
  }
}
