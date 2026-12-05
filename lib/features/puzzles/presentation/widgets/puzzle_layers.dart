import 'package:detective_dark/features/puzzles/domain/entities/keypad_puzzle.dart';
import 'package:detective_dark/features/puzzles/domain/entities/puzzle_definition.dart';
import 'package:detective_dark/features/puzzles/presentation/widgets/keypad_layers.dart';
import 'package:flutter/widgets.dart';

/// What a puzzle draws **on** its picture, under the noir filter: typed
/// digits, the pieces that can be turned. The `app/` layer hands it to the
/// scene engine's picture widget (ADR 0020).
class PuzzleDrawLayer extends StatelessWidget {
  const PuzzleDrawLayer({required this.puzzle, super.key});

  final PuzzleDefinition puzzle;

  @override
  Widget build(BuildContext context) => switch (puzzle) {
    final KeypadPuzzle keypad => KeypadDrawLayer(puzzle: keypad),
    _ => const SizedBox.expand(),
  };
}

/// The places of a puzzle the player can tap, above the noir filter.
class PuzzleTapLayer extends StatelessWidget {
  const PuzzleTapLayer({required this.puzzle, super.key});

  final PuzzleDefinition puzzle;

  @override
  Widget build(BuildContext context) => switch (puzzle) {
    final KeypadPuzzle keypad => KeypadTapLayer(puzzle: keypad),
    _ => const SizedBox.expand(),
  };
}
