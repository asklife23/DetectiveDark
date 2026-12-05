import 'package:detective_dark/core/placeholders/placeholder_brush.dart';
import 'package:flutter/rendering.dart';

/// The torn edge of a photograph, as (x, y) fractions of the canvas, top
/// to bottom. The left half ends here; the right half begins here.
const _tornEdge = [
  (0.62, 0.18),
  (0.58, 0.30),
  (0.64, 0.42),
  (0.57, 0.55),
  (0.63, 0.68),
  (0.58, 0.82),
];

/// A figure on the photograph: a woman in a light coat, or a man in a dark
/// coat and hat. [x] is the middle of the figure.
void _paintFigure(PlaceholderBrush brush, double x, {required bool dark}) {
  final coat = dark ? PlaceholderPalette.roof : PlaceholderPalette.paper;
  brush
    ..circle(brush.point(x, 0.36), 0.055, PlaceholderPalette.woodDark)
    ..polygon([
      brush.point(x - 0.07, 0.76),
      brush.point(x - 0.04, 0.44),
      brush.point(x + 0.04, 0.44),
      brush.point(x + 0.08, 0.76),
    ], coat);
  if (dark) {
    brush
      ..fill(brush.rect(x - 0.06, 0.295, 0.12, 0.02), PlaceholderPalette.roof)
      ..fill(brush.rect(x - 0.035, 0.25, 0.07, 0.05), PlaceholderPalette.roof);
  }
}

/// The left half of a torn print: the white border, the picture and its
/// figure, with the jagged edge on the right.
void _paintLeftHalf(PlaceholderBrush brush, {required bool darkFigure}) {
  brush
    ..polygon([
      brush.point(0.20, 0.18),
      for (final (x, y) in _tornEdge) brush.point(x, y),
      brush.point(0.20, 0.82),
    ], PlaceholderPalette.paper)
    ..polygon([
      brush.point(0.25, 0.24),
      for (final (x, y) in _tornEdge)
        brush.point(x - 0.05, y.clamp(0.24, 0.76)),
      brush.point(0.25, 0.76),
    ], PlaceholderPalette.paperShade);
  _paintFigure(brush, 0.38, dark: darkFigure);
}

/// An inventory icon: one half of a torn photograph. The left half shows a
/// woman in a light coat; the right half ([isRight]) a man in a dark coat.
class PhotoHalfPainter extends CustomPainter {
  const PhotoHalfPainter({this.isRight = false});

  final bool isRight;

  @override
  void paint(Canvas canvas, Size size) {
    final brush = PlaceholderBrush(canvas, size);
    brush.glow(
      brush.point(0.5, 0.5),
      0.55,
      PlaceholderPalette.lampGlow.withValues(alpha: 0.14),
    );
    if (isRight) {
      // The right half is the left one seen in a mirror, with another
      // figure on it.
      canvas
        ..save()
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    _paintLeftHalf(brush, darkFigure: isRight);
    if (isRight) canvas.restore();
  }

  @override
  bool shouldRepaint(PhotoHalfPainter oldDelegate) =>
      oldDelegate.isRight != isRight;
}

/// An inventory icon: the two halves taped together again.
class RestoredPhotoPainter extends CustomPainter {
  const RestoredPhotoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final brush = PlaceholderBrush(canvas, size);
    brush
      ..glow(
        brush.point(0.5, 0.5),
        0.55,
        PlaceholderPalette.lampGlow.withValues(alpha: 0.14),
      )
      ..fill(brush.rect(0.12, 0.18, 0.76, 0.64), PlaceholderPalette.paper)
      ..fill(brush.rect(0.17, 0.24, 0.66, 0.52), PlaceholderPalette.paperShade);
    _paintFigure(brush, 0.36, dark: false);
    _paintFigure(brush, 0.64, dark: true);
    // The tear down the middle and two strips of tape over it.
    for (var i = 0; i < _tornEdge.length - 1; i++) {
      final (fromX, fromY) = _tornEdge[i];
      final (toX, toY) = _tornEdge[i + 1];
      brush.line(
        brush.point(fromX - 0.10, fromY),
        brush.point(toX - 0.10, toY),
        PlaceholderPalette.paperShade,
        0.008,
      );
    }
    for (final y in const [0.22, 0.70]) {
      brush.fill(
        brush.rect(0.44, y, 0.12, 0.08),
        PlaceholderPalette.paper.withValues(alpha: 0.55),
      );
    }
  }

  @override
  bool shouldRepaint(RestoredPhotoPainter oldDelegate) => false;
}

/// Half a photograph lying face up, as an object in a scene: it fills its
/// box and leaves the rest transparent.
class PhotoHalfSpritePainter extends CustomPainter {
  const PhotoHalfSpritePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final brush = PlaceholderBrush(canvas, size);
    brush
      ..polygon([
        brush.point(0.04, 0.10),
        brush.point(0.88, 0.02),
        brush.point(0.80, 0.30),
        brush.point(0.92, 0.55),
        brush.point(0.84, 0.98),
        brush.point(0.10, 0.92),
      ], PlaceholderPalette.paper)
      ..fill(brush.rect(0.16, 0.22, 0.56, 0.58), PlaceholderPalette.paperShade)
      ..fill(brush.rect(0.40, 0.36, 0.14, 0.40), PlaceholderPalette.roof);
  }

  @override
  bool shouldRepaint(PhotoHalfSpritePainter oldDelegate) => false;
}
