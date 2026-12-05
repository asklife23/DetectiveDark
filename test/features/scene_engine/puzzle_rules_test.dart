import 'package:detective_dark/features/scene_engine/data/models/codec_rule_parser.dart';
import 'package:detective_dark/features/scene_engine/data/models/condition_codec.dart';
import 'package:detective_dark/features/scene_engine/data/models/effect_codec.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/case_content.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/condition.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/effect.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/hotspot_definition.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/normalized_rect.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/scene_definition.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/scene_visual.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/trigger_definition.dart';
import 'package:detective_dark/features/scene_engine/domain/services/condition_evaluator.dart';
import 'package:detective_dark/features/scene_engine/domain/services/content_validator.dart';
import 'package:detective_dark/features/scene_engine/domain/services/effect_applier.dart';
import 'package:detective_dark/features/scene_engine/domain/services/interaction_resolver.dart';
import 'package:detective_dark/features/scene_engine/domain/services/trigger_runner.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/slice_fixtures.dart';

/// The scene engine's side of puzzles (ADR 0020): the `openPuzzle` effect
/// and the `puzzleSolved` condition.
void main() {
  const context = EffectContext(sceneId: 'villa_hall', nowUtcMs: 1);

  group('JSON', () {
    test('{"openPuzzle": id} and {"puzzleSolved": id}', () {
      expect(
        EffectCodec.parse({'openPuzzle': 'hall_strongbox'}),
        const OpenPuzzle('hall_strongbox'),
      );
      expect(
        ConditionCodec.parse({'puzzleSolved': 'hall_strongbox'}),
        const HasSolved('hall_strongbox'),
      );
    });

    test('both need a non-empty ID', () {
      expect(
        () => EffectCodec.parse({'openPuzzle': true}),
        throwsFormatException,
      );
      expect(
        () => ConditionCodec.parse({'puzzleSolved': ''}),
        throwsFormatException,
      );
    });

    test('the rule parser reads a visual, the shape a scene uses', () {
      const parser = CodecRuleParser();

      expect(
        parser.parseVisual({
          'placeholderStyle': 'strongbox_closeup',
          'filterPreset': 'close_up',
          'overlays': [
            {
              'rect': {'x': 0.1, 'y': 0.1, 'width': 0.2, 'height': 0.1},
              'textKey': 'maker_name',
              'style': 'engraved',
            },
          ],
        }),
        const SceneVisual(
          placeholderStyle: 'strongbox_closeup',
          filterPreset: 'close_up',
          overlays: [
            TextOverlay(
              rect: NormalizedRect(x: 0.1, y: 0.1, width: 0.2, height: 0.1),
              textKey: 'maker_name',
              style: 'engraved',
            ),
          ],
        ),
      );
    });

    test('a broken visual is a FormatException, not a generator error', () {
      const parser = CodecRuleParser();

      expect(() => parser.parseVisual('plain'), throwsFormatException);
      expect(
        () => parser.parseVisual({'placeholderStyle': 'x', 'colour': 'red'}),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('visual'),
          ),
        ),
      );
    });
  });

  group('puzzleSolved', () {
    const evaluator = ConditionEvaluator();

    test('is false until the puzzle is solved', () {
      const condition = HasSolved('hall_strongbox');

      expect(evaluator.evaluate(condition, newGame), isFalse);
      expect(
        evaluator.evaluate(
          condition,
          newGame.withSolvedPuzzle('hall_strongbox'),
        ),
        isTrue,
      );
      expect(
        evaluator.evaluate(condition, newGame.withSolvedPuzzle('other')),
        isFalse,
      );
    });

    test('a rule guarded by it is not an item rule', () {
      const hotspot = HotspotDefinition(
        id: 'strongbox',
        rect: anyRect,
        labelKey: 'label',
        interactions: [
          InteractionRule(
            when: HasSolved('hall_strongbox'),
            effects: [Say('say_empty')],
          ),
          InteractionRule(effects: [OpenPuzzle('hall_strongbox')]),
        ],
      );
      const resolver = InteractionResolver();

      expect(resolver.resolve(hotspot.interactions, newGame).effects, const [
        OpenPuzzle('hall_strongbox'),
      ]);
      expect(
        resolver
            .resolve(
              hotspot.interactions,
              newGame.withSolvedPuzzle('hall_strongbox'),
            )
            .effects,
        const [Say('say_empty')],
      );
      // A selected item never opens the puzzle.
      expect(
        resolver
            .resolve(
              hotspot.interactions,
              newGame.withItem(brassKey),
              usingItemId: brassKey,
            )
            .effects,
        const [Say(InteractionResolver.genericItemNoEffectKey)],
      );
    });
  });

  group('openPuzzle', () {
    const applier = EffectApplier();

    test('asks the caller to open the puzzle and saves nothing', () {
      final outcome = applier.apply(newGame, const [
        OpenPuzzle('hall_strongbox'),
      ], context);

      expect(outcome.puzzleId, 'hall_strongbox');
      expect(outcome.progress, newGame);
      expect(outcome.events, isEmpty);
    });

    test('is ignored for a puzzle that is already solved', () {
      final outcome = applier.apply(
        newGame.withSolvedPuzzle('hall_strongbox'),
        const [OpenPuzzle('hall_strongbox')],
        context,
      );

      expect(outcome.puzzleId, isNull);
    });

    test('survives the trigger runner', () {
      final applied = applier.apply(newGame, const [
        OpenPuzzle('hall_strongbox'),
      ], context);

      final run = const TriggerRunner().run(applied, const [
        TriggerDefinition(
          id: 'always',
          when: Not(FlagSet('never')),
          effects: [SetFlag('fired')],
        ),
      ], nowUtcMs: 1);

      expect(run.outcome.puzzleId, 'hall_strongbox');
      expect(run.outcome.progress.hasFlag('fired'), isTrue);
    });
  });

  group('validation of rules', () {
    List<String> issuesFor(
      List<Effect> effects, {
      Set<String> puzzles = const {'hall_strongbox'},
    }) {
      final content = CaseContent(
        definition: const CaseDefinition(
          id: 'case01',
          chapters: [ChapterDefinition(id: 'ch01', entrySceneId: 'hall')],
        ),
        scenes: {
          'hall': SceneDefinition(
            id: 'hall',
            titleKey: 'title',
            visual: const SceneVisual(placeholderStyle: 'plain'),
            hotspots: [
              HotspotDefinition(
                id: 'strongbox',
                rect: anyRect,
                labelKey: 'label',
                interactions: [InteractionRule(effects: effects)],
              ),
            ],
          ),
        },
        inspections: const {},
        sceneChapters: const {'hall': 'ch01'},
      );
      return const ContentValidator()
          .validate(
            content: content,
            items: const {},
            notes: const {},
            textKeysByLanguage: const {
              'en': {'generic_item_no_effect', 'title', 'label', 'line'},
            },
            styles: const KnownStyleNames(
              overlayStyles: {},
              filterPresets: {},
              placeholderStyles: {'plain'},
            ),
            puzzleIds: puzzles,
            dialogueTopics: const {'clerk': {}},
          )
          .map((issue) => issue.message)
          .toList();
    }

    test('a rule that opens a known puzzle is fine, also with a line', () {
      expect(
        issuesFor(const [OpenPuzzle('hall_strongbox'), Say('line')]),
        isEmpty,
      );
    });

    test('an unknown puzzle', () {
      expect(issuesFor(const [OpenPuzzle('hall_strongbox')], puzzles: {}), [
        'unknown puzzle "hall_strongbox"',
      ]);
    });

    test('at most one openPuzzle per rule', () {
      expect(
        issuesFor(const [
          OpenPuzzle('hall_strongbox'),
          OpenPuzzle('hall_strongbox'),
        ]),
        ['more than one openPuzzle effect'],
      );
    });

    test('never together with goToScene, inspect or talk', () {
      const message =
          'openPuzzle cannot be combined with goToScene, inspect or talk';

      expect(
        issuesFor(const [OpenPuzzle('hall_strongbox'), GoToScene('hall')]),
        [message],
      );
      expect(
        issuesFor(const [OpenPuzzle('hall_strongbox'), Talk('clerk')]),
        contains(message),
      );
    });
  });
}
