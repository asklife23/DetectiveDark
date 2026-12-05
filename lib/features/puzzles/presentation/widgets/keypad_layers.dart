import 'dart:async';

import 'package:detective_dark/core/l10n/l10n.dart';
import 'package:detective_dark/core/theme/app_colors.dart';
import 'package:detective_dark/core/theme/app_durations.dart';
import 'package:detective_dark/core/widgets/overlay_text.dart';
import 'package:detective_dark/features/puzzles/domain/entities/keypad_puzzle.dart';
import 'package:detective_dark/features/puzzles/presentation/cubit/puzzle_cubit.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/normalized_rect.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Places [child] on the part of the picture that [rect] covers.
Widget _placed(Size size, NormalizedRect rect, Widget child, {Key? key}) =>
    Positioned(
      key: key,
      left: rect.x * size.width,
      top: rect.y * size.height,
      width: rect.width * size.width,
      height: rect.height * size.height,
      child: child,
    );

/// What a keypad writes on its picture, under the noir filter: the digits
/// on the display and, if the content asks for it, the digit of each key
/// (ADR 0011: numbers are drawn by the game, never baked into the art).
class KeypadDrawLayer extends StatelessWidget {
  const KeypadDrawLayer({required this.puzzle, super.key});

  final KeypadPuzzle puzzle;

  /// A key label keeps this much of the key free on each side, so it
  /// reads as a digit on a key and not as a key-sized digit.
  static const _labelInset = 0.25;

  @override
  Widget build(BuildContext context) {
    final labelStyle = puzzle.keyLabelStyle;
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        return Stack(
          children: [
            if (labelStyle != null)
              for (final key in puzzle.keys)
                if (key.types)
                  _placed(
                    size,
                    key.rect,
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: key.rect.width * size.width * _labelInset,
                        vertical: key.rect.height * size.height * _labelInset,
                      ),
                      child: OverlayText(key.value, style: labelStyle),
                    ),
                  ),
            _placed(size, puzzle.displayRect, KeypadDisplay(puzzle: puzzle)),
          ],
        );
      },
    );
  }
}

/// The display of a keypad: the typed digits, with a mark for each digit
/// still missing. After a wrong try it blinks the rejected code once, then
/// goes dark.
class KeypadDisplay extends StatefulWidget {
  const KeypadDisplay({required this.puzzle, super.key});

  final KeypadPuzzle puzzle;

  /// Stands for a digit not typed yet. Keeps the text the same length, so
  /// it does not grow as the player types.
  static const emptySlot = '–';

  /// The display text for [code].
  static String padded(String code, int length) =>
      code.padRight(length, emptySlot);

  @override
  State<KeypadDisplay> createState() => _KeypadDisplayState();
}

class _KeypadDisplayState extends State<KeypadDisplay>
    with SingleTickerProviderStateMixin {
  static const _blinks = 3;
  static const _dimmed = 0.2;

  late final _blink = AnimationController(
    vsync: this,
    duration: AppDurations.keypadRejectBlink,
  );

  @override
  void dispose() {
    _blink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final length = widget.puzzle.solution.length;
    return BlocConsumer<PuzzleCubit, PuzzleState>(
      listenWhen: (previous, current) =>
          current.wrongAttempts > previous.wrongAttempts,
      listener: (_, _) => unawaited(_blink.forward(from: 0)),
      buildWhen: (previous, current) =>
          previous.typed != current.typed ||
          previous.rejected != current.rejected,
      builder: (context, state) => Semantics(
        liveRegion: true,
        label: context.l10n.keypadDisplay(state.typed),
        excludeSemantics: true,
        child: AnimatedBuilder(
          animation: _blink,
          builder: (context, _) {
            // A new digit ends the blinking at once.
            final blinking = _blink.isAnimating && state.typed.isEmpty;
            final phase = (_blink.value * _blinks * 2).floor();
            return Opacity(
              opacity: blinking && phase.isOdd ? _dimmed : 1,
              child: OverlayText(
                KeypadDisplay.padded(
                  blinking ? state.rejected : state.typed,
                  length,
                ),
                style: widget.puzzle.displayStyle,
              ),
            );
          },
        ),
      ),
    );
  }
}

/// The keys of a keypad as tap areas, above the noir filter. The keys
/// themselves are painted in the picture; a press only lights up briefly.
class KeypadTapLayer extends StatelessWidget {
  const KeypadTapLayer({required this.puzzle, super.key});

  final KeypadPuzzle puzzle;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<PuzzleCubit>();
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        return Stack(
          children: [
            for (final key in puzzle.keys)
              _placed(
                size,
                key.rect,
                key: ValueKey(key.value),
                _KeyArea(
                  label: switch (key.value) {
                    KeypadPuzzle.clearValue => l10n.keypadClear,
                    KeypadPuzzle.enterValue => l10n.keypadEnter,
                    final value => value,
                  },
                  onTap: () => unawaited(cubit.pressKey(key.value)),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _KeyArea extends StatefulWidget {
  const _KeyArea({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  State<_KeyArea> createState() => _KeyAreaState();
}

class _KeyAreaState extends State<_KeyArea>
    with SingleTickerProviderStateMixin {
  late final _flash = AnimationController(
    vsync: this,
    duration: AppDurations.keypadPress,
  );

  @override
  void dispose() {
    _flash.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => unawaited(_flash.forward(from: 0)),
        onTap: widget.onTap,
        child: CustomPaint(painter: _FlashPainter(_flash)),
      ),
    );
  }
}

/// A soft warm light over a pressed key that fades out.
class _FlashPainter extends CustomPainter {
  _FlashPainter(this._flash) : super(repaint: _flash);

  final Animation<double> _flash;

  static const _maxOpacity = 0.45;

  @override
  void paint(Canvas canvas, Size size) {
    final strength = 1 - _flash.value;
    if (_flash.isDismissed || strength <= 0) return;
    final area = Offset.zero & size;
    canvas.drawRect(
      area,
      Paint()
        ..shader = RadialGradient(
          colors: [
            AppColors.accent.withValues(alpha: _maxOpacity * strength),
            AppColors.accent.withValues(alpha: 0),
          ],
        ).createShader(area),
    );
  }

  @override
  bool shouldRepaint(_FlashPainter oldDelegate) => oldDelegate._flash != _flash;
}
