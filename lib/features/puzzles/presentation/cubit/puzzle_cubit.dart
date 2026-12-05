import 'package:detective_dark/core/error/result.dart';
import 'package:detective_dark/features/progress/domain/repositories/progress_repository.dart';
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
  const PuzzleState({this.puzzle});

  /// The puzzle that is open; null while the view is closed.
  final PuzzleDefinition? puzzle;

  bool get isOpen => puzzle != null;

  @override
  List<Object?> get props => [puzzle];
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
