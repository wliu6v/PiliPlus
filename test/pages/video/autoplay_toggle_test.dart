import 'package:PiliPlus/pages/video/widgets/autoplay_toggle.dart';
import 'package:PiliPlus/plugin/pl_player/models/play_repeat.dart';
import 'package:PiliPlus/plugin/pl_player/models/playback_mode_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('fullscreen and list switches share the active playback order', (
    tester,
  ) async {
    final writes = <PlayRepeat>[];
    final mode = PlaybackModeController(
      PlayRepeat.pause,
      onChanged: writes.add,
    );
    addTearDown(mode.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              AutoplayToggle(controller: mode, fullscreen: true),
              AutoplayToggle(controller: mode),
              AutoplayToggle(controller: mode),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.byType(IconButton));
    await tester.pumpAndSettle();
    expect(mode.value, PlayRepeat.autoPlayRelated);
    expect(
      tester.widgetList<Switch>(find.byType(Switch)).every((s) => s.value),
      isTrue,
    );
    await tester.tap(find.byType(Switch).last);
    await tester.pumpAndSettle();
    expect(mode.value, PlayRepeat.pause);
    expect(
      tester.widgetList<Switch>(find.byType(Switch)).every((s) => !s.value),
      isTrue,
    );
    mode.value = PlayRepeat.listOrder;
    await tester.pumpAndSettle();
    expect(
      tester.widgetList<Switch>(find.byType(Switch)).every((s) => s.value),
      isTrue,
    );
    expect(writes, [
      PlayRepeat.autoPlayRelated,
      PlayRepeat.pause,
      PlayRepeat.listOrder,
    ]);
  });

  testWidgets(
    'playlist header fits a narrow viewport and does not open on toggle',
    (tester) async {
      final mode = PlaybackModeController(PlayRepeat.pause, onChanged: (_) {});
      addTearDown(mode.dispose);
      var opened = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 320,
                height: 54,
                child: InkWell(
                  onTap: () => opened = true,
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'A long playlist title',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      AutoplayToggle(controller: mode),
                      const Icon(Icons.keyboard_arrow_up),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(mode.autoplayNext, isTrue);
      expect(opened, isFalse);
      expect(tester.takeException(), isNull);
    },
  );
}
