import 'dart:convert';

import 'package:detective_dark/core/content/content_asset_source.dart';
import 'package:detective_dark/core/error/failure.dart';
import 'package:detective_dark/core/events/game_event.dart';
import 'package:detective_dark/features/inventory/data/repositories/asset_item_catalog_repository.dart';
import 'package:detective_dark/features/inventory/domain/entities/item_definition.dart';
import 'package:detective_dark/features/progress/data/repositories/in_memory_progress_repository.dart';
import 'package:detective_dark/features/progress/domain/entities/game_progress.dart';
import 'package:detective_dark/features/scene_engine/data/repositories/asset_scene_content_repository.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/case_content.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/condition.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/effect.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/hotspot_definition.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/inspection_definition.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/scene_visual.dart';
import 'package:detective_dark/features/scene_engine/domain/services/content_checks.dart';
import 'package:detective_dark/features/scene_engine/domain/services/content_validator.dart';
import 'package:detective_dark/features/scene_engine/domain/services/interaction_resolver.dart';
import 'package:detective_dark/features/scene_engine/presentation/bloc/scene_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_asset_bundle.dart';
import '../../helpers/game_harness.dart';
import '../../helpers/slice_fixtures.dart';

const _halfA = 'photo_half_a';
const _halfB = 'photo_half_b';
const _photo = 'restored_photo';
const _envelope = 'envelope';
const _letter = 'letter';
const _string = 'string';

const List<Effect> _join = [
  ConsumeItem(_halfA),
  ConsumeItem(_halfB),
  GiveItem(_photo),
  Say('say_photo_restored'),
];

/// A small case of item rules: the two halves join (the rule is written in
/// half A only), the envelope opens, a string ties to the envelope only
/// once the flag `has_knife` is set.
const _content = CaseContent(
  definition: CaseDefinition(id: 'case01', chapters: []),
  scenes: {},
  inspections: {},
  itemRules: {
    _halfA: [
      InteractionRule(when: UsingItem(_halfB), effects: _join),
    ],
    _envelope: [
      InteractionRule(
        when: AllOf([UsingItem(_string), FlagSet('has_knife')]),
        effects: [Say('say_tied')],
      ),
      InteractionRule(
        effects: [ConsumeItem(_envelope), GiveItem(_letter), Say('say_open')],
      ),
    ],
  },
);

const _chapter = 'assets/content/cases/case01/chapters/ch01';
String _file(Map<String, Object?> content) =>
    jsonEncode({'formatVersion': 1, ...content});

Map<String, String> _caseWithItems(List<Object?> items) => {
  'assets/content/cases/case01/case.json': _file({
    'id': 'case01',
    'chapters': [
      {'id': 'ch01', 'entrySceneId': 'yard'},
    ],
  }),
  '$_chapter/scenes.json': _file({
    'scenes': [
      {
        'id': 'yard',
        'titleKey': 'scene_yard',
        'visual': {'placeholderStyle': 'plain'},
        'hotspots': <Object?>[],
      },
    ],
  }),
  '$_chapter/items.json': _file({'items': items}),
  '$_chapter/notes.json': _file({'notes': <Object?>[]}),
  '$_chapter/inspections.json': _file({'inspections': <Object?>[]}),
};

Map<String, Object?> _item(String id, {Object? interactions}) => {
  'id': id,
  'nameKey': 'item_${id}_name',
  'descriptionKey': 'item_${id}_description',
  'iconStyle': 'plain',
  'interactions': ?interactions,
};

