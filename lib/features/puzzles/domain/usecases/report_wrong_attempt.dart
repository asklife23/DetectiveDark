import 'package:detective_dark/core/error/result.dart';
import 'package:detective_dark/core/time/clock.dart';
import 'package:detective_dark/features/progress/domain/entities/game_progress.dart';
import 'package:detective_dark/features/puzzles/domain/entities/puzzle_definition.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/trigger_definition.dart';
import 'package:detective_dark/features/scene_engine/domain/services/effect_applier.dart';
import 'package:detective_dark/features/scene_engine/domain/services/effect_pipeline.dart';

/// A wrong attempt at a puzzle: the detective comments, nothing else
/// happens. There is no penalty and the attempt is not counted.
///
/// The comment is the puzzle's `wrongSay`, run through the effect pipeline
/// like every other line of the detective. A puzzle without one stays
/// silent.
class ReportWrongAttempt {
  const ReportWrongAttempt({required this._pipeline, required this._clock});

  final EffectPipeline _pipeline;
  final Clock _clock;

  Future<Result<EffectOutcome>> call({
    required PuzzleDefinition puzzle,
    required GameProgress progress,
    required List<TriggerDefinition> triggers,
  }) async {
    final wrongSay = puzzle.wrongSay;
    if (wrongSay == null) return Success(EffectOutcome(progress: progress));
    return _pipeline.run(
      progress: progress,
      effects: [wrongSay],
      triggers: triggers,
      context: EffectContext(
        sceneId: progress.currentSceneId ?? '',
        nowUtcMs: _clock.nowUtc().millisecondsSinceEpoch,
      ),
    );
  }
}
