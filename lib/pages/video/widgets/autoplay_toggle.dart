import 'package:PiliPlus/plugin/pl_player/models/playback_mode_controller.dart';
import 'package:material_ui/material_ui.dart';

class AutoplayToggle extends StatelessWidget {
  const AutoplayToggle({
    super.key,
    required this.controller,
    this.fullscreen = false,
  });

  final PlaybackModeController controller;
  final bool fullscreen;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: controller,
    builder: (context, _, _) {
      final enabled = controller.autoplayNext;
      final tooltip =
          '自动连播已${enabled ? '开启' : '关闭'}，点击${enabled ? '关闭' : '开启'}';
      if (fullscreen) {
        return Semantics(
          toggled: enabled,
          child: SizedBox(
            width: 40,
            height: 34,
            child: IconButton(
              padding: EdgeInsets.zero,
              tooltip: tooltip,
              onPressed: () => controller.setAutoplayNext(!enabled),
              icon: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      enabled ? Icons.toggle_on : Icons.toggle_off_outlined,
                      size: 18,
                      color: Colors.white,
                    ),
                    const Text(
                      '连播',
                      style: TextStyle(fontSize: 9, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }
      return MergeSemantics(
        child: Tooltip(
          message: tooltip,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('自动连播', style: TextStyle(fontSize: 12)),
              Switch(
                value: enabled,
                onChanged: controller.setAutoplayNext,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ],
          ),
        ),
      );
    },
  );
}
