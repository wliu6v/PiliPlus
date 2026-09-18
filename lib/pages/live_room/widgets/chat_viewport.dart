import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Keeps the chat viewport above the live composer without moving the player.
class LiveChatViewport extends StatelessWidget {
  const LiveChatViewport({
    super.key,
    required this.composerHeight,
    required this.chat,
    required this.input,
  });

  final double composerHeight;
  final Widget chat;
  final Widget input;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: chat),
        if (composerHeight > 0)
          SizedBox(height: math.min(composerHeight, constraints.maxHeight))
        else
          input,
      ],
    ),
  );
}

/// Preserves live following when the composer changes the viewport height.
class LiveChatScrollPhysics extends ScrollPhysics {
  const LiveChatScrollPhysics({required this.followLatest, super.parent});

  final bool Function() followLatest;

  @override
  LiveChatScrollPhysics applyTo(ScrollPhysics? ancestor) =>
      LiveChatScrollPhysics(
        followLatest: followLatest,
        parent: buildParent(ancestor),
      );

  @override
  double adjustPositionForNewDimensions({
    required ScrollMetrics oldPosition,
    required ScrollMetrics newPosition,
    required bool isScrolling,
    required double velocity,
  }) {
    if (oldPosition.viewportDimension != newPosition.viewportDimension &&
        followLatest()) {
      return newPosition.maxScrollExtent;
    }
    return super.adjustPositionForNewDimensions(
      oldPosition: oldPosition,
      newPosition: newPosition,
      isScrolling: isScrolling,
      velocity: velocity,
    );
  }
}
