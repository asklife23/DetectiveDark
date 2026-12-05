import 'package:detective_dark/features/puzzles/domain/entities/keypad_puzzle.dart';
import 'package:detective_dark/features/puzzles/domain/entities/puzzle_definition.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/effect.dart';
import 'package:detective_dark/features/scene_engine/domain/services/content_checks.dart';
import 'package:detective_dark/features/scene_engine/domain/services/content_issue.dart';

/// Checks the puzzles of a case. Pure Dart.
///
/// The scene side (`openPuzzle` effects, `puzzleSolved` conditions) is
/// checked by the scene engine's validator, which only gets the puzzle IDs
/// as plain data. Both write into the same [ContentChecks]. Run this one
/// **after** the scene validator (it needs to know which puzzles are
/// opened) and call `checks.flagIssues()` after all validators.
class PuzzleValidator {
  const PuzzleValidator();

  /// Effects allowed in `onSolved`.
  static const _solvedEffects = 'say, setFlag, addNote, addNoteEntry, giveItem';

  /// The plain data the scene validator needs.
  static Set<String> ids(Map<String, PuzzleDefinition> puzzles) =>
      puzzles.keys.toSet();

  /// [reservedBottomStrip] is the strip of the message bar (see the scene
  /// validator): no tap area may reach into it. Returns the issues of this
  /// call; they are also added to [checks].
  ///
  /// [typeChecks] adds the rules of the puzzle types, which this class does
  /// not know.
  List<ContentIssue> validate({
    required Map<String, PuzzleDefinition> puzzles,
    required ContentChecks checks,
    required KnownStyleNames styles,
    double reservedBottomStrip = 0,
    void Function(ContentChecks checks, String where, PuzzleDefinition puzzle)?
    typeChecks,
  }) {
    final before = checks.issues.length;

    for (final puzzle in puzzles.values) {
      final where = 'puzzle ${puzzle.id}';
      checks.visual(where, puzzle.visual, styles);

      if (puzzle.tapAreas.isEmpty) checks.add(where, 'has nothing to tap');
      puzzle.tapAreas.forEach((name, rect) {
        checks.tapArea(
          '$where / $name',
          rect,
          reservedBottomStrip: reservedBottomStrip,
        );
      });

      checks.restrictedEffects(
        '$where / onSolved',
        puzzle.onSolved,
        allowed: (effect) =>
            effect is Say ||
            effect is SetFlag ||
            effect is AddNote ||
            effect is AddNoteEntry ||
            effect is GiveItem,
        allowedNames: _solvedEffects,
      );
      if (puzzle.wrongSay case final wrongSay?) {
        checks.effect('$where / wrongSay', wrongSay);
      }
      switch (puzzle) {
        case final KeypadPuzzle keypad:
          _keypad(checks, where, keypad, styles, reservedBottomStrip);
      }
      typeChecks?.call(checks, where, puzzle);

      if (!checks.openedPuzzleIds.contains(puzzle.id)) {
        checks.warn(where, 'no openPuzzle effect opens this puzzle');
      }
    }

    return checks.issues.sublist(before);
  }

  /// A keypad (plan 5.2): the code can be typed on its keys, the display
  /// lies where the player can see it and its styles exist.
  static void _keypad(
    ContentChecks checks,
    String where,
    KeypadPuzzle keypad,
    KnownStyleNames styles,
    double reservedBottomStrip,
  ) {
    checks.tapArea(
      '$where / display',
      keypad.displayRect,
      reservedBottomStrip: reservedBottomStrip,
    );
    if (!styles.overlayStyles.contains(keypad.displayStyle)) {
      checks.add(where, 'unknown display style "${keypad.displayStyle}"');
    }
    final labelStyle = keypad.keyLabelStyle;
    if (labelStyle != null && !styles.overlayStyles.contains(labelStyle)) {
      checks.add(where, 'unknown key label style "$labelStyle"');
    }

    final seen = <String>{};
    for (final key in keypad.keys) {
      if (!seen.add(key.value)) {
        checks.add(where, 'two keys have the value "${key.value}"');
      }
      if (key.types && key.value.length != 1) {
        checks.add(
          where,
          'key "${key.value}" must type one character '
          '(or be "${KeypadPuzzle.clearValue}" / '
          '"${KeypadPuzzle.enterValue}")',
        );
      }
    }

    if (keypad.solution.isEmpty) {
      checks.add(where, 'the solution is empty');
    }
    final typing = keypad.typingValues;
    for (final character in keypad.solution.split('').toSet()) {
      if (!typing.contains(character)) {
        checks.add(
          where,
          'the solution uses "$character", which no key types',
        );
      }
    }
  }
}
