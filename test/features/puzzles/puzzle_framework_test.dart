import 'package:bloc_test/bloc_test.dart';
import 'package:detective_dark/core/content/content_asset_source.dart';
import 'package:detective_dark/core/error/failure.dart';
import 'package:detective_dark/core/events/game_event.dart';
import 'package:detective_dark/features/progress/domain/entities/game_progress.dart';
import 'package:detective_dark/features/puzzles/data/repositories/asset_puzzle_catalog_repository.dart';
import 'package:detective_dark/features/puzzles/domain/usecases/report_wrong_attempt.dart';
import 'package:detective_dark/features/puzzles/domain/usecases/save_puzzle_state.dart';
import 'package:detective_dark/features/puzzles/domain/usecases/solve_puzzle.dart';
import 'package:detective_dark/features/puzzles/presentation/cubit/puzzle_cubit.dart';
import 'package:detective_dark/features/scene_engine/data/models/codec_rule_parser.dart';
import 'package:detective_dark/features/scene_engine/data/repositories/asset_scene_content_repository.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/condition.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/effect.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/trigger_definition.dart';
import 'package:detective_dark/features/scene_engine/presentation/bloc/scene_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/dialogue_fixtures.dart';
import '../../helpers/fake_asset_bundle.dart';
import '../../helpers/game_harness.dart';
import '../../helpers/puzzle_fixtures.dart';
import '../../helpers/slice_fixtures.dart';

