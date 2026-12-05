import 'package:detective_dark/features/scene_engine/data/models/scene_dto.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/hotspot_definition.dart';

/// Reads the part of an items file that belongs to the rule language: the
/// `interactions` of each item (ADR 0024).
///
/// The rest of the file (names, icons) is the inventory's, which reads it
/// strictly with its own DTO. This reader looks only at `id` and
/// `interactions` and leaves every other key to that DTO.
abstract final class ItemRulesParsing {
  /// Item ID → rules, for the items that have `interactions`. Throws a
  /// [FormatException] (or a generated-DTO error) for a broken rule.
  static Map<String, List<InteractionRule>> parseFile(
    Map<String, dynamic> json,
  ) {
    final items = json['items'];
    if (items is! List) {
      throw const FormatException('"items" must be a list.');
    }
    final rules = <String, List<InteractionRule>>{};
    for (final item in items) {
      // A malformed item is reported by the inventory's reader.
      if (item is! Map<String, dynamic>) continue;
      final id = item['id'];
      final interactions = item['interactions'];
      if (id is! String || interactions == null) continue;
      if (interactions is! List) {
        throw FormatException('item "$id": "interactions" must be a list.');
      }
      try {
        rules[id] = List.unmodifiable([
          for (final rule in interactions) _rule(rule),
        ]);
      } on FormatException catch (error) {
        throw FormatException('item "$id": ${error.message}');
      }
    }
    return rules;
  }

  static InteractionRule _rule(Object? json) {
    if (json is! Map<String, dynamic>) {
      throw const FormatException('A rule must be an object.');
    }
    return InteractionRuleDto.fromJson(json).toEntity();
  }
}
