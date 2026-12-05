import 'package:detective_dark/core/placeholders/placeholder_brush.dart';
import 'package:flutter/rendering.dart';

/// The strongbox in the villa hall up close: a steel door with a keypad,
/// for the keypad puzzle (plan 5.2).
///
/// The geometry matches `hall_strongbox` in `puzzles.json`: a 4 × 3 grid of
/// keys starting at ([_keysX], [_keysY]), the display window and a small
/// brass plate above it. The digits are not painted: the game draws them
/// (ADR 0011).
class StrongboxCloseupPainter extends CustomPainter {
  const StrongboxCloseupPainter();

  static const _keysX = 0.36;
  static const _keysY = 0.30;
  static const _keysWidth = 0.28;
  static const _keysHeight = 0.52;
  static const _rows = 4;
  static const _columns = 3;
  static const _clearIndex = 9;
  static const _enterIndex = 11;

  /// The free border around each key cap, as a fraction of its cell.
  static const _keyInset = 0.12;

  @override
  void paint(Canvas canvas, Size size) {
    final brush = PlaceholderBrush(canvas, size);
    brush.gradient(brush.rect(0, 0, 1, 1), const [
      PlaceholderPalette.black,
      PlaceholderPalette.stoneDark,
    ]);
    _door(brush);
    _plateAndDisplay(brush);
    _keys(brush);
    _handle(brush);
  }

  void _door(PlaceholderBrush brush) {
    brush
      ..fillRounded(
        brush.rect(0.22, 0.02, 0.56, 0.96),
        PlaceholderPalette.stoneDark,
        0.02,
      )
      ..outline(
        brush.rect(0.24, 0.05, 0.52, 0.90),
        PlaceholderPalette.stone,
        0.006,
      )
      // Two heavy hinges on the left.
      ..fill(brush.rect(0.205, 0.14, 0.03, 0.12), PlaceholderPalette.roof)
      ..fill(brush.rect(0.205, 0.74, 0.03, 0.12), PlaceholderPalette.roof)
      ..glow(
        brush.point(0.42, 0.28),
        0.55,
        PlaceholderPalette.lampGlow.withValues(alpha: 0.10),
      );
    // Rivets in the corners of the door.
    for (final (x, y) in const [
      (0.26, 0.08),
      (0.74, 0.08),
      (0.26, 0.92),
      (0.74, 0.92),
    ]) {
      brush.circle(brush.point(x, y), 0.008, PlaceholderPalette.stoneLight);
    }
  }

  void _plateAndDisplay(PlaceholderBrush brush) {
    final plate = brush.rect(0.40, 0.075, 0.20, 0.05);
    final display = brush.rect(0.38, 0.16, 0.24, 0.10);
    brush
      ..fillRounded(plate, PlaceholderPalette.brass, 0.006)
      ..outline(plate, PlaceholderPalette.brassDark, 0.004)
      ..fillRounded(
        display.inflate(brush.unit(0.012)),
        PlaceholderPalette.roof,
        0.01,
      )
      ..fillRounded(display, PlaceholderPalette.black, 0.006)
      ..outline(display, PlaceholderPalette.brassDark, 0.004)
      // The keypad sits in a recessed panel.
      ..fillRounded(
        brush
            .rect(_keysX, _keysY, _keysWidth, _keysHeight)
            .inflate(brush.unit(0.02)),
        PlaceholderPalette.roof,
        0.012,
      );
  }

  void _keys(PlaceholderBrush brush) {
    const cellWidth = _keysWidth / _columns;
    const cellHeight = _keysHeight / _rows;
    for (var index = 0; index < _rows * _columns; index++) {
      final cell = brush.rect(
        _keysX + (index % _columns) * cellWidth,
        _keysY + (index ~/ _columns) * cellHeight,
        cellWidth,
        cellHeight,
      );
      final cap = cell.deflate(cell.shortestSide * _keyInset);
      brush.fillRounded(cap, switch (index) {
        _clearIndex => PlaceholderPalette.keyClear,
        _enterIndex => PlaceholderPalette.keyEnter,
        _ => PlaceholderPalette.stone,
      }, 0.008);
      brush.canvas.drawLine(
        cap.bottomLeft.translate(cap.width * 0.08, -1),
        cap.bottomRight.translate(-cap.width * 0.08, -1),
        Paint()
          ..color = PlaceholderPalette.stoneDark
          ..strokeWidth = brush.unit(0.004),
      );
      if (index == _clearIndex) _cross(brush, cap);
      if (index == _enterIndex) _returnArrow(brush, cap);
    }
  }

  /// "Clear": an X, a sign rather than a word.
  void _cross(PlaceholderBrush brush, Rect cap) {
    final area = cap.deflate(cap.shortestSide * 0.3);
    brush
      ..line(area.topLeft, area.bottomRight, PlaceholderPalette.paper, 0.006)
      ..line(area.topRight, area.bottomLeft, PlaceholderPalette.paper, 0.006);
  }