GameProgress _carrying(List<String> items) => items.fold(
  newGame.withVisited('villa_exterior'),
  (progress, item) => progress.withItem(item),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late GameHarness game;
  late List<GameProgress> saves;

  setUp(() async {
    game = GameHarness();
    saves = [];
    game.progress.watch().listen(saves.add);
    await pumpEventQueue();
    saves.clear();
  });

  tearDown(() => game.dispose());

  group('CombineItems', () {
    Future<GameProgress> combine(
      GameProgress progress,
      String selected,
      String target,
    ) async {
      final result = await game.combineItems(
        content: _content,
        progress: progress,
        selected: selected,
        target: target,
      );
      await pumpEventQueue();
      return result.valueOrNull!.progress;
    }

    test('a rule in the tapped item that asks for the selected one', () async {
      final progress = await combine(
        _carrying([_halfA, _halfB]),
        _halfB,
        _halfA,
      );

      expect(progress.inventory, [_photo]);
      expect(saves, hasLength(1), reason: 'one save for everything');
      expect(game.events, const [
        ItemObtained(_photo, sceneId: 'villa_exterior'),
        DetectiveSaid('say_photo_restored'),
      ]);
    });

    test(
      'the other way round: the rule is found in the selected item',
      () async {
        final progress = await combine(
          _carrying([_halfA, _halfB]),
          _halfA,
          _halfB,
        );

        expect(progress.inventory, [_photo]);
      },
    );

    test('two items that do nothing together: only the generic reaction, '
        'both stay', () async {
      final progress = await combine(
        _carrying([_halfA, _envelope]),
        _halfA,
        _envelope,
      );

      expect(progress.inventory, [_halfA, _envelope]);
      expect(game.events, const [
        DetectiveSaid(InteractionResolver.genericItemNoEffectKey),
      ]);
    });

    test('a rule with a condition runs only while it holds', () async {
      final without = await combine(
        _carrying([_envelope, _string]),
        _string,
        _envelope,
      );
      expect(
        without.chatLog.last.textKey,
        InteractionResolver.genericItemNoEffectKey,
        reason:
            'no knife: the rule does not hold, the open rule is not an '
            'item rule',
      );
      expect(without.inventory, [_envelope, _string]);

      final withKnife = await combine(
        _carrying([_envelope, _string]).withFlag('has_knife'),
        _string,
        _envelope,
      );
      expect(withKnife.chatLog.last.textKey, 'say_tied');
    });

    test('an item cannot be combined with itself or with something the '
        'player does not carry', () async {
      final carrying = _carrying([_halfA]);

      expect(await combine(carrying, _halfA, _halfA), carrying);
      expect(await combine(carrying, _halfA, _halfB), carrying);
      expect(saves, isEmpty);
      expect(game.events, isEmpty);
    });

    test('when the save fails nothing is announced', () async {
      final failing = FailingProgressRepository(
        stored: _carrying([_halfA, _halfB]),
      );
      final broken = GameHarness(progressRepository: failing);

      final result = await broken.combineItems(
        content: _content,
        progress: failing.stored!,
        selected: _halfA,
        target: _halfB,
      );
      await pumpEventQueue();

      expect(result.failureOrNull, isA<StorageFailure>());
      expect(broken.events, isEmpty);
      await broken.dispose();
    });
  });

  group('OpenItem', () {
    test('an item can be opened while a rule without another item holds', () {
      expect(
        game.openItem.canOpen(_content, _carrying([_envelope]), _envelope),
        isTrue,
      );
      expect(
        game.openItem.canOpen(_content, _carrying([_halfA]), _halfA),
        isFalse,
        reason: 'half A has only a rule for combining',
      );
      expect(
        game.openItem.canOpen(_content, _carrying([]), _envelope),
        isFalse,
        reason: 'not carried',
      );
    });

    test('opening runs that rule in one save', () async {
      final result = await game.openItem(
        content: _content,
        progress: _carrying([_envelope]),
        itemId: _envelope,
      );
      await pumpEventQueue();

      expect(result.valueOrNull!.progress.inventory, [_letter]);
      expect(saves, hasLength(1));
      expect(game.events, const [
        ItemObtained(_letter, sceneId: 'villa_exterior'),
        DetectiveSaid('say_open'),
      ]);
    });
  });

  group('items.json', () {
    Future<(CaseContent?, Failure?)> load(List<Object?> items) async {
      final result = await AssetSceneContentRepository(
        ContentAssetSource(FakeAssetBundle(_caseWithItems(items))),
      ).loadCase('case01');
      return (result.valueOrNull, result.failureOrNull);
    }

    test('the scene engine reads the rules; the item catalog accepts the '
        'key', () async {
      final items = [
        _item(
          _halfA,
          interactions: [
            {
              'when': {'usingItem': _halfB},
              'do': [
                {'giveItem': _photo},
              ],
            },
          ],
        ),
        _item(_halfB),
      ];

      final (content, _) = await load(items);
      expect(content!.rulesOfItem(_halfA), const [
        InteractionRule(when: UsingItem(_halfB), effects: [GiveItem(_photo)]),
      ]);
      expect(content.rulesOfItem(_halfB), isEmpty);

      final catalog = await AssetItemCatalogRepository(
        ContentAssetSource(FakeAssetBundle(_caseWithItems(items))),
      ).loadItems('case01');
      expect(catalog.valueOrNull!.keys, [_halfA, _halfB]);
    });

    test('broken interactions name the item', () async {
      final (_, notList) = await load([_item(_halfA, interactions: 'join')]);
      expect(notList!.message, contains('item "photo_half_a"'));
      expect(notList.message, contains('"interactions" must be a list'));

      final (_, badEffect) = await load([
        _item(
          _halfA,
          interactions: [
            {
              'do': [
                {'giveCoin': 1},
              ],
            },
          ],
        ),
      ]);
      expect(badEffect!.message, contains('item "photo_half_a"'));
      expect(badEffect.message, contains('giveCoin'));
    });
  });

  group('validation', () {
    List<String> issuesOf(Map<String, List<InteractionRule>> itemRules) {
      final content = CaseContent(
        definition: const CaseDefinition(id: 'case01', chapters: []),
        scenes: const {},
        inspections: const {},
        itemRules: itemRules,
      );
      ItemDefinition item(String id) => ItemDefinition(
        id: id,
        nameKey: 'n',
        descriptionKey: 'd',
        iconStyle: 'plain',
      );
      final checks = ContentChecks(
        content: content,
        items: {
          for (final id in [_halfA, _halfB, _photo]) id: item(id),
        },
        notes: const {},
        textKeysByLanguage: const {
          'en': {'n', 'd', 'say_photo_restored', 'generic_item_no_effect'},
        },
      );
      return [
        for (final issue in const ContentValidator().validateWith(
          checks,
          styles: const KnownStyleNames(
            overlayStyles: {},
            filterPresets: {},
            placeholderStyles: {'plain'},
          ),
        ))
          issue.message,
      ];
    }

    test('the demo rule is fine', () {
      expect(
        issuesOf({
          _halfA: const [
            InteractionRule(when: UsingItem(_halfB), effects: _join),
          ],
        }),
        isEmpty,
      );
    });

    test('a rule that moves, opens a panel or hides a hotspot', () {
      final issues = issuesOf({
        _halfA: const [
          InteractionRule(
            effects: [GoToScene('market_square'), Talk('pharmacist')],
          ),
        ],
      });

      final notAllowed = [
        for (final issue in issues)
          if (issue.contains('is not allowed here')) issue,
      ];
      expect(notAllowed, hasLength(2));
      expect(notAllowed.first, contains('GoToScene is not allowed here'));
      expect(notAllowed.first, contains('consumeItem'));
      expect(notAllowed.last, contains('Talk is not allowed here'));
    });

    test('an unknown item, an item used on itself, an empty rule', () {
      expect(
        issuesOf({
          _halfA: const [
            InteractionRule(
              when: UsingItem('photo_half_c'),
              effects: [Say('say_photo_restored')],
            ),
            InteractionRule(
              when: UsingItem(_halfA),
              effects: [Say('say_photo_restored')],
            ),
            InteractionRule(effects: []),
          ],
        }),
        [
          'unknown item "photo_half_c"',
          'an item cannot be used on itself',
          'has no effects',
        ],
      );
    });
  });

  group('SceneBloc', () {
    const examineCard = InspectionDefinition(
      id: 'item:any',
      textKey: 'any',
      visual: SceneVisual(placeholderStyle: 'plain'),
    );

    Future<SceneBloc> startedWith(List<String> items) async {
      final stored = _carrying(items).withVisited('villa_exterior');
      final played = GameHarness(
        progressRepository: InMemoryProgressRepository(initial: stored),
      );
      addTearDown(played.dispose);
      final bloc = played.createBloc();
      addTearDown(bloc.close);
      await bloc.start();
      return bloc;
    }

    test('combining in the panel joins the halves', () async {
      final bloc = await startedWith([_halfA, _halfB]);

      bloc.add(const ItemsCombined(selected: _halfB, target: _halfA));
      await bloc.settle();

      expect(bloc.state.progress!.inventory, [_photo]);
    });

    test('combining is ignored while a panel is open', () async {
      final bloc = await startedWith([_halfA, _halfB]);
      bloc
        ..add(const InspectionRequested(examineCard))
        ..add(const ItemsCombined(selected: _halfB, target: _halfA));
      await bloc.settle();

      expect(bloc.state.progress!.inventory, [_halfA, _halfB]);
    });

    test('an examine card offers "Open" only for an item that can be '
        'opened', () async {
      final bloc = await startedWith([_halfA]);

      bloc.add(const InspectionRequested(examineCard, itemId: _halfA));
      await bloc.settle();
      expect(bloc.state.activeInspection, examineCard);
      expect(bloc.state.openableItemId, isNull);

      bloc
        ..add(const InspectionClosed())
        ..add(const InspectionRequested(examineCard));
      await bloc.settle();
      expect(bloc.state.openableItemId, isNull);

      // Opening an item that cannot be opened does nothing.
      bloc.add(const ItemOpened(_halfA));
      await bloc.settle();
      expect(bloc.state.activeInspection, examineCard);
    });

    test('"Open" on the card of an item that holds something: the card '
        'closes, then the rule runs', () async {
      final stored = const GameProgress(
        caseId: 'case01',
        chapterId: 'ch01',
        sceneStack: ['yard'],
      ).withVisited('yard').withItem(_envelope);
      final played = GameHarness(
        progressRepository: InMemoryProgressRepository(initial: stored),
        contentRepository: AssetSceneContentRepository(
          ContentAssetSource(
            FakeAssetBundle(
              _caseWithItems([
                _item(
                  _envelope,
                  interactions: [
                    {
                      'do': [
                        {'consumeItem': _envelope},
                        {'giveItem': _letter},
                      ],
                    },
                  ],
                ),
                _item(_letter),
              ]),
            ),
          ),
        ),
      );
      addTearDown(played.dispose);
      final bloc = played.createBloc();
      addTearDown(bloc.close);
      await bloc.start();

      bloc.add(const InspectionRequested(examineCard, itemId: _envelope));
      await bloc.settle();
      expect(bloc.state.openableItemId, _envelope);

      bloc.add(const ItemOpened(_envelope));
      await bloc.settle();
      expect(bloc.state.activeInspection, isNull);
      expect(bloc.state.openableItemId, isNull);
      expect(bloc.state.progress!.inventory, [_letter]);
    });
  });
}
