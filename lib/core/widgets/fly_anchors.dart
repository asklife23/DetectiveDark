import 'package:flutter/widgets.dart';

/// Remembers where things are on screen, by name, so an animation can fly
/// from one feature to another (a hotspot in the scene → a slot in the item
/// panel) without those features knowing each other.
///
/// A widget wraps itself in a [FlyAnchor]; the `app/` layer asks the
/// registry for the rectangle when it starts a flight.
///
/// Two anchors may carry the same name for a moment: while the item panel
/// cross-fades from its old list to its new one, an item that stays has a
/// slot in both. The anchor that registered last (the new list) wins.
class FlyAnchors {
  final _anchors = <String, List<_FlyAnchorState>>{};

  /// Names used across features.
  static String hotspot(String hotspotId) => 'hotspot:$hotspotId';
  static String item(String itemId) => 'item:$itemId';
  static const itemPanel = 'item-panel';
  static const notebookButton = 'notebook-button';

  void _register(String id, _FlyAnchorState anchor) =>
      (_anchors[id] ??= []).add(anchor);

  void _unregister(String id, _FlyAnchorState anchor) {
    final anchors = _anchors[id];
    if (anchors == null) return;
    anchors.remove(anchor);
    if (anchors.isEmpty) _anchors.remove(id);
  }

  /// Where the widget registered as [id] is right now, in global
  /// coordinates; null when it is not on screen.
  Rect? rectOf(String id) {
    for (final anchor in (_anchors[id] ?? const []).reversed) {
      final box = anchor.mounted ? anchor.context.findRenderObject() : null;
      if (box is RenderBox && box.attached && box.hasSize) {
        return box.localToGlobal(Offset.zero) & box.size;
      }
    }
    return null;
  }
}

/// Provides one [FlyAnchors] registry to the widgets below it.
class FlyAnchorScope extends InheritedWidget {
  const FlyAnchorScope({
    required this.anchors,
    required super.child,
    super.key,
  });

  final FlyAnchors anchors;

  static FlyAnchors? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FlyAnchorScope>()?.anchors;

  @override
  bool updateShouldNotify(FlyAnchorScope oldWidget) =>
      oldWidget.anchors != anchors;
}

/// Marks [child] as the place called [id]. Without a [FlyAnchorScope] above
/// it, it does nothing.
class FlyAnchor extends StatefulWidget {
  const FlyAnchor({required this.id, required this.child, super.key});

  final String id;
  final Widget child;

  @override
  State<FlyAnchor> createState() => _FlyAnchorState();
}

class _FlyAnchorState extends State<FlyAnchor> {
  FlyAnchors? _anchors;
  String? _id;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _registerAs(FlyAnchorScope.maybeOf(context), widget.id);
  }

  @override
  void didUpdateWidget(FlyAnchor oldWidget) {
    super.didUpdateWidget(oldWidget);
    _registerAs(_anchors, widget.id);
  }

  void _registerAs(FlyAnchors? anchors, String id) {
    if (anchors == _anchors && id == _id) return;
    if (_id case final oldId?) _anchors?._unregister(oldId, this);
    _anchors = anchors?.._register(id, this);
    _id = anchors == null ? null : id;
  }

  @override
  void dispose() {
    if (_id case final id?) _anchors?._unregister(id, this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
