import 'package:material_ui/material_ui.dart';

/// Adds gestures across each complete destination, including its label.
class NavigationBarGestures extends StatefulWidget {
  const NavigationBarGestures({
    super.key,
    required this.count,
    required this.onGesture,
    required this.child,
    this.horizontalPadding = EdgeInsets.zero,
    this.destinationKeys,
  });

  final int count;
  final void Function(int index, bool forceRefresh) onGesture;
  final Widget child;
  final EdgeInsets horizontalPadding;

  /// Icon anchors for irregularly spaced sidebar destinations.
  final List<GlobalKey>? destinationKeys;

  @override
  State<NavigationBarGestures> createState() => _NavigationBarGesturesState();
}

class _NavigationBarGesturesState extends State<NavigationBarGestures> {
  int? _doubleTapIndex;

  int? _indexAt(Offset position) {
    final box = context.findRenderObject()! as RenderBox;
    if (widget.destinationKeys case final keys?) {
      final globalPosition = box.localToGlobal(position);
      for (var index = 0; index < keys.length; index++) {
        // Resolve the native tile, including padding and labels, after layout.
        RenderBox? tile;
        keys[index].currentContext?.visitAncestorElements((element) {
          if (element.widget is InkResponse) {
            final renderObject = element.findRenderObject();
            if (renderObject is RenderBox) tile = renderObject;
            return false;
          }
          return true;
        });
        if (tile case final target? when target.attached && target.hasSize) {
          if ((Offset.zero & target.size).contains(
            target.globalToLocal(globalPosition),
          )) {
            return index;
          }
        }
      }
      return null;
    }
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
