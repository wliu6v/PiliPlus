import 'package:PiliPlus/plugin/pl_player/models/play_repeat.dart';
import 'package:PiliPlus/plugin/pl_player/models/playback_mode_controller.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';

class PlaybackModeButton extends StatelessWidget {
  const PlaybackModeButton({
    super.key,
    required this.controller,
    required this.onChanged,
    this.width = 40,
    this.height = 34,
    this.style,
  });

  final PlaybackModeController controller;
  final ValueChanged<PlayRepeat> onChanged;
  final double width;
  final double height;
  final ButtonStyle? style;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: controller,
    builder: (context, mode, _) => SizedBox(
      width: width,
      height: height,
      child: IconButton(
        style: style,
        padding: EdgeInsets.zero,
        tooltip: '${controller.label}，点击切换连播模式',
        onPressed: () {
          controller.cycle();
          onChanged(controller.value);
        },
        icon: Icon(
          switch (mode) {
            PlayRepeat.pause => MdiIcons.pauseCircleOutline,
            PlayRepeat.autoPlayRelated => MdiIcons.playCircleOutline,
            PlayRepeat.autoPlayQueue => MdiIcons.skipNextCircleOutline,
            PlayRepeat.singleCycle => MdiIcons.repeatOnce,
            PlayRepeat.listCycle => MdiIcons.repeat,
            _ => MdiIcons.playlistPlay,
          },
          size: 20,
          color: Colors.white,
        ),
      ),
    ),
  );
}
