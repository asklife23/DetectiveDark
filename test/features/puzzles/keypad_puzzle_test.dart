import 'package:bloc_test/bloc_test.dart';
import 'package:detective_dark/core/content/content_asset_source.dart';
import 'package:detective_dark/core/error/failure.dart';
import 'package:detective_dark/features/puzzles/data/repositories/asset_puzzle_catalog_repository.dart';
import 'package:detective_dark/features/puzzles/domain/entities/keypad_puzzle.dart';
import 'package:detective_dark/features/puzzles/domain/entities/puzzle_definition.dart';
import 'package:detective_dark/features/puzzles/domain/services/puzzle_validator.dart';
import 'package:detective_dark/features/puzzles/domain/usecases/report_wrong_attempt.dart';
import 'package:detective_dark/features/puzzles/domain/usecases/save_puzzle_state.dart';
import 'package:detective_dark/features/puzzles/domain/usecases/solve_puzzle.dart';
import 'package:detective_dark/features/puzzles/presentation/cubit/puzzle_cubit.dart';
import 'package:detective_dark/features/scene_engine/data/models/codec_rule_parser.dart';
import 'package:detective_dark/features/scene_engine/data/repositories/asset_scene_content_repository.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/effect.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/normalized_rect.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/scene_visual.dart';
import 'package:detective_dark/features/scene_engine/domain/services/content_checks.dart';
import 'package:detective_dark/features/scene_engine/domain/services/content_validator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/dialogue_fixtures.dart';
import '../../helpers/fake_asset_bundle.dart';
import '../../helpers/game_harness.dart';
import '../../helpers/puzzle_fixtures.dart';
import '../../helpers/slice_fixtures.dart';

NormalizedRect _cell(int index) => NormalizedRect(
  x: 0.1 + (index % 3) * 0.1,
  y: 0.1 + (index ~/ 3) * 0.1,
  width: 0.1,
  height: 0.1,
);

/// A three-digit lock with clear and enter keys.
final _withEnter = KeypadPuzzle(
  id: 'box_puzzle',
  visual: const SceneVisual(placeholderStyle: 'plain'),
  keys: [
    for (final (index, value) in const [
      '1',
      '2',
      '3',
      '4',
      '5',
      '6',
      '7',
      '8',
      '9',
      KeypadPuzzle.clearValue,
      '0',
      KeypadPuzzle.enterValue,
    ].indexed)
      KeypadKey(value: value, rect: _cell(index)),
  ],
  displayRect: const NormalizedRect(x: 0.1, y: 0, width: 0.3, height: 0.08),
  displayStyle: 'brass',
  solution: '174',
  onSolved: const [SetFlag('box_open'), Say('say_box_open')],
  wrongSay: const Say('say_box_wrong'),
);

/// The same lock without an enter key: a full code is tried at once.
final _noEnter = KeypadPuzzle(
  id: 'box_puzzle',
  visual: _withEnter.visual,
  keys: [
    for (final key in _withEnter.keys)
      if (key.value != KeypadPuzzle.enterValue) key,
  ],
  displayRect: _withEnter.displayRect,
  displayStyle: 'brass',
  solution: '174',
  onSolved: _withEnter.onSolved,
  wrongSay: _withEnter.wrongSay,
);

