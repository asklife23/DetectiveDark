/// The migrations of the save format, one function per step. They are
/// listed, in order, in `saveMigrations` (`save_migrator.dart`).
///
/// Each one gets the decoded JSON of its version and returns the JSON of
/// the next. They work on plain maps and never change: a save written by
/// any released build must stay readable.
library;

/// Version 2 (Phase 5.1) adds the puzzle state: which puzzles are solved
/// and the half-finished settings of the others. An older save has solved
/// none.
Map<String, dynamic> v1ToV2(Map<String, dynamic> json) => {
  ...json,
  'solvedPuzzles': <String>[],
  'puzzleStates': <String, dynamic>{},
};
