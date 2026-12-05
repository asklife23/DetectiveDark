import 'package:detective_dark/core/content/content_loading.dart';
import 'package:detective_dark/features/scene_engine/data/models/condition_codec.dart';
import 'package:detective_dark/features/scene_engine/data/models/effect_codec.dart';
import 'package:detective_dark/features/scene_engine/data/models/scene_visual_dto.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/condition.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/effect.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/normalized_rect.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/scene_visual.dart';
import 'package:detective_dark/features/scene_engine/domain/services/rule_parser.dart';
import 'package:json_annotation/json_annotation.dart';

/// The [RuleParser] of the game: the same codecs the scene files use.
class CodecRuleParser implements RuleParser {
  const CodecRuleParser();

  @override
  Condition parseCondition(Object? json) => ConditionCodec.parse(json);

  @override
  List<Effect> parseEffects(List<dynamic> json) => EffectCodec.parseList(json);

  @override
  SceneVisual parseVisual(Object? json) {
    if (json is! Map<String, dynamic>) {
      throw const FormatException('A "visual" must be an object.');
    }
    try {
      return SceneVisualDto.fromJson(json).toEntity();
    } on CheckedFromJsonException catch (error) {
      throw FormatException('visual: ${describeJsonError(error)}');
    }
  }

  @override
  NormalizedRect parseRect(Object? json) {
    if (json is! Map<String, dynamic>) {
      throw const FormatException('A "rect" must be an object.');
    }
    try {
      return RectDto.fromJson(json).toEntity();
    } on CheckedFromJsonException catch (error) {
      throw FormatException('rect: ${describeJsonError(error)}');
    }
  }
}
