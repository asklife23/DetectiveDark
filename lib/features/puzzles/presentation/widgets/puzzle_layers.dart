import 'package:detective_dark/features/puzzles/domain/entities/puzzle_definition.dart';
import 'package:flutter/widgets.dart';

/// What a puzzle draws **on** its picture, under the noir filter: typed
/// digits, the pieces that can be turned. The `app/` layer hands it to the
/// scene engine's picture widget (ADR 0020).
class PuzzleDrawLayer extends StatelessWidget {
  const PuzzleDrawLayer({required this.puzzle, super.key});

  final PuzzleDefinition puzzle;

  @override
  Widget build(BuildContext context) {
    // Each puzzle type adds its drawing here.
    return const SizedBox.expand();
  }
}

/// The places of a puzzle the player can tap, above the noir filter.
class PuzzleTapLayer extends StatelessWidget {
  const PuzzleTapLayer({required this.puzzle, super.key});

  final PuzzleDefinition puzzle;

  @override
  Widget build(BuildContext context) {
    // Each puzzle type adds its tap areas here.
    return const SizedBox.expand();
  }
}