  /// "Enter": the bent arrow of a typewriter's return key.
  void _returnArrow(PlaceholderBrush brush, Rect cap) {
    final area = cap.deflate(cap.shortestSide * 0.3);
    final corner = Offset(area.right, area.center.dy + area.height * 0.15);
    final tip = Offset(area.left, corner.dy);
    final head = area.height * 0.25;
    brush
      ..line(
        Offset(area.right, area.top),
        corner,
        PlaceholderPalette.paper,
        0.006,
      )
      ..line(corner, tip, PlaceholderPalette.paper, 0.006)
      ..line(tip, tip.translate(head, -head), PlaceholderPalette.paper, 0.006)
      ..line(tip, tip.translate(head, head), PlaceholderPalette.paper, 0.006);
  }

  void _handle(PlaceholderBrush brush) {
    final center = brush.point(0.705, 0.56);
    brush
      ..circle(center, 0.075, PlaceholderPalette.roof)
      ..circle(center, 0.06, PlaceholderPalette.stone)
      ..circle(center, 0.02, PlaceholderPalette.stoneLight);
    for (final (dx, dy) in const [(1.0, 0.0), (0.0, 1.0), (-1.0, 0.0)]) {
      brush.line(
        center,
        center.translate(brush.unit(0.06) * dx, brush.unit(0.06) * dy),
        PlaceholderPalette.stoneLight,
        0.01,
      );
    }
  }

  @override
  bool shouldRepaint(StrongboxCloseupPainter oldDelegate) => false;
}

/// The strongbox as an object standing in the hall: it fills its box and
/// leaves the rest transparent.
class StrongboxSpritePainter extends CustomPainter {
  const StrongboxSpritePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final brush = PlaceholderBrush(canvas, size);
    brush
      // Body and its two short feet.
      ..fill(brush.rect(0.10, 0.90, 0.14, 0.10), PlaceholderPalette.roof)
      ..fill(brush.rect(0.76, 0.90, 0.14, 0.10), PlaceholderPalette.roof)
      ..fillRounded(
        brush.rect(0.02, 0.02, 0.96, 0.90),
        PlaceholderPalette.stoneDark,
        0.03,
      )
      ..outline(
        brush.rect(0.10, 0.10, 0.80, 0.74),
        PlaceholderPalette.stone,
        0.012,
      )
      // A tiny keypad and the handle.
      ..fill(brush.rect(0.22, 0.26, 0.26, 0.40), PlaceholderPalette.roof)
      ..circle(brush.point(0.70, 0.47), 0.10, PlaceholderPalette.stone)
      ..circle(brush.point(0.70, 0.47), 0.035, PlaceholderPalette.stoneLight);
    for (var row = 0; row < 4; row++) {
      for (var column = 0; column < 3; column++) {
        brush.fill(
          brush.rect(0.25 + column * 0.075, 0.29 + row * 0.09, 0.05, 0.06),
          PlaceholderPalette.stone,
        );
      }
    }
  }

  @override
  bool shouldRepaint(StrongboxSpritePainter oldDelegate) => false;
}

/// An inventory icon: one half of a torn photograph. A figure in a light
/// coat on the left; the torn edge runs down the right.
class PhotoHalfPainter extends CustomPainter {
  const PhotoHalfPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final brush = PlaceholderBrush(canvas, size);
    brush.glow(
      brush.point(0.5, 0.5),
      0.55,
      PlaceholderPalette.lampGlow.withValues(alpha: 0.14),
    );
    // The white border of the print with a jagged, torn right edge.
    const torn = [
      (0.62, 0.18),
      (0.58, 0.30),
      (0.64, 0.42),
      (0.57, 0.55),
      (0.63, 0.68),
      (0.58, 0.82),
    ];
    brush
      ..polygon([
        brush.point(0.20, 0.18),
        for (final (x, y) in torn) brush.point(x, y),
        brush.point(0.20, 0.82),
      ], PlaceholderPalette.paper)
      ..polygon([
        brush.point(0.25, 0.24),
        for (final (x, y) in torn) brush.point(x - 0.05, y.clamp(0.24, 0.76)),
        brush.point(0.25, 0.76),
      ], PlaceholderPalette.paperShade)
      // A figure in a light coat.
      ..circle(brush.point(0.38, 0.36), 0.055, PlaceholderPalette.woodDark)
      ..polygon([
        brush.point(0.31, 0.76),
        brush.point(0.34, 0.44),
        brush.point(0.42, 0.44),
        brush.point(0.46, 0.76),
      ], PlaceholderPalette.paper);
  }

  @override
  bool shouldRepaint(PhotoHalfPainter oldDelegate) => false;
}
