import 'package:detective_dark/core/error/result.dart';
import 'package:detective_dark/features/progress/domain/repositories/progress_repository.dart';
import 'package:detective_dark/features/puzzles/domain/entities/keypad_puzzle.dart';
import 'package:detective_dark/features/puzzles/domain/entities/puzzle_definition.dart';
import 'package:detective_dark/features/puzzles/domain/repositories/puzzle_catalog_repository.dart';
import 'package:detective_dark/features/puzzles/domain/usecases/report_wrong_attempt.dart';
import 'package:detective_dark/features/puzzles/domain/usecases/save_puzzle_state.dart';
import 'package:detective_dark/features/puzzles/domain/usecases/solve_puzzle.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/trigger_definition.dart';
import 'package:detective_dark/features/scene_engine/domain/repositories/scene_content_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// What the puzzle view shows.
class PuzzleState extends Equatable {
  const PuzzleState({
    this.puzzle,
    this.typed = '',
    this.rejected = '',
    this.wrongAttempts = 0,
  });

  /// The puzzle that is open; null while the view is closed.
  final PuzzleDefinition? puzzle;

  /// Keypad: the code on the display. Never saved; gone when the view
  /// closes.
  final String typed;

  /// Keypad: the last code that was tried and did not open the lock. The
  /// display shows it for a moment after [wrongAttempts] goes up.
  final String rejected;

  /// How many wrong attempts were made since the view opened.
  final int wrongAttempts;

  bool get isOpen => puzzle != null;

  PuzzleState copyWith({String? typed, String? rejected, int? wrongAttempts}) =>
      PuzzleState(
        puzzle: puzzle,
        typed: typed ?? this.typed,
        rejected: rejected ?? this.rejected,
        wrongAttempts: wrongAttempts ?? this.wrongAttempts,
      );

  @override
  List<Object?> get props => [puzzle, typed, rejected, wrongAttempts];
}

/// Runs an open puzzle.
///
/// It owns no game state: "solved" and half-finished settings live in the
/// progress and change through the use cases (and with them through the
/// effect pipeline). What it adds is interface state: which puzzle is on
/// screen and what the player has entered so far.
class PuzzleCubit extends Cubit<PuzzleState> {
  PuzzleCubit({
    required this._catalogRepository,
    required this._contentRepository,
    required this._progressRepository,
    required this._solvePuzzle,
    required this._savePuzzleState,
    required this._reportWrongAttempt,
    required this._caseId,
  }) : super(const PuzzleState());

  final PuzzleCatalogRepository _catalogRepository;
  final SceneContentRepository _contentRepository;
  final ProgressRepository _progressRepository;
  final SolvePuzzle _solvePuzzle;
  final SavePuzzleState _savePuzzleState;
  final ReportWrongAttempt _reportWrongAttempt;
  final String _caseId;

  Map<String, PuzzleDefinition> _puzzles = const {};
  List<TriggerDefinition> _triggers = const [];

  /// Guards against a second tap while a use case is saving.
  bool _isBusy = false;

  /// Loads the puzzle catalog and the triggers of the case.
  Future<void> load() async {
    switch (await _catalogRepository.loadPuzzles(_caseId)) {
      case Success(:final value):
        _puzzles = value;
      case Failed(:final failure):
        addError(failure);
    }
    switch (await _contentRepository.loadCase(_caseId)) {
      case Success(:final value):
        _triggers = value.triggers;
      case Failed(:final failure):
        addError(failure);
    }
  }

  /// Shows the puzzle [puzzleId]. Nothing is saved: an open puzzle is
  /// interface state. An unknown or already solved puzzle stays closed.
  void open(String puzzleId) {
    final puzzle = _puzzles[puzzleId];
    final progress = _progressRepository.current;
    if (puzzle == null || progress == null || progress.hasSolved(puzzleId)) {
      return;
    }
    emit(PuzzleState(puzzle: puzzle));
  }

  /// The stored half-finished setting of the open puzzle, if it has one.
  List<int>? get storedValues {
    final puzzle = state.puzzle;
    return puzzle == null
        ? null
        : _progressRepository.current?.puzzleState(puzzle.id);
  }

  /// The player found the solution: the puzzle is marked as solved, its
  /// `onSolved` effects run and the view closes.
  Future<void> solve() async {
    final puzzle = state.puzzle;
    final progress = _progressRepository.current;
    if (puzzle == null || progress == null || _isBusy) return;

    _isBusy = true;
    final result = await _solvePuzzle(
      puzzle: puzzle,
      progress: progress,
      triggers: _triggers,
    );
    _isBusy = false;
    if (isClosed) return;

    switch (result) {
      case Failed(:final failure):
        addError(failure);
      case Success():
        if (state.puzzle == puzzle) emit(const PuzzleState());
    }
  }

  /// A wrong attempt: the detective may comment; nothing else happens.
  Future<void> wrongAttempt() async {
    final puzzle = state.puzzle;
    final progress = _progressRepository.current;
    if (puzzle == null || progress == null || _isBusy) return;

    _isBusy = true;
    final result = await _reportWrongAttempt(
      puzzle: puzzle,
      progress: progress,
      triggers: _triggers,
    );
    _isBusy = false;
    if (result case Failed(:final failure)) {
      if (!isClosed) addError(failure);
    }
  }

  /// A key of the open keypad was pressed (plan 5.2). Typing only changes
  /// the display; a full code (or enter) is tried: the right one solves
  /// the puzzle, a wrong one empties the display and lets the detective
  /// comment. Presses while a try is being saved are ignored.
  Future<void> pressKey(String value) async {
    final puzzle = state.puzzle;
    if (puzzle is! KeypadPuzzle || _isBusy) return;

    switch (puzzle.press(state.typed, value)) {
      case KeypadUnchanged():
        return;
      case KeypadTyped(:final typed):
        emit(state.copyWith(typed: typed));
      case KeypadAttempt(:final code):
        emit(state.copyWith(typed: code));
        if (puzzle.accepts(code)) {
          await solve();
        } else {
          emit(
            state.copyWith(
              typed: '',
              rejected: code,
              wrongAttempts: state.wrongAttempts + 1,
            ),
          );
          await wrongAttempt();
        }
    }
  }

  /// Stores the half-finished setting of the open puzzle.
  Future<void> saveValues(List<int> values) async {
    final puzzle = state.puzzle;
    final progress = _progressRepository.current;
    if (puzzle == null || progress == null) return;

    final result = await _savePuzzleState(
      puzzle: puzzle,
      values: values,
      progress: progress,
      triggers: _triggers,
    );
    if (result case Failed(:final failure)) {
      if (!isClosed) addError(failure);
    }
  }

  /// Closes the view. What was typed but not confirmed is forgotten.
  void leave() {
    if (!state.isOpen) return;
    emit(const PuzzleState());
  }
}