const _sawInside = TriggerDefinition(
  id: 'box_was_opened',
  when: HasSolved('box_puzzle'),
  effects: [SetFlag('saw_inside')],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late GameHarness game;
  late List<GameProgress> saves;

  SolvePuzzle solvePuzzle() =>
      SolvePuzzle(pipeline: game.pipeline, clock: GameHarness.clock);

  /// A cubit wired to [on] (the shared harness by default): its use cases
  /// save through the same repository the cubit reads.
  PuzzleCubit cubitWith({
    GameHarness? on,
    List<TriggerDefinition> triggers = const [_sawInside],
  }) {
    final harness = on ?? game;
    return PuzzleCubit(
      catalogRepository: const FixedPuzzleCatalog([boxPuzzle]),
      contentRepository: FixedSceneContent(triggers: triggers),
      progressRepository: harness.progress,
      solvePuzzle: SolvePuzzle(
        pipeline: harness.pipeline,
        clock: GameHarness.clock,
      ),
      savePuzzleState: SavePuzzleState(
        pipeline: harness.pipeline,
        clock: GameHarness.clock,
      ),
      reportWrongAttempt: ReportWrongAttempt(
        pipeline: harness.pipeline,
        clock: GameHarness.clock,
      ),
      caseId: 'case01',
    );
  }

  setUp(() async {
    game = GameHarness();
    saves = [];
    game.progress.watch().listen(saves.add);
    await game.progress.save(newGame);
    await pumpEventQueue();
    saves.clear();
  });

  tearDown(() => game.dispose());

  group('SolvePuzzle', () {
    test('the solved mark, onSolved and the triggers are one save; the '
        'event comes first', () async {
      final result = await solvePuzzle()(
        puzzle: boxPuzzle,
        progress: newGame,
        triggers: const [_sawInside],
      );
      await pumpEventQueue();

      final progress = result.valueOrNull!.progress;
      expect(progress.hasSolved('box_puzzle'), isTrue);
      expect(progress.flags, {'box_open', 'saw_inside'});
      expect(progress.chatLog.single.textKey, 'say_box_open');
      expect(saves, [progress]);
      expect(game.events, const [
        PuzzleSolved('box_puzzle'),
        DetectiveSaid('say_box_open'),
      ]);
    });

    test('a puzzle is solved once: the second call changes and announces '
        'nothing', () async {
      final solved = newGame.withSolvedPuzzle('box_puzzle');
      await game.progress.save(solved);
      await pumpEventQueue();
      saves.clear();

      final result = await solvePuzzle()(
        puzzle: boxPuzzle,
        progress: solved,
        triggers: const [],
      );
      await pumpEventQueue();

      expect(result.valueOrNull!.progress, solved);
      expect(saves, isEmpty);
      expect(game.events, isEmpty);
    });

    test('solving drops the half-finished setting', () async {
      final result = await solvePuzzle()(
        puzzle: boxPuzzle,
        progress: newGame.withPuzzleState('box_puzzle', const [1, 2]),
        triggers: const [],
      );

      expect(result.valueOrNull!.progress.puzzleStates, isEmpty);
    });

    test('when the save fails nothing is announced', () async {
      final failing = FailingProgressRepository(stored: newGame);
      final broken = GameHarness(progressRepository: failing);

      final result = await SolvePuzzle(
        pipeline: broken.pipeline,
        clock: GameHarness.clock,
      )(puzzle: boxPuzzle, progress: newGame, triggers: const []);
      await pumpEventQueue();

      expect(result.failureOrNull, isA<StorageFailure>());
      expect(failing.saveCalls, 1);
      expect(broken.events, isEmpty);
      await broken.dispose();
    });
  });

  group('SavePuzzleState', () {
    late SavePuzzleState save;

    setUp(() {
      save = SavePuzzleState(pipeline: game.pipeline, clock: GameHarness.clock);
    });

    test('stores the setting through the pipeline', () async {
      final result = await save(
        puzzle: boxPuzzle,
        values: const [2, 0],
        progress: newGame,
        triggers: const [],
      );
      await pumpEventQueue();

      expect(result.valueOrNull!.progress.puzzleState('box_puzzle'), [2, 0]);
      expect(saves, hasLength(1));
      expect(game.events, isEmpty);
    });

    test('an unchanged setting is not saved again', () async {
      final stored = newGame.withPuzzleState('box_puzzle', const [2, 0]);
      await game.progress.save(stored);
      await pumpEventQueue();
      saves.clear();

      await save(
        puzzle: boxPuzzle,
        values: const [2, 0],
        progress: stored,
        triggers: const [],
      );
      await pumpEventQueue();

      expect(saves, isEmpty);
    });
  });

  group('ReportWrongAttempt', () {
    test('the detective says the wrongSay line; nothing else '
        'changes', () async {
      final result =
          await ReportWrongAttempt(
            pipeline: game.pipeline,
            clock: GameHarness.clock,
          )(
            puzzle: boxPuzzle,
            progress: newGame,
            triggers: const [_sawInside],
          );

      await pumpEventQueue();

      final progress = result.valueOrNull!.progress;
      expect(progress.chatLog.single.textKey, 'say_box_wrong');
      expect(progress.solvedPuzzles, isEmpty);
      expect(progress.flags, isEmpty);
      expect(game.events, const [DetectiveSaid('say_box_wrong')]);
    });

    test('a puzzle without wrongSay stays silent and saves '
        'nothing', () async {
      await ReportWrongAttempt(
        pipeline: game.pipeline,
        clock: GameHarness.clock,
      )(
        puzzle: const SwitchPuzzle(id: 'quiet'),
        progress: newGame,
        triggers: const [],
      );
      await pumpEventQueue();

      expect(saves, isEmpty);
      expect(game.events, isEmpty);
    });
  });

  group('PuzzleCubit', () {
    blocTest<PuzzleCubit, PuzzleState>(
      'open shows the puzzle, leave closes it; nothing is saved',
      build: cubitWith,
      act: (cubit) async {
        await cubit.load();
        cubit
          ..open('box_puzzle')
          ..leave();
      },
      expect: () => const [PuzzleState(puzzle: boxPuzzle), PuzzleState()],
      verify: (_) => expect(saves, isEmpty),
    );

    blocTest<PuzzleCubit, PuzzleState>(
      'an unknown puzzle stays closed',
      build: cubitWith,
      act: (cubit) async {
        await cubit.load();
        cubit.open('no_such_puzzle');
      },
      expect: () => const <PuzzleState>[],
    );

    blocTest<PuzzleCubit, PuzzleState>(
      'a solved puzzle is not opened again',
      setUp: () => game.progress.save(newGame.withSolvedPuzzle('box_puzzle')),
      build: cubitWith,
      act: (cubit) async {
        await cubit.load();
        cubit.open('box_puzzle');
      },
      expect: () => const <PuzzleState>[],
    );

    blocTest<PuzzleCubit, PuzzleState>(
      'solve marks the puzzle, runs the triggers of the case and closes '
      'the view',
      build: cubitWith,
      act: (cubit) async {
        await cubit.load();
        cubit.open('box_puzzle');
        await cubit.solve();
      },
      expect: () => const [PuzzleState(puzzle: boxPuzzle), PuzzleState()],
      verify: (_) {
        final progress = game.progress.current!;
        expect(progress.hasSolved('box_puzzle'), isTrue);
        expect(progress.flags, {'box_open', 'saw_inside'});
      },
    );

    blocTest<PuzzleCubit, PuzzleState>(
      'a wrong attempt keeps the view open and lets the detective comment',
      build: cubitWith,
      act: (cubit) async {
        await cubit.load();
        cubit.open('box_puzzle');
        await cubit.wrongAttempt();
      },
      expect: () => const [PuzzleState(puzzle: boxPuzzle)],
      verify: (_) => expect(
        game.progress.current!.chatLog.single.textKey,
        'say_box_wrong',
      ),
    );

    blocTest<PuzzleCubit, PuzzleState>(
      'saveValues stores the setting; storedValues reads it back',
      build: cubitWith,
      act: (cubit) async {
        await cubit.load();
        cubit.open('box_puzzle');
        await cubit.saveValues(const [3, 1]);
      },
      verify: (cubit) => expect(cubit.storedValues, [3, 1]),
    );

    late GameHarness broken;
    blocTest<PuzzleCubit, PuzzleState>(
      'when the save fails the view stays open and the error is reported',
      setUp: () => broken = GameHarness(
        progressRepository: FailingProgressRepository(stored: newGame),
      ),
      build: () => cubitWith(on: broken),
      act: (cubit) async {
        await cubit.load();
        cubit.open('box_puzzle');
        await cubit.solve();
      },
      expect: () => const [PuzzleState(puzzle: boxPuzzle)],
      errors: () => [isA<StorageFailure>()],
      tearDown: () => broken.dispose(),
    );
  });

  group('end to end, without widgets (a made-up puzzle type)', () {
    test('hotspot opens the puzzle → solved in one save with onSolved and '
        'the trigger → the hotspot no longer opens it', () async {
      final source = ContentAssetSource(FakeAssetBundle(puzzleCaseFiles()));
      final played = GameHarness(
        contentRepository: AssetSceneContentRepository(source),
      );
      final bloc = played.createBloc();
      final cubit = PuzzleCubit(
        catalogRepository: AssetPuzzleCatalogRepository(
          source,
          const CodecRuleParser(),
          types: testPuzzleTypes,
        ),
        contentRepository: played.content,
        progressRepository: played.progress,
        solvePuzzle: SolvePuzzle(
          pipeline: played.pipeline,
          clock: GameHarness.clock,
        ),
        savePuzzleState: SavePuzzleState(
          pipeline: played.pipeline,
          clock: GameHarness.clock,
        ),
        reportWrongAttempt: ReportWrongAttempt(
          pipeline: played.pipeline,
          clock: GameHarness.clock,
        ),
        caseId: 'case01',
      );
      await bloc.start();
      await cubit.load();

      await bloc.tap('box');
      expect(bloc.state.activePuzzleId, 'box_puzzle');
      expect(bloc.state.acceptsTaps, isFalse);
      expect(bloc.state.showsBack, isTrue, reason: 'even in a main scene');

      // A tap on the scene under the puzzle does nothing.
      await bloc.tap('box');
      expect(played.progress.current!.chatLog, isEmpty);

      final written = <GameProgress>[];
      played.progress.watch().listen(written.add);
      // Watching first replays the current progress; only new saves count.
      await pumpEventQueue();
      written.clear();
      cubit.open(bloc.state.activePuzzleId!);
      await cubit.solve();
      bloc.add(const PuzzleClosed());
      await bloc.settle();

      expect(written, hasLength(1), reason: 'one save for everything');
      expect(written.single.hasSolved('box_puzzle'), isTrue);
      expect(written.single.flags, {'box_open', 'saw_inside'});
      expect(written.single.hasFired('box_was_opened'), isTrue);
      expect(bloc.state.activePuzzleId, isNull);

      await bloc.tap('box');
      expect(bloc.state.activePuzzleId, isNull);
      expect(played.progress.current!.chatLog.last.textKey, 'say_box_empty');

      await bloc.close();
      await cubit.close();
      await played.dispose();
    });

    test('Back closes the puzzle and leaves the scene alone', () async {
      final source = ContentAssetSource(FakeAssetBundle(puzzleCaseFiles()));
      final played = GameHarness(
        contentRepository: AssetSceneContentRepository(source),
      );
      final bloc = played.createBloc();
      await bloc.start();

      await bloc.tap('box');
      await bloc.back();

      expect(bloc.state.activePuzzleId, isNull);
      expect(bloc.sceneId, 'yard');
      expect(bloc.state.acceptsTaps, isTrue);

      await bloc.close();
      await played.dispose();
    });
  });
}
