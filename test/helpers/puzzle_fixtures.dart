import 'dart:convert';

import 'package:detective_dark/core/error/failure.dart';
import 'package:detective_dark/core/error/result.dart';
import 'package:detective_dark/features/puzzles/data/models/puzzle_parsing.dart';
import 'package:detective_dark/features/puzzles/domain/entities/puzzle_definition.dart';
import 'package:detective_dark/features/puzzles/domain/repositories/puzzle_catalog_repository.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/effect.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/normalized_rect.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/scene_visual.dart';

/// An invented puzzle type for tests of the puzzle framework: a single
/// switch to tap. The framework must work for any type, so its tests do
/// not use a real one.
class SwitchPuzzle extends PuzzleDefinition {
  const SwitchPuzzle({
    required super.id,
    super.visual = const SceneVisual(placeholderStyle: 'plain'),
    super.onSolved,
    super.wrongSay,
    this.switchRect = const NormalizedRect(
      x: 0.4,
      y: 0.4,
      width: 0.2,
      height: 0.2,
    ),
  });

  final NormalizedRect switchRect;

  @override
  String get type => 'switch';

  @override
  Map<String, NormalizedRect> get tapAreas => {'switch': switchRect};

  @override
  List<Object?> get props => [...super.props, switchRect];
}

/// Reads a [SwitchPuzzle]: `{"type": "switch", "label": "..."}`. The label
/// is there only to have a key of the type's own.
final switchPuzzleParser = PuzzleTypeParser(
  keys: const {'label'},
  parse: (common, json, _) {
    if (json['label'] is! String) {
      throw const FormatException('"label" must be a string.');
    }
    return SwitchPuzzle(
      id: common.id,
      visual: common.visual,
      onSolved: common.onSolved,
      wrongSay: common.wrongSay,
    );
  },
);

final Map<String, PuzzleTypeParser> testPuzzleTypes = {
  'switch': switchPuzzleParser,
};

/// A box that is opened by solving it: gives a flag and a line.
const boxPuzzle = SwitchPuzzle(
  id: 'box_puzzle',
  onSolved: [SetFlag('box_open'), Say('say_box_open')],
  wrongSay: Say('say_box_wrong'),
);

/// A puzzle catalog with fixed content.
class FixedPuzzleCatalog implements PuzzleCatalogRepository {
  const FixedPuzzleCatalog(this.puzzles, {this.failure});

  final List<PuzzleDefinition> puzzles;
  final Failure? failure;

  @override
  Future<Result<Map<String, PuzzleDefinition>>> loadPuzzles(
    String caseId,
  ) async => failure == null
      ? Success({for (final puzzle in puzzles) puzzle.id: puzzle})
      : Failed(failure!);
}

const _chapter = 'assets/content/cases/case01/chapters/ch01';

String _file(Map<String, Object?> content) =>
    jsonEncode({'formatVersion': 1, ...content});

/// A tiny case with one scene and one puzzle, as asset files: a yard with
/// a box. The box opens the puzzle; once it is solved, the box only gets a
/// comment. A trigger reacts to the solved puzzle.
///
/// [puzzles] replaces the content of `puzzles.json`.
Map<String, String> puzzleCaseFiles({List<Object?>? puzzles}) => {
  'assets/content/cases/case01/case.json': _file({
    'id': 'case01',
    'chapters': [
      {'id': 'ch01', 'entrySceneId': 'yard'},
    ],
  }),
  'assets/content/common/text_en.json': _file({
    'texts': {'generic_item_no_effect': 'No use.'},
  }),
  '$_chapter/scenes.json': _file({
    'scenes': [
      {
        'id': 'yard',
        'titleKey': 'scene_yard',
        'visual': {'placeholderStyle': 'plain'},
        'hotspots': [
          {
            'id': 'box',
            'rect': {'x': 0.1, 'y': 0.1, 'width': 0.2, 'height': 0.2},
            'labelKey': 'label_box',
            'interactions': [
              {
                'when': {'puzzleSolved': 'box_puzzle'},
                'do': [
                  {'say': 'say_box_empty'},
                ],
              },
              {
                'do': [
                  {'openPuzzle': 'box_puzzle'},
                ],
              },
            ],
          },
        ],
      },
    ],
  }),
  '$_chapter/items.json': _file({'items': <Object?>[]}),
  '$_chapter/notes.json': _file({'notes': <Object?>[]}),
  '$_chapter/inspections.json': _file({'inspections': <Object?>[]}),
  '$_chapter/triggers.json': _file({
    'triggers': [
      {
        'id': 'box_was_opened',
        'when': {'puzzleSolved': 'box_puzzle'},
        'do': [
          {'setFlag': 'saw_inside'},
        ],
      },
    ],
  }),
  '$_chapter/puzzles.json': _file({
    'puzzles':
        puzzles ??
        [
          {
            'id': 'box_puzzle',
            'type': 'switch',
            'label': 'lever',
            'visual': {'placeholderStyle': 'plain'},
            'wrongSay': 'say_box_wrong',
            'onSolved': [
              {'setFlag': 'box_open'},
              {'say': 'say_box_open'},
            ],
          },
        ],
  }),
  '$_chapter/text_en.json': _file({
    'texts': {
      'scene_yard': 'Yard',
      'label_box': 'Box',
      'say_box_empty': 'Empty now.',
      'say_box_open': 'It opens.',
      'say_box_wrong': 'Not like that.',
    },
  }),
};
