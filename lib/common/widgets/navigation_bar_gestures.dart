import 'package:flutter/widgets.dart';

/// Adds gestures across each complete destination, including its label.
class NavigationBarGestures extends StatefulWidget {
  const NavigationBarGestures({
    super.key,
    required this.count,
    required this.onGesture,
    required this.child,
    this.horizontalPadding = EdgeInsets.zero,
  });

  final int count;
  final void Function(int index, bool forceRefresh) onGesture;
  final Widget child;
  final EdgeInsets horizontalPadding;

  @override
  State<NavigationBarGestures> createState() => _NavigationBarGesturesState();
}

class _NavigationBarGesturesState extends State<NavigationBarGestures> {
  int? _doubleTapIndex;

  int? _indexAt(Offset position) {
    final box = context.findRenderObject()! as RenderBox;
    final width = box.size.width - widget.horizontalPadding.horizontal;
    final x = position.dx - widget.horizontalPadding.left;
    if (width <= 0 || x < 0 || x >= width) return null;
    final index = (x / width * widget.count).floor();
    return Directionality.of(context) == TextDirection.rtl
        ? widget.count - 1 - index
        : index;
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onDoubleTapDown: (details) {
      _doubleTapIndex = _indexAt(details.localPosition);
    },
    onDoubleTapCancel: () => _doubleTapIndex = null,
    onDoubleTap: () {
      if (_doubleTapIndex case final index?) {
        widget.onGesture(index, false);
      }
    },
    onLongPressStart: (details) {
      if (_indexAt(details.localPosition) case final index?) {
        widget.onGesture(index, true);
      }
    },
    child: widget.child,
  );
}
