import 'package:detective_dark/features/puzzles/data/models/puzzle_parsing.dart';
import 'package:detective_dark/features/puzzles/domain/entities/keypad_puzzle.dart';
import 'package:detective_dark/features/puzzles/domain/entities/puzzle_definition.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/normalized_rect.dart';
import 'package:detective_dark/features/scene_engine/domain/services/rule_parser.dart';

/// Reads a keypad (`"type": "keypad"`, plan 5.2):
///
/// ```json
/// {"keys": {"rect": {...}, "rows": 4, "columns": 3,
///           "values": ["1", "2", "3", ..., "clear", "0", "enter"]},
///  "display": {"rect": {...}, "style": "brass"},
///  "solution": "1742", "keyLabelStyle": "engraved"}
/// ```
///
/// `keys` is a **grid** (one rectangle split into equal cells, values row
/// by row) or a **list** of single keys (`[{"value": "1", "rect": {...}}]`)
/// for pictures whose keys are not a regular grid.
const keypadPuzzleParser = PuzzleTypeParser(
  keys: {'keys', 'display', 'solution', 'keyLabelStyle'},
  parse: _parseKeypad,
);

PuzzleDefinition _parseKeypad(
  PuzzleCommon common,
  Map<String, dynamic> json,
  RuleParser rules,
) {
  final solution = json['solution'];
  if (solution is! String) {
    throw const FormatException('"solution" must be a string.');
  }
  final keyLabelStyle = json['keyLabelStyle'];
  if (keyLabelStyle != null && keyLabelStyle is! String) {
    throw const FormatException('"keyLabelStyle" must be a string.');
  }
  final (displayRect, displayStyle) = _display(json['display'], rules);

  return KeypadPuzzle(
    id: common.id,
    visual: common.visual,
    onSolved: common.onSolved,
    wrongSay: common.wrongSay,
    keys: _keys(json['keys'], rules),
    displayRect: displayRect,
    displayStyle: displayStyle,
    solution: solution,
    keyLabelStyle: keyLabelStyle as String?,
  );
}

(NormalizedRect, String) _display(Object? json, RuleParser rules) {
  if (json is! Map<String, dynamic>) {
    throw const FormatException('"display" must be an object.');
  }
  PuzzleParsing.noUnknownKeys('"display"', json, const {'rect', 'style'});
  final style = json['style'];
  if (style is! String) {
    throw const FormatException('"display" needs a "style" string.');
  }
  return (rules.parseRect(json['rect']), style);
}

List<KeypadKey> _keys(Object? json, RuleParser rules) => switch (json) {
  final Map<String, dynamic> grid => _grid(grid, rules),
  final List<dynamic> list => [
    for (final entry in list) _singleKey(entry, rules),
  ],
  _ => throw const FormatException(
    '"keys" must be a grid object or a list of keys.',
  ),
};

List<KeypadKey> _grid(Map<String, dynamic> json, RuleParser rules) {
  PuzzleParsing.noUnknownKeys('the key grid', json, const {
    'rect',
    'rows',
    'columns',
    'values',
  });
  final rows = json['rows'];
  final columns = json['columns'];
  if (rows is! int || columns is! int || rows < 1 || columns < 1) {
    throw const FormatException(
      'The key grid needs whole numbers "rows" and "columns" of at least 1.',
    );
  }
  final values = json['values'];
  if (values is! List || values.any((value) => value is! String)) {
    throw const FormatException('"values" must be a list of strings.');
  }
  if (values.length != rows * columns) {
    throw FormatException(
      'The key grid has $rows × $columns cells but ${values.length} values.',
    );
  }

  final area = rules.parseRect(json['rect']);
  final cellWidth = area.width / columns;
  final cellHeight = area.height / rows;
  return [
    for (final (index, value) in values.cast<String>().indexed)
      KeypadKey(
        value: value,
        rect: NormalizedRect(
          x: area.x + (index % columns) * cellWidth,
          y: area.y + (index ~/ columns) * cellHeight,
          width: cellWidth,
          height: cellHeight,
        ),
      ),
  ];
}

KeypadKey _singleKey(Object? json, RuleParser rules) {
  if (json is! Map<String, dynamic>) {
    throw const FormatException('A key must be an object.');
  }
  PuzzleParsing.noUnknownKeys('a key', json, const {'value', 'rect'});
  final value = json['value'];
  if (value is! String) {
    throw const FormatException('A key needs a "value" string.');
  }
  return KeypadKey(value: value, rect: rules.parseRect(json['rect']));
}
