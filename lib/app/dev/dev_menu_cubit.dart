import 'dart:async';

import 'package:detective_dark/app/dev/dev_actions.dart';
import 'package:detective_dark/app/dev/dev_catalog.dart';
import 'package:detective_dark/app/dev/dev_preset.dart';
import 'package:detective_dark/app/dev/dev_preset_source.dart';
import 'package:detective_dark/core/error/failure.dart';
import 'package:detective_dark/core/error/result.dart';
import 'package:detective_dark/features/dialogue/domain/repositories/dialogue_catalog_repository.dart';
import 'package:detective_dark/features/inventory/domain/repositories/item_catalog_repository.dart';
import 'package:detective_dark/features/notebook/domain/repositories/note_catalog_repository.dart';
import 'package:detective_dark/features/progress/domain/entities/game_progress.dart';
import 'package:detective_dark/features/progress/domain/repositories/progress_repository.dart';
import 'package:detective_dark/features/progress/domain/services/save_codec.dart';
import 'package:detective_dark/features/puzzles/domain/entities/puzzle_definition.dart';
import 'package:detective_dark/features/puzzles/domain/repositories/puzzle_catalog_repository.dart';
import 'package:detective_dark/features/puzzles/domain/usecases/solve_puzzle.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/case_content.dart';
import 'package:detective_dark/features/scene_engine/domain/repositories/scene_content_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

enum DevMenuStatus { loading, ready, failed }

class DevMenuState extends Equatable {
  const DevMenuState({
    this.status = DevMenuStatus.loading,
    this.catalog,
    this.presets = const [],
    this.progress,
    this.actionFailed = false,
    this.saveCopied = false,
  });

  final DevMenuStatus status;
  final DevCatalog? catalog;
  final List<DevPreset> presets;

  /// The running game, to mark what the player already has.
  final GameProgress? progress;

  /// The last action could not be carried out (e.g. the save failed).
  final bool actionFailed;

  /// The last action handed out the save text (it is in the clipboard).
  final bool saveCopied;

  DevMenuState copyWith({
    DevMenuStatus? status,
    DevCatalog? catalog,
    List<DevPreset>? presets,
    GameProgress? progress,
    bool? actionFailed,
    bool? saveCopied,
  }) => DevMenuState(
    status: status ?? this.status,
    catalog: catalog ?? this.catalog,
    presets: presets ?? this.presets,
    progress: progress ?? this.progress,
    actionFailed: actionFailed ?? this.actionFailed,
    saveCopied: saveCopied ?? this.saveCopied,
  );

  @override
  List<Object?> get props => [
    status,
    catalog,
    presets,
    progress,
    actionFailed,
    saveCopied,
  ];
}

/// State of the developer menu: what can be chosen and what the player has.
///
/// The actions return whether they worked. After one that moves the player
/// (jump, reset, preset) the menu widget asks the scene bloc to start
/// again, so the screen shows the scene the progress now points at.
class DevMenuCubit extends Cubit<DevMenuState> {
  DevMenuCubit({
    required this._caseId,
    required this._contentRepository,
    required this._itemCatalog,
    required this._noteCatalog,
    required this._dialogueCatalog,
    required this._puzzleCatalog,
    required this._solvePuzzle,
    required this._presetSource,
    required this._progressRepository,
    required this._saveCodec,
    required this._actions,
  }) : super(const DevMenuState());

  final String _caseId;
  final SceneContentRepository _contentRepository;
  final ItemCatalogRepository _itemCatalog;
  final NoteCatalogRepository _noteCatalog;
  final DialogueCatalogRepository _dialogueCatalog;
  final PuzzleCatalogRepository _puzzleCatalog;
  final SolvePuzzle _solvePuzzle;
  final DevPresetSource _presetSource;
  final ProgressRepository _progressRepository;
  final SaveCodec _saveCodec;
  final DevActions _actions;

  CaseContent? _content;
  Map<String, PuzzleDefinition> _puzzles = const {};
  StreamSubscription<GameProgress>? _progressSubscription;

