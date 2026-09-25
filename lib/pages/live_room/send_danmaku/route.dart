import 'package:PiliPlus/pages/common/publish/publish_route.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Allows the live player to keep receiving gestures above the composer.
class LiveDanmakuRoute<T> extends PublishRoute<T> {
  LiveDanmakuRoute({
    required this.playerKey,
    required super.pageBuilder,
    super.transitionDuration,
  }) : super(barrierColor: const Color(0x00000000));

  final GlobalKey playerKey;

  @override
  Widget buildModalBarrier() => _PlayerBarrierHole(
    playerKey: playerKey,
    child: super.buildModalBarrier(),
  );

  void dismissFromPlayer() {
    if (!isCurrent) return;
    final context = subtreeContext;
    if (context != null) FocusScope.of(context).unfocus();
    navigator?.pop();
  }
}

class _PlayerBarrierHole extends SingleChildRenderObjectWidget {
  const _PlayerBarrierHole({required this.playerKey, required super.child});

  final GlobalKey playerKey;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderPlayerBarrierHole(playerKey);

  @override
  void updateRenderObject(BuildContext context, RenderProxyBox renderObject) {
    (renderObject as _RenderPlayerBarrierHole).playerKey = playerKey;
  }
}

class _RenderPlayerBarrierHole extends RenderProxyBox {
  _RenderPlayerBarrierHole(this.playerKey);

  GlobalKey playerKey;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final player = playerKey.currentContext?.findRenderObject();
    if (player is RenderBox && player.attached && player.hasSize) {
      final playerPosition = player.globalToLocal(localToGlobal(position));
      if ((Offset.zero & player.size).contains(playerPosition)) return false;
    }
    return super.hitTest(result, position: position);
  }
}
