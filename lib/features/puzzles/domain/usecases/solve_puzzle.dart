import 'package:detective_dark/core/error/result.dart';
import 'package:detective_dark/core/events/game_event.dart';
import 'package:detective_dark/core/time/clock.dart';
import 'package:detective_dark/features/progress/domain/entities/game_progress.dart';
import 'package:detective_dark/features/puzzles/domain/entities/puzzle_definition.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/trigger_definition.dart';
import 'package:detective_dark/features/scene_engine/domain/services/effect_applier.dart';
import 'package:detective_dark/features/scene_engine/domain/services/effect_pipeline.dart';

/// Marks a puzzle as solved and runs what follows from it.
///
/// Everything is one run of the effect pipeline (ADR 0014): the "solved"
/// mark, the `onSolved` effects and the triggers they fire end up in a
/// single save, and [PuzzleSolved] is announced only if that save worked.
/// A puzzle can be solved once; a second call changes nothing.
class SolvePuzzle {
  const SolvePuzzle({required this._pipeline, required this._clock});

  final EffectPipeline _pipeline;
  final Clock _clock;

  /// [triggers] are the triggers of the case (`CaseContent.triggers`).
  Future<Result<EffectOutcome>> call({
    required PuzzleDefinition puzzle,
    required GameProgress progress,
    required List<TriggerDefinition> triggers,
  }) async {
    if (progress.hasSolved(puzzle.id)) {
      return Success(EffectOutcome(progress: progress));
    }
    return _pipeline.run(
      progress: progress,
      prepare: (progress) => progress.withSolvedPuzzle(puzzle.id),
      effects: puzzle.onSolved,
      triggers: triggers,
      leadingEvents: [PuzzleSolved(puzzle.id)],
      context: EffectContext(
        sceneId: progress.currentSceneId ?? '',
        nowUtcMs: _clock.nowUtc().millisecondsSinceEpoch,
      ),
    );
  }
}
