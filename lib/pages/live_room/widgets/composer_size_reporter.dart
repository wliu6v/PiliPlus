import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Reports the complete composer, including its keyboard or emoji panel.
class LiveComposerSizeReporter extends SingleChildRenderObjectWidget {
  const LiveComposerSizeReporter({
    super.key,
    required this.onHeightChanged,
    required super.child,
  });

  final ValueChanged<double> onHeightChanged;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderLiveComposerSizeReporter(onHeightChanged);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderLiveComposerSizeReporter renderObject,
  ) {
    renderObject.onHeightChanged = onHeightChanged;
  }
}

class RenderLiveComposerSizeReporter extends RenderProxyBox {
  RenderLiveComposerSizeReporter(this.onHeightChanged);

  ValueChanged<double> onHeightChanged;
  double? _lastHeight;

  @override
  void performLayout() {
    super.performLayout();
    if (_lastHeight == size.height) return;
    _lastHeight = size.height;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (attached) onHeightChanged(size.height);
    });
  }
}
