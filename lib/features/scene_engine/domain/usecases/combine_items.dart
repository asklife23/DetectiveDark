import 'package:detective_dark/core/error/result.dart';
import 'package:detective_dark/core/time/clock.dart';
import 'package:detective_dark/features/progress/domain/entities/game_progress.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/case_content.dart';
import 'package:detective_dark/features/scene_engine/domain/services/effect_applier.dart';
import 'package:detective_dark/features/scene_engine/domain/services/effect_pipeline.dart';
import 'package:detective_dark/features/scene_engine/domain/services/interaction_resolver.dart';

/// Uses one carried item on another (ADR 0024): with `selected` chosen in
/// the item panel, the player taps `target`.
///
/// Both directions are tried, so content writes a combination once:
/// first the rules of the target that ask for the selected item, then the
/// rules of the selected item that ask for the target. When neither takes
/// the other, the detective gives the generic reaction. The effects run
/// through the [EffectPipeline]: one save, then the events.
class CombineItems {
  const CombineItems({
    required this._pipeline,
    required this._clock,
    this._resolver = const InteractionResolver(),
  });

  final EffectPipeline _pipeline;
  final Clock _clock;
  final InteractionResolver _resolver;

  Future<Result<EffectOutcome>> call({
    required CaseContent content,
    required GameProgress progress,
    required String selected,
    required String target,
  }) async {
    // Only two different items the player carries can be combined.
    if (selected == target ||
        !progress.hasItem(selected) ||
        !progress.hasItem(target)) {
      return Success(EffectOutcome(progress: progress));
    }

    var resolved = _resolver.resolve(
      content.rulesOfItem(target),
      progress,
      usingItemId: selected,
    );
    if (resolved.usedItemId == null) {
      resolved = _resolver.resolve(
        content.rulesOfItem(selected),
        progress,
        usingItemId: target,
      );
    }
    // Neither took the other: `resolved` is the generic reaction now.

    return _pipeline.run(
      progress: progress,
      effects: resolved.effects,
      triggers: content.triggers,
      context: EffectContext(
        sceneId: progress.currentSceneId ?? '',
        nowUtcMs: _clock.nowUtc().millisecondsSinceEpoch,
      ),
    );
  }
}
