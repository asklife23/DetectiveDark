import 'dart:math' as math;

import 'package:detective_dark/core/theme/overlay_text_styles.dart';
import 'package:flutter/widgets.dart';

/// One piece of text the game draws on a picture (ADR 0011): a house
/// number, the words on a plaque, the digits on a keypad display.
///
/// The text fills the box it is given: it is laid out at a fixed size and
/// scaled to fit, so content never has to state a font size. Overlays of
/// scenes and what a puzzle writes on its close-up share this widget, so
/// both look the same.
class OverlayText extends StatelessWidget {
  const OverlayText(
    this.text, {
    required this.style,
    this.rotation = 0,
    super.key,
  });

  final String text;

  /// The name of an [OverlayTextStyles] style.
  final String style;

  /// Clockwise, in degrees.
  final double rotation;

  /// The text is laid out at this size and then scaled to fit its box.
  static const _layoutFontSize = 48.0;

  static const double _degreesToRadians = math.pi / 180;

  @override
  Widget build(BuildContext context) {
    final fitted = FittedBox(
      child: Text(
        text,
        maxLines: 1,
        style: OverlayTextStyles.resolve(
          style,
        ).copyWith(fontSize: _layoutFontSize),
      ),
    );
    return rotation == 0
        ? fitted
        : Transform.rotate(angle: rotation * _degreesToRadians, child: fitted);
  }
}
