import 'package:detective_dark/core/error/result.dart';
import 'package:detective_dark/core/time/clock.dart';
import 'package:detective_dark/features/progress/domain/entities/game_progress.dart';
import 'package:detective_dark/features/puzzles/domain/entities/puzzle_definition.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/trigger_definition.dart';
import 'package:detective_dark/features/scene_engine/domain/services/effect_applier.dart';
import 'package:detective_dark/features/scene_engine/domain/services/effect_pipeline.dart';

/// Stores the half-finished setting of a puzzle (the direction of each
/// piece), so the player finds it as they left it.
///
/// It goes through the effect pipeline like every change of the progress.
/// A solved puzzle keeps no setting: the call changes nothing then.
class SavePuzzleState {
  const SavePuzzleState({required this._pipeline, required this._clock});

  final EffectPipeline _pipeline;
  final Clock _clock;

  Future<Result<EffectOutcome>> call({
    required PuzzleDefinition puzzle,
    required List<int> values,
    required GameProgress progress,
    required List<TriggerDefinition> triggers,
  }) {
    return _pipeline.run(
      progress: progress,
      prepare: (progress) => progress.withPuzzleState(puzzle.id, values),
      triggers: triggers,
      context: EffectContext(
        sceneId: progress.currentSceneId ?? '',
        nowUtcMs: _clock.nowUtc().millisecondsSinceEpoch,
      ),
    );
  }
}
