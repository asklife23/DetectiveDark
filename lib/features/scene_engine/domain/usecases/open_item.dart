import 'package:detective_dark/core/error/result.dart';
import 'package:detective_dark/core/time/clock.dart';
import 'package:detective_dark/features/progress/domain/entities/game_progress.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/case_content.dart';
import 'package:detective_dark/features/scene_engine/domain/services/effect_applier.dart';
import 'package:detective_dark/features/scene_engine/domain/services/effect_pipeline.dart';
import 'package:detective_dark/features/scene_engine/domain/services/interaction_resolver.dart';

/// Opens a carried item from its examine card (ADR 0024): an envelope that
/// holds a letter, a box with something inside.
///
/// It runs the rule of the item that holds without another item, the same
/// way a tap on a hotspot without a selection does. The card offers "Open"
/// only while such a rule exists ([canOpen]).
class OpenItem {
  const OpenItem({
    required this._pipeline,
    required this._clock,
    this._resolver = const InteractionResolver(),
  });

  final EffectPipeline _pipeline;
  final Clock _clock;
  final InteractionResolver _resolver;

  /// Whether opening [itemId] would do something right now.
  bool canOpen(CaseContent content, GameProgress progress, String itemId) =>
      progress.hasItem(itemId) &&
      _resolver
          .resolve(content.rulesOfItem(itemId), progress)
          .effects
          .isNotEmpty;

  Future<Result<EffectOutcome>> call({
    required CaseContent content,
    required GameProgress progress,
    required String itemId,
  }) async {
    if (!progress.hasItem(itemId)) {
      return Success(EffectOutcome(progress: progress));
    }
    final resolved = _resolver.resolve(content.rulesOfItem(itemId), progress);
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
