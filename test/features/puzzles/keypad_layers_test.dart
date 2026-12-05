import 'dart:ui';

import 'package:detective_dark/core/l10n/l10n.dart';
import 'package:detective_dark/core/theme/app_theme.dart';
import 'package:detective_dark/features/puzzles/domain/entities/keypad_puzzle.dart';
import 'package:detective_dark/features/puzzles/domain/usecases/report_wrong_attempt.dart';
import 'package:detective_dark/features/puzzles/domain/usecases/save_puzzle_state.dart';
import 'package:detective_dark/features/puzzles/domain/usecases/solve_puzzle.dart';
import 'package:detective_dark/features/puzzles/presentation/cubit/puzzle_cubit.dart';
import 'package:detective_dark/features/puzzles/presentation/widgets/keypad_layers.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/effect.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/normalized_rect.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/scene_visual.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/dialogue_fixtures.dart';
import '../../helpers/game_harness.dart';
import '../../helpers/puzzle_fixtures.dart';
import '../../helpers/slice_fixtures.dart';

/// A row of four keys and an enter key; the code is "12".
const _keypad = KeypadPuzzle(
  id: 'box_puzzle',
  visual: SceneVisual(placeholderStyle: 'plain'),
  keys: [
    KeypadKey(
      value: '1',
      rect: NormalizedRect(x: 0.1, y: 0.5, width: 0.15, height: 0.2),
    ),
    KeypadKey(
      value: '2',
      rect: NormalizedRect(x: 0.3, y: 0.5, width: 0.15, height: 0.2),
    ),
    KeypadKey(
      value: '9',
      rect: NormalizedRect(x: 0.5, y: 0.5, width: 0.15, height: 0.2),
    ),
    KeypadKey(
      value: KeypadPuzzle.enterValue,
      rect: NormalizedRect(x: 0.7, y: 0.5, width: 0.15, height: 0.2),
    ),
  ],
  displayRect: NormalizedRect(x: 0.3, y: 0.1, width: 0.4, height: 0.15),
  displayStyle: 'brass',
  solution: '12',
  keyLabelStyle: 'engraved',
  onSolved: [SetFlag('box_open')],
  wrongSay: Say('say_box_wrong'),
);

void main() {
  late GameHarness game;
  late PuzzleCubit cubit;

  setUp(() async {
    game = GameHarness();
    await game.progress.save(newGame);
    cubit = PuzzleCubit(
      catalogRepository: const FixedPuzzleCatalog([_keypad]),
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
  });

  tearDown(() async {
    await cubit.close();
    await game.dispose();
  });

  Future<void> pumpKeypad(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(640, 360)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(cubit.load);
    cubit.open('box_puzzle');
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BlocProvider.value(
          value: cubit,
          child: const Stack(
            fit: StackFit.expand,
            children: [
              KeypadDrawLayer(puzzle: _keypad),
              KeypadTapLayer(puzzle: _keypad),
            ],
          ),
        ),
      ),
    );
  }

  Finder key(String label) => find.descendant(
    of: find.byType(KeypadTapLayer),
    matching: find.bySemanticsLabel(label),
  );

  Future<void> press(
    WidgetTester tester,
    String label, {
    PointerDeviceKind? kind,
  }) async {
    await tester.tap(key(label), kind: kind ?? PointerDeviceKind.touch);
    await tester.runAsync(pumpEventQueue);
    await tester.pump();
  }

  testWidgets('a tap on a key types its digit on the display', (
    tester,
  ) async {
    await pumpKeypad(tester);
    expect(find.text('––'), findsOneWidget);

    await press(tester, '1');
    expect(find.text('1–'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the digits of the keys are written by the game', (
    tester,
  ) async {
    await pumpKeypad(tester);

    final labels = find.descendant(
      of: find.byType(KeypadDrawLayer),
      matching: find.byType(Text),
    );
    expect(
      [for (final text in tester.widgetList<Text>(labels)) text.data],
      ['1', '2', '9', '––'],
      reason: 'the enter key gets no label; the display comes last',
    );
  });

  testWidgets('a mouse click works like a touch', (tester) async {
    await pumpKeypad(tester);

    await press(tester, '2', kind: PointerDeviceKind.mouse);

    expect(find.text('2–'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a wrong code blinks, then the display is empty again', (
    tester,
  ) async {
    await pumpKeypad(tester);

    await press(tester, '9');
    await press(tester, '9');
    await press(tester, 'Enter');
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('99'), findsOneWidget, reason: 'the rejected code');
    expect(game.progress.current!.chatLog.single.textKey, 'say_box_wrong');

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('––'), findsOneWidget);
  });

  testWidgets('typing again ends the blinking at once', (tester) async {
    await pumpKeypad(tester);

    await press(tester, '9');
    await press(tester, '9');
    await press(tester, 'Enter');
    await press(tester, '1');

    expect(find.text('1–'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the right code solves the puzzle', (tester) async {
    await pumpKeypad(tester);

    await press(tester, '1');
    await press(tester, '2');
    await press(tester, 'Enter');

    expect(cubit.state.isOpen, isFalse);
    expect(game.progress.current!.hasSolved('box_puzzle'), isTrue);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('keys are buttons for screen readers; the display reads '
      'out the typed code', (tester) async {
    await pumpKeypad(tester);

    await press(tester, '1');

    expect(key('Enter'), findsOneWidget);
    expect(find.bySemanticsLabel('Display: 1'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });
}
