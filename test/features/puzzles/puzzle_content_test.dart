import 'package:detective_dark/core/content/content_asset_source.dart';
import 'package:detective_dark/core/error/failure.dart';
import 'package:detective_dark/features/puzzles/data/repositories/asset_puzzle_catalog_repository.dart';
import 'package:detective_dark/features/puzzles/domain/entities/puzzle_definition.dart';
import 'package:detective_dark/features/puzzles/domain/services/puzzle_validator.dart';
import 'package:detective_dark/features/scene_engine/data/models/codec_rule_parser.dart';
import 'package:detective_dark/features/scene_engine/data/repositories/asset_scene_content_repository.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/effect.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/normalized_rect.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/scene_visual.dart';
import 'package:detective_dark/features/scene_engine/domain/services/content_checks.dart';
import 'package:detective_dark/features/scene_engine/domain/services/content_validator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_asset_bundle.dart';
import '../../helpers/puzzle_fixtures.dart';

const _styles = KnownStyleNames(
  overlayStyles: {'engraved'},
  filterPresets: {'night'},
  placeholderStyles: {'plain'},
);

const _texts = {
  'generic_item_no_effect',
  'scene_yard',
  'label_box',
  'say_box_empty',
  'say_box_open',
  'say_box_wrong',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<Map<String, PuzzleDefinition>?> load(
    Map<String, String> files, {
    void Function(Failure failure)? onFailure,
  }) async {
    final result = await AssetPuzzleCatalogRepository(
      ContentAssetSource(FakeAssetBundle(files)),
      const CodecRuleParser(),
      types: testPuzzleTypes,
    ).loadPuzzles('case01');
    if (result.failureOrNull case final failure?) onFailure?.call(failure);
    return result.valueOrNull;
  }

  Future<String> failureOf(List<Object?> puzzles) async {
    var message = '';
    await load(
      puzzleCaseFiles(puzzles: puzzles),
      onFailure: (failure) => message = failure.message,
    );
    return message;
  }

  group('puzzles.json', () {
    test('a puzzle is read with its picture, effects and wrongSay', () async {
      final puzzles = await load(puzzleCaseFiles());

      final puzzle = puzzles!['box_puzzle']!;
      expect(puzzle, isA<SwitchPuzzle>());
      expect(puzzle.visual, const SceneVisual(placeholderStyle: 'plain'));
      expect(puzzle.onSolved, const [SetFlag('box_open'), Say('say_box_open')]);
      expect(puzzle.wrongSay, const Say('say_box_wrong'));
    });

    test('wrongSay takes the two forms of say', () async {
      final puzzles = await load(
        puzzleCaseFiles(
          puzzles: [
            {
              'id': 'p',
              'type': 'switch',
              'label': 'x',
              'visual': {'placeholderStyle': 'plain'},
              'wrongSay': {'first': 'long', 'then': 'short'},
            },
          ],
        ),
      );

      expect(puzzles!['p']!.wrongSay, const Say('long', repeatKey: 'short'));
      expect(puzzles['p']!.onSolved, isEmpty);
    });

    test('a chapter without a puzzle file has no puzzles', () async {
      final files = puzzleCaseFiles()
        ..removeWhere((path, _) => path.endsWith('puzzles.json'));

      expect(await load(files), isEmpty);
    });

    test('an unknown type names the known ones', () async {
      final message = await failureOf([
        {
          'id': 'p',
          'type': 'dial',
          'visual': {'placeholderStyle': 'plain'},
        },
      ]);

      expect(message, contains('puzzle "p"'));
      expect(message, contains('unknown type "dial"'));
      expect(message, contains('switch'));
    });

    test('an unknown key is rejected (a typo must not be ignored)', () async {
      final message = await failureOf([
        {
          'id': 'p',
          'type': 'switch',
          'label': 'x',
          'visual': {'placeholderStyle': 'plain'},
          'onSolve': <Object?>[],
        },
      ]);

      expect(message, contains('unknown keys: onSolve'));
    });

    test('a mistake inside the type, the picture or an effect names the '
        'puzzle and the file', () async {
      final wrongType = await failureOf([
        {
          'id': 'p',
          'type': 'switch',
          'label': 7,
          'visual': {'placeholderStyle': 'plain'},
        },
      ]);
      final wrongVisual = await failureOf([
        {'id': 'p', 'type': 'switch', 'label': 'x', 'visual': 'plain'},
      ]);
      final wrongEffect = await failureOf([
        {
          'id': 'p',
          'type': 'switch',
          'label': 'x',
          'visual': {'placeholderStyle': 'plain'},
          'onSolved': [
            {'giveCoin': 'x'},
          ],
        },
      ]);

      expect(wrongType, contains('"label" must be a string'));
      expect(wrongType, contains('puzzles.json'));
      expect(wrongVisual, contains('"visual" must be an object'));
      expect(wrongEffect, contains('Unknown effect "giveCoin"'));
    });

    test('two puzzles with the same ID', () async {
      final entry = {
        'id': 'p',
        'type': 'switch',
        'label': 'x',
        'visual': {'placeholderStyle': 'plain'},
      };

      expect(await failureOf([entry, entry]), contains('duplicate puzzle'));
    });
  });

  group('validation', () {
    /// Runs the scene validator and the puzzle validator on the fixture
    /// case, like the content validation test does.
    Future<List<ContentIssue>> validate({
      List<Object?>? puzzleJson,
      List<PuzzleDefinition>? puzzles,
      Set<String> texts = _texts,
      double strip = 0,
    }) async {
      final files = puzzleCaseFiles(puzzles: puzzleJson);
      final content = await AssetSceneContentRepository(
        ContentAssetSource(FakeAssetBundle(files)),
      ).loadCase('case01');
      final loaded = puzzles == null
          ? (await load(files))!
          : {for (final puzzle in puzzles) puzzle.id: puzzle};
      final checks = ContentChecks(
        content: content.valueOrNull!,
        items: const {},
        notes: const {},
        textKeysByLanguage: {'en': texts},
        puzzleIds: PuzzleValidator.ids(loaded),
      );
      const ContentValidator().validateWith(
        checks,
        styles: _styles,
        reservedBottomStrip: strip,
      );
      const PuzzleValidator().validate(
        puzzles: loaded,
        checks: checks,
        styles: _styles,
        reservedBottomStrip: strip,
      );
      checks.flagIssues();
      return checks.issues;
    }

    test('the fixture case is consistent', () async {
      expect(await validate(), isEmpty);
    });

    test(
      'openPuzzle and puzzleSolved must name a puzzle that exists',
      () async {
        final issues = await validate(puzzles: const []);

        expect(
          issues.map((issue) => issue.message),
          containsAll(['unknown puzzle "box_puzzle"']),
        );
        expect(
          issues.where((i) => i.message == 'unknown puzzle "box_puzzle"'),
          hasLength(3),
          reason: 'the condition, the effect and the trigger',
        );
      },
    );

    test('missing texts, unknown styles and a flag nobody reads '
        'wrongly', () async {
      final issues = await validate(
        puzzles: const [
          SwitchPuzzle(
            id: 'box_puzzle',
            visual: SceneVisual(
              placeholderStyle: 'oil_painting',
              filterPreset: 'sepia',
            ),
            onSolved: [Say('say_missing')],
            wrongSay: Say('say_wrong_missing'),
          ),
        ],
      );
      final messages = issues.map((issue) => '$issue').join('\n');

      expect(messages, contains('unknown placeholder style "oil_painting"'));
      expect(messages, contains('unknown filter preset "sepia"'));
      expect(messages, contains('missing text "say_missing"'));
      expect(messages, contains('missing text "say_wrong_missing"'));
    });

    test('onSolved allows only say, setFlag, addNote, addNoteEntry and '
        'giveItem', () async {
      final issues = await validate(
        puzzles: const [
          SwitchPuzzle(
            id: 'box_puzzle',
            onSolved: [
              GoToScene('yard'),
              ConsumeItem('key'),
              OpenPuzzle('box_puzzle'),
              HideHotspot(),
            ],
          ),
        ],
      );
      final notAllowed = issues
          .where((issue) => issue.message.contains('is not allowed here'))
          .toList();

      expect(notAllowed, hasLength(4));
      expect(notAllowed.first.location, 'puzzle box_puzzle / onSolved');
    });

    test('a tap area must lie in the picture and above the message bar '
        'strip', () async {
      final issues = await validate(
        strip: 0.13,
        puzzles: const [
          SwitchPuzzle(
            id: 'box_puzzle',
            switchRect: NormalizedRect(
              x: 0.4,
              y: 0.8,
              width: 0.2,
              height: 0.15,
            ),
          ),
        ],
      );

      expect(issues.single.location, 'puzzle box_puzzle / switch');
      expect(issues.single.message, contains('bottom strip'));
    });

    test('a puzzle nothing opens is a warning, not an error', () async {
      final issues = await validate(
        puzzles: const [
          SwitchPuzzle(id: 'box_puzzle'),
          SwitchPuzzle(id: 'forgotten'),
        ],
      );

      expect(issues.single.severity, ContentSeverity.warning);
      expect(issues.single.location, 'puzzle forgotten');
    });
  });
}
