import 'package:detective_dark/features/puzzles/data/models/keypad_parsing.dart';
import 'package:detective_dark/features/puzzles/domain/entities/puzzle_definition.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/effect.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/scene_visual.dart';
import 'package:detective_dark/features/scene_engine/domain/services/rule_parser.dart';

/// The fields every puzzle has, already parsed.
class PuzzleCommon {
  const PuzzleCommon({
    required this.id,
    required this.visual,
    required this.onSolved,
    required this.wrongSay,
  });

  final String id;
  final SceneVisual visual;
  final List<Effect> onSolved;
  final Say? wrongSay;
}

/// Reads the fields of one puzzle type.
///
/// A puzzle in JSON is an object whose `type` names its kind. The common
/// fields are read by [PuzzleParsing]; the rest belongs to the type, which
/// says here which keys it knows ([keys]) and how to build its definition
/// from them ([parse], which throws a [FormatException] on a mistake; the
/// [RuleParser] reads rectangles, pictures and effects the same way the
/// scene files do).
class PuzzleTypeParser {
  const PuzzleTypeParser({required this.keys, required this.parse});

  final Set<String> keys;
  final PuzzleDefinition Function(
    PuzzleCommon common,
    Map<String, dynamic> json,
    RuleParser rules,
  )
  parse;
}

/// The puzzle types of the game, by their name in content. A new type is an
/// architecture decision (ADR first); its parser is added here.
const Map<String, PuzzleTypeParser> puzzleTypeParsers = {
  'keypad': keypadPuzzleParser,
};

/// Reads `puzzles.json` by hand: the keys an entry may have depend on its
/// `type`, which generated DTOs cannot express.
abstract final class PuzzleParsing {
  static const _fileKeys = {'formatVersion', 'puzzles'};
  static const _commonKeys = {'id', 'type', 'visual', 'onSolved', 'wrongSay'};

  /// The puzzles of one file. Throws a [FormatException] for anything that
  /// is not valid.
  static List<PuzzleDefinition> parseFile(
    Map<String, dynamic> json,
    RuleParser rules,
    Map<String, PuzzleTypeParser> types,
  ) {
    _noUnknownKeys('the file', json, _fileKeys);
    if (json['formatVersion'] is! int) {
      throw const FormatException('"formatVersion" must be a whole number.');
    }
    final puzzles = json['puzzles'];
    if (puzzles is! List) {
      throw const FormatException('"puzzles" must be a list.');
    }
    return [for (final entry in puzzles) _puzzle(entry, rules, types)];
  }

  static PuzzleDefinition _puzzle(
    Object? json,
    RuleParser rules,
    Map<String, PuzzleTypeParser> types,
  ) {
    if (json is! Map<String, dynamic>) {
      throw const FormatException('A puzzle must be an object.');
    }
    final id = json['id'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('A puzzle needs a non-empty "id".');
    }

    try {
      final typeName = json['type'];
      final type = types[typeName];
      if (type == null) {
        throw FormatException(
          'unknown type "$typeName". Known: ${types.keys.join(', ')}.',
        );
      }
      _noUnknownKeys('the puzzle', json, {..._commonKeys, ...type.keys});

      final onSolved = json['onSolved'] ?? const <dynamic>[];
      if (onSolved is! List) {
        throw const FormatException('"onSolved" must be a list.');
      }
      final wrongSay = json['wrongSay'];
      return type.parse(
        PuzzleCommon(
          id: id,
          visual: rules.parseVisual(json['visual']),
          onSolved: rules.parseEffects(onSolved),
          // The same two forms as the `say` effect, read by the same code.
          wrongSay: wrongSay == null
              ? null
              : rules.parseEffects([
                      {'say': wrongSay},
                    ]).single
                    as Say,
        ),
        json,
        rules,
      );
    } on FormatException catch (error) {
      throw FormatException('puzzle "$id": ${error.message}');
    }
  }

  /// Throws when [json] has a key outside [known]: a misspelled field in
  /// content is an error, not a silently ignored key.
  static void noUnknownKeys(
    String owner,
    Map<String, dynamic> json,
    Set<String> known,
  ) => _noUnknownKeys(owner, json, known);

  static void _noUnknownKeys(
    String owner,
    Map<String, dynamic> json,
    Set<String> known,
  ) {
    final unknown = json.keys.where((key) => !known.contains(key));
    if (unknown.isNotEmpty) {
      throw FormatException(
        '$owner has unknown keys: ${unknown.join(', ')}. '
        'Known: ${known.join(', ')}.',
      );
    }
  }
}
