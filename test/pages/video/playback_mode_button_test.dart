import 'package:PiliPlus/pages/video/widgets/playback_mode_button.dart';
import 'package:PiliPlus/plugin/pl_player/models/play_repeat.dart';
import 'package:PiliPlus/plugin/pl_player/models/playback_mode_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('one icon cycles modes with feedback and no switch or label', (
    tester,
  ) async {
    final mode = PlaybackModeController(PlayRepeat.pause, onChanged: (_) {});
    addTearDown(mode.dispose);
    final feedback = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlaybackModeButton(
            controller: mode,
            onChanged: (_) => feedback.add(mode.label),
          ),
        ),
      ),
    );
    final icons = <IconData?>{};
    for (var i = 0; i < 3; i++) {
      expect(find.byType(Switch), findsNothing);
      expect(find.byType(Text), findsNothing);
      icons.add(tester.widget<Icon>(find.byType(Icon)).icon);
      await tester.tap(find.byType(IconButton));
      await tester.pumpAndSettle();
    }
    expect(icons.length, 3);
    expect(feedback, ['完整自动连播', '不连播推荐视频', '播完暂停']);
    expect(mode.value, PlayRepeat.pause);
    mode.value = PlayRepeat.listCycle;
    await tester.pumpAndSettle();
    expect(find.byTooltip('列表循环，点击切换连播模式'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
