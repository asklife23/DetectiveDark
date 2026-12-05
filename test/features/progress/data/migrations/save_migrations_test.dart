import 'dart:convert';
import 'dart:io';

import 'package:detective_dark/features/progress/data/migrations/json_save_codec.dart';
import 'package:detective_dark/features/progress/data/migrations/save_migrations.dart';
import 'package:detective_dark/features/progress/data/migrations/save_migrator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/progress_fixtures.dart';
import '../../../../helpers/slice_fixtures.dart';

/// The real migrations of the save format, each tested on a real payload
/// of the version it starts from (`test/fixtures/saves/`).
void main() {
  Map<String, dynamic> example(int version) =>
      jsonDecode(
            File('test/fixtures/saves/save_v$version.json').readAsStringSync(),
          )
          as Map<String, dynamic>;

  test('the chain lists every migration, oldest first', () {
    expect(saveMigrations, [v1ToV2]);
    expect(const SaveMigrator().currentVersion, 2);
  });

  group('v1 → v2 (puzzle state, Phase 5.1)', () {
    test('adds empty puzzle fields and keeps everything else', () {
      final old = example(1);

      final migrated = v1ToV2(old);

      expect(migrated['solvedPuzzles'], isEmpty);
      expect(migrated['puzzleStates'], isEmpty);
      for (final key in old.keys) {
        expect(migrated[key], old[key], reason: key);
      }
    });

    test("a real version-1 save loads as today's progress with no puzzle "
        'solved', () {
      const codec = JsonSaveCodec();

      final loaded = codec.decode(jsonEncode(example(1))).valueOrNull!;

      expect(loaded, richProgressV1);
      expect(loaded.solvedPuzzles, isEmpty);
      expect(loaded.puzzleStates, isEmpty);
      // Written again, it is a save of the current version.
      expect(
        (jsonDecode(codec.encode(loaded)) as Map)['schemaVersion'],
        codec.version,
      );
    });
  });

  group('GameProgress puzzle state', () {
    test('withSolvedPuzzle is idempotent and drops the setting of that '
        'puzzle only', () {
      final progress = newGame
          .withPuzzleState('a', const [1, 2])
          .withPuzzleState('b', const [3])
          .withSolvedPuzzle('a');

      expect(progress.hasSolved('a'), isTrue);
      expect(progress.puzzleStates, {
        'b': [3],
      });
      expect(progress.withSolvedPuzzle('a'), same(progress));
    });

    test('withPuzzleState replaces the setting; an equal one changes '
        'nothing; a solved puzzle keeps none', () {
      final first = newGame.withPuzzleState('a', const [1, 2]);

      expect(first.puzzleState('a'), [1, 2]);
      expect(first.withPuzzleState('a', const [1, 2]), same(first));
      expect(first.withPuzzleState('a', const [2, 2]).puzzleState('a'), [
        2,
        2,
      ]);
      expect(
        newGame.withSolvedPuzzle('a').withPuzzleState('a', const [
          1,
        ]).puzzleStates,
        isEmpty,
      );
      expect(newGame.puzzleState('a'), isNull);
    });

    test('two progresses with the same puzzle state are equal', () {
      expect(
        newGame.withPuzzleState('a', const [1, 2]),
        newGame.withPuzzleState('a', const [1, 2]),
      );
      expect(
        newGame.withPuzzleState('a', const [1, 2]),
        isNot(newGame.withPuzzleState('a', const [2, 1])),
      );
    });
  });
}