  Future<void> load() async {
    final content = (await _contentRepository.loadCase(_caseId)).valueOrNull;
    final items = (await _itemCatalog.loadItems(_caseId)).valueOrNull;
    final notes = (await _noteCatalog.loadNotes(_caseId)).valueOrNull;
    final dialogues = (await _dialogueCatalog.loadDialogues(
      _caseId,
    )).valueOrNull;
    final puzzles = (await _puzzleCatalog.loadPuzzles(_caseId)).valueOrNull;
    final presets = await _presetSource.load();
    if (isClosed) return;

    if (content == null ||
        items == null ||
        notes == null ||
        dialogues == null ||
        puzzles == null) {
      emit(state.copyWith(status: DevMenuStatus.failed));
      return;
    }
    _content = content;
    _puzzles = puzzles;
    emit(
      state.copyWith(
        status: DevMenuStatus.ready,
        catalog: DevCatalog.fromContent(
          content: content,
          itemIds: items.keys,
          noteIds: notes.keys,
          dialogues: dialogues.values,
          puzzleIds: puzzles.keys,
          otherEffects: [
            for (final puzzle in puzzles.values) ...puzzle.onSolved,
          ],
        ),
        presets: presets,
        progress: _progressRepository.current,
      ),
    );
    _progressSubscription = _progressRepository.watch().listen(
      (progress) => emit(state.copyWith(progress: progress)),
    );
  }

  Future<bool> jumpTo(String sceneId) =>
      _run((content) => _actions.jumpTo(content, sceneId));

  Future<bool> giveItem(String itemId) =>
      _run((content) => _actions.giveItem(content, itemId));

  Future<bool> addNote(String noteId) =>
      _run((content) => _actions.addNote(content, noteId));

  Future<bool> setFlag(String flag) =>
      _run((content) => _actions.setFlag(content, flag));

  /// Solves the puzzle as the player would: through the same use case, so
  /// its `onSolved` effects and the triggers run.
  Future<bool> solvePuzzle(String puzzleId) => _run((content) async {
    final puzzle = _puzzles[puzzleId];
    final progress = _progressRepository.current;
    if (puzzle == null || progress == null) {
      return const Failed(UnexpectedFailure('No such puzzle or no game.'));
    }
    final solved = await _solvePuzzle(
      puzzle: puzzle,
      progress: progress,
      triggers: content.triggers,
    );
    return switch (solved) {
      Success() => const Success(null),
      Failed(:final failure) => Failed(failure),
    };
  });

  Future<bool> reset() => _run(_actions.reset);

  Future<bool> loadPreset(DevPreset preset) =>
      _run((content) => _actions.loadPreset(content, preset));

  /// The running game as save text (the JSON the save slot stores), for
  /// the clipboard. Null when no game is running.
  String? exportSave() {
    final progress = _progressRepository.current;
    final text = progress == null ? null : _saveCodec.encode(progress);
    emit(state.copyWith(actionFailed: text == null, saveCopied: text != null));
    return text;
  }

  /// Replaces the progress with the save in [text] (from the clipboard).
  /// Older save versions are migrated, exactly as when the game loads one.
  Future<bool> importSave(String? text) async {
    switch (_saveCodec.decode(text ?? '')) {
      case Success(:final value):
        return _run((content) => _actions.importSave(content, value));
      case Failed(:final failure):
        addError(failure);
        emit(state.copyWith(actionFailed: true, saveCopied: false));
        return false;
    }
  }

  Future<bool> _run(
    Future<Result<void>> Function(CaseContent content) action,
  ) async {
    final content = _content;
    if (content == null) return false;

    final result = await action(content);
    if (result case Failed(:final failure)) addError(failure);
    if (!isClosed) {
      emit(
        state.copyWith(actionFailed: !result.isSuccess, saveCopied: false),
      );
    }
    return result.isSuccess;
  }

  @override
  Future<void> close() async {
    await _progressSubscription?.cancel();
    return super.close();
  }
}
