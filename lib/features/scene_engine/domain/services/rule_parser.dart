import 'package:detective_dark/features/scene_engine/domain/entities/condition.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/effect.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/normalized_rect.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/scene_visual.dart';

/// Reads conditions, effects and pictures from their JSON form.
///
/// The rule language (`when` / `do`) is the same everywhere: in hotspots,
/// in triggers, in dialogue topics and, later, in items. The code that
/// parses it lives in the data layer of the scene engine. Another feature's
/// data layer may not import that (a feature sees only the **domain** of
/// another feature), so it asks for this interface instead and gets the
/// implementation from dependency injection.
abstract interface class RuleParser {
  /// Throws a [FormatException] for anything that is not a valid condition.
  Condition parseCondition(Object? json);

  /// Throws a [FormatException] when one entry is not a valid effect.
  List<Effect> parseEffects(List<dynamic> json);

  /// Reads a picture (`visual`: background or placeholder, overlay text,
  /// filter preset), the same shape a scene uses. A puzzle is played on
  /// one (ADR 0020).
  ///
  /// Throws a [FormatException] for anything that is not a valid visual.
  SceneVisual parseVisual(Object? json);

  /// Reads a rectangle in normalized coordinates (`x`, `y`, `width`,
  /// `height`), the shape of a hotspot's `rect`: the keys of a keypad, the
  /// pieces of a puzzle.
  ///
  /// Throws a [FormatException] for anything that is not a valid rectangle.
  /// Whether it lies inside the picture is the validator's job.
  NormalizedRect parseRect(Object? json);
}