/// The keypad of the fixture case as JSON, with [keys] in place of the
/// grid.
Map<String, Object?> _keypadJson({Object? keys, String solution = '12'}) => {
  'id': 'box_puzzle',
  'type': 'keypad',
  'visual': {'placeholderStyle': 'plain'},
  'keys':
      keys ??
      {
        'rect': {'x': 0.2, 'y': 0.2, 'width': 0.3, 'height': 0.4},
        'rows': 2,
        'columns': 3,
        'values': ['1', '2', '3', 'clear', '0', 'enter'],
      },
  'display': {
    'rect': {'x': 0.2, 'y': 0.05, 'width': 0.3, 'height': 0.1},
    'style': 'brass',
  },
  'solution': solution,
  'onSolved': [
    {'setFlag': 'box_open'},
  ],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('KeypadPuzzle.press', () {
    test('typing adds a digit until the code is as long as the solution', () {
      expect(_withEnter.press('', '1'), const KeypadTyped('1'));
      expect(_withEnter.press('17', '4'), const KeypadTyped('174'));
      expect(_withEnter.press('174', '9'), const KeypadUnchanged());
    });

    test('clear empties the display; enter tries what is typed', () {
      expect(_withEnter.press('17', 'clear'), const KeypadTyped(''));
      expect(_withEnter.press('17', 'enter'), const KeypadAttempt('17'));
      expect(_withEnter.press('', 'enter'), const KeypadUnchanged());
    });

    test('without an enter key the last digit tries the code', () {
      expect(_noEnter.press('1', '7'), const KeypadTyped('17'));
      expect(_noEnter.press('17', '9'), const KeypadAttempt('179'));
    });

    test('a value that is not on the keypad does nothing', () {
      expect(_withEnter.press('1', 'x'), const KeypadUnchanged());
    });

    test('the tap areas are the keys', () {
      expect(_withEnter.tapAreas, hasLength(12));
      expect(_withEnter.tapAreas['key 7'], _cell(6));
      expect(_withEnter.hasEnter, isTrue);
      expect(_noEnter.hasEnter, isFalse);
    });
  });

  group('PuzzleCubit with a keypad', () {
    late GameHarness game;

    setUp(() async {
      game = GameHarness();
      await game.progress.save(newGame);
    });

    tearDown(() => game.dispose());

    PuzzleCubit cubitFor(KeypadPuzzle keypad) => PuzzleCubit(
      catalogRepository: FixedPuzzleCatalog([keypad]),
      contentRepository: const FixedSceneContent(),
      progressRepository: game.progress,
      solvePuzzle: SolvePuzzle(
        pipeline: game.pipeline,
        clock: GameHarness.clock,
      ),
      savePuzzleState: SavePuzzleState(
        pipeline: game.pipeline,
        clock: GameHarness.clock,
      ),
      reportWrongAttempt: ReportWrongAttempt(
        pipeline: game.pipeline,
        clock: GameHarness.clock,
      ),
      caseId: 'case01',
    );

    Future<void> openAndPress(PuzzleCubit cubit, List<String> keys) async {
      await cubit.load();
      cubit.open('box_puzzle');
      for (final key in keys) {
        await cubit.pressKey(key);
      }
    }

    blocTest<PuzzleCubit, PuzzleState>(
      'digits show up one by one; a full display takes no more',
      build: () => cubitFor(_withEnter),
      act: (cubit) => openAndPress(cubit, ['1', '7', '4', '9']),
      expect: () => [
        PuzzleState(puzzle: _withEnter),
        PuzzleState(puzzle: _withEnter, typed: '1'),
        PuzzleState(puzzle: _withEnter, typed: '17'),
        PuzzleState(puzzle: _withEnter, typed: '174'),
      ],
      verify: (_) => expect(game.progress.current!.solvedPuzzles, isEmpty),
    );

    blocTest<PuzzleCubit, PuzzleState>(
      'clear empties the display',
      build: () => cubitFor(_withEnter),
      act: (cubit) => openAndPress(cubit, ['1', 'clear', '7']),
      expect: () => [
        PuzzleState(puzzle: _withEnter),
        PuzzleState(puzzle: _withEnter, typed: '1'),
        PuzzleState(puzzle: _withEnter),
        PuzzleState(puzzle: _withEnter, typed: '7'),
      ],
    );

    blocTest<PuzzleCubit, PuzzleState>(
      'a wrong code empties the display, costs nothing and lets the '
      'detective comment',
      build: () => cubitFor(_withEnter),
      act: (cubit) => openAndPress(cubit, ['9', '9', 'enter']),
      skip: 3,
      expect: () => [
        PuzzleState(
          puzzle: _withEnter,
          rejected: '99',
          wrongAttempts: 1,
        ),
      ],
      verify: (_) {
        final progress = game.progress.current!;
        expect(progress.solvedPuzzles, isEmpty);
        expect(progress.chatLog.single.textKey, 'say_box_wrong');
      },
    );

    blocTest<PuzzleCubit, PuzzleState>(
      'the right code solves the puzzle and closes the view',
      build: () => cubitFor(_withEnter),
      act: (cubit) => openAndPress(cubit, ['1', '7', '4', 'enter']),
      // Opening and three digits; enter shows nothing new.
      skip: 4,
      expect: () => [const PuzzleState()],
      verify: (_) {
        final progress = game.progress.current!;
        expect(progress.hasSolved('box_puzzle'), isTrue);
        expect(progress.flags, contains('box_open'));
      },
    );

    blocTest<PuzzleCubit, PuzzleState>(
      'without an enter key the code is tried when it is long enough',
      build: () => cubitFor(_noEnter),
      act: (cubit) => openAndPress(cubit, ['1', '7', '4']),
      expect: () => [
        PuzzleState(puzzle: _noEnter),
        PuzzleState(puzzle: _noEnter, typed: '1'),
        PuzzleState(puzzle: _noEnter, typed: '17'),
        PuzzleState(puzzle: _noEnter, typed: '174'),
        const PuzzleState(),
      ],
      verify: (_) =>
          expect(game.progress.current!.hasSolved('box_puzzle'), isTrue),
    );

    blocTest<PuzzleCubit, PuzzleState>(
      'without an enter key a wrong code is rejected when it is long enough',
      build: () => cubitFor(_noEnter),
      act: (cubit) => openAndPress(cubit, ['1', '1', '1', '2']),
      skip: 4,
      expect: () => [
        PuzzleState(puzzle: _noEnter, rejected: '111', wrongAttempts: 1),
        PuzzleState(
          puzzle: _noEnter,
          typed: '2',
          rejected: '111',
          wrongAttempts: 1,
        ),
      ],
    );

    blocTest<PuzzleCubit, PuzzleState>(
      'leaving forgets what was typed',
      build: () => cubitFor(_withEnter),
      act: (cubit) async {
        await openAndPress(cubit, ['1', '7']);
        cubit
          ..leave()
          ..open('box_puzzle');
      },
      skip: 3,
      expect: () => [const PuzzleState(), PuzzleState(puzzle: _withEnter)],
    );
  });

  group('keypad JSON', () {
    Future<Map<String, PuzzleDefinition>?> load(
      List<Object?> puzzles, {
      void Function(Failure failure)? onFailure,
    }) async {
      final result = await AssetPuzzleCatalogRepository(
        ContentAssetSource(FakeAssetBundle(puzzleCaseFiles(puzzles: puzzles))),
        const CodecRuleParser(),
      ).loadPuzzles('case01');
      if (result.failureOrNull case final failure?) onFailure?.call(failure);
      return result.valueOrNull;
    }

    Future<String> failureOf(Map<String, Object?> puzzle) async {
      var message = '';
      await load([puzzle], onFailure: (failure) => message = failure.message);
      return message;
    }

    test('a grid is split into equal keys, row by row', () async {
      final keypad = (await load([_keypadJson()]))!['box_puzzle']!;

      expect(keypad, isA<KeypadPuzzle>());
      keypad as KeypadPuzzle;
      expect(
        [for (final key in keypad.keys) key.value],
        [
          '1',
          '2',
          '3',
          'clear',
          '0',
          'enter',
        ],
      );
      expect(keypad.keys.first.rect.x, closeTo(0.2, 1e-9));
      expect(keypad.keys[4].rect.x, closeTo(0.3, 1e-9));
      expect(keypad.keys[4].rect.y, closeTo(0.4, 1e-9));
      expect(keypad.keys[4].rect.width, closeTo(0.1, 1e-9));
      expect(keypad.keys[4].rect.height, closeTo(0.2, 1e-9));
      expect(keypad.displayStyle, 'brass');
      expect(keypad.solution, '12');
      expect(keypad.keyLabelStyle, isNull);
    });

    test('keys can also be listed one by one', () async {
      final keypad =
          (await load([
                _keypadJson(
                  keys: [
                    {
                      'value': '1',
                      'rect': {'x': 0.1, 'y': 0.1, 'width': 0.1, 'height': 0.1},
                    },
                    {
                      'value': '2',
                      'rect': {'x': 0.3, 'y': 0.2, 'width': 0.1, 'height': 0.1},
                    },
                  ],
                ),
              ]))!['box_puzzle']!
              as KeypadPuzzle;

      expect(keypad.keys, const [
        KeypadKey(
          value: '1',
          rect: NormalizedRect(x: 0.1, y: 0.1, width: 0.1, height: 0.1),
        ),
        KeypadKey(
          value: '2',
          rect: NormalizedRect(x: 0.3, y: 0.2, width: 0.1, height: 0.1),
        ),
      ]);
      expect(keypad.hasEnter, isFalse);
    });

    test('a grid with the wrong number of values is rejected', () async {
      final message = await failureOf(
        _keypadJson(
          keys: {
            'rect': {'x': 0.2, 'y': 0.2, 'width': 0.3, 'height': 0.4},
            'rows': 2,
            'columns': 3,
            'values': ['1', '2', '3'],
          },
        ),
      );

      expect(message, contains('2 × 3 cells but 3 values'));
      expect(message, contains('puzzle "box_puzzle"'));
    });

    test('broken keys, display and solution are named', () async {
      expect(
        await failureOf(_keypadJson(keys: 'all of them')),
        contains('"keys" must be a grid object or a list of keys'),
      );
      expect(
        await failureOf({..._keypadJson(), 'display': 'up there'}),
        contains('"display" must be an object'),
      );
      expect(
        await failureOf({..._keypadJson(), 'solution': 1742}),
        contains('"solution" must be a string'),
      );
      expect(
        await failureOf(
          _keypadJson(
            keys: [
              {
                'value': '1',
                'rect': {'x': 0.1, 'y': 0.1, 'width': 0.1},
              },
            ],
          ),
        ),
        contains('rect'),
      );
      expect(
        await failureOf({..._keypadJson(), 'buttons': <Object?>[]}),
        contains('unknown keys: buttons'),
      );
    });
  });

  group('keypad validation', () {
    const styles = KnownStyleNames(
      overlayStyles: {'brass', 'engraved'},
      filterPresets: {},
      placeholderStyles: {'plain'},
    );

    Future<List<String>> issuesOf(
      KeypadPuzzle keypad, {
      double strip = 0,
    }) async {
      final content = await AssetSceneContentRepository(
        ContentAssetSource(FakeAssetBundle(puzzleCaseFiles())),
      ).loadCase('case01');
      final puzzles = {keypad.id: keypad};
      final checks = ContentChecks(
        content: content.valueOrNull!,
        items: const {},
        notes: const {},
        textKeysByLanguage: const {
          'en': {
            'generic_item_no_effect',
            'scene_yard',
            'label_box',
            'say_box_empty',
            'say_box_open',
            'say_box_wrong',
          },
        },
        puzzleIds: PuzzleValidator.ids(puzzles),
      );
      const ContentValidator().validateWith(checks, styles: styles);
      return [
        for (final issue in const PuzzleValidator().validate(
          puzzles: puzzles,
          checks: checks,
          styles: styles,
          reservedBottomStrip: strip,
        ))
          issue.message,
      ];
    }

    KeypadPuzzle changed({
      List<KeypadKey>? keys,
      NormalizedRect? displayRect,
      String displayStyle = 'brass',
      String solution = '174',
      String? keyLabelStyle,
    }) => KeypadPuzzle(
      id: 'box_puzzle',
      visual: _withEnter.visual,
      keys: keys ?? _withEnter.keys,
      displayRect: displayRect ?? _withEnter.displayRect,
      displayStyle: displayStyle,
      solution: solution,
      keyLabelStyle: keyLabelStyle,
      onSolved: _withEnter.onSolved,
      wrongSay: _withEnter.wrongSay,
    );

    test('a sound keypad has no issues', () async {
      expect(await issuesOf(changed(keyLabelStyle: 'engraved')), isEmpty);
    });

    test('the solution must be typable on the keys', () async {
      expect(await issuesOf(changed(solution: '17A')), [
        'the solution uses "A", which no key types',
      ]);
      expect(await issuesOf(changed(solution: '')), ['the solution is empty']);
    });

    test('key values are unique and type one character', () async {
      final issues = await issuesOf(
        changed(
          keys: [
            ..._withEnter.keys,
            KeypadKey(value: '1', rect: _cell(0)),
            KeypadKey(value: '42', rect: _cell(1)),
          ],
        ),
      );

      expect(issues, [
        'two keys have the value "1"',
        'key "42" must type one character (or be "clear" / "enter")',
      ]);
    });

    test('display and keys stay out of the message bar strip', () async {
      final issues = await issuesOf(
        changed(
          displayRect: const NormalizedRect(
            x: 0.1,
            y: 0.9,
            width: 0.3,
            height: 0.08,
          ),
        ),
        strip: 0.13,
      );

      expect(issues.single, contains('bottom strip'));
    });

    test('display and key label styles must exist', () async {
      expect(
        await issuesOf(changed(displayStyle: 'neon', keyLabelStyle: 'chalk')),
        ['unknown display style "neon"', 'unknown key label style "chalk"'],
      );
    });
  });
}
