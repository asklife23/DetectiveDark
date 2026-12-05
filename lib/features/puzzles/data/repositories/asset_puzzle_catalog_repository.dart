import 'package:detective_dark/core/content/case_manifest.dart';
import 'package:detective_dark/core/content/content_asset_source.dart';
import 'package:detective_dark/core/content/content_loading.dart';
import 'package:detective_dark/core/content/content_paths.dart';
import 'package:detective_dark/core/error/result.dart';
import 'package:detective_dark/features/puzzles/data/models/puzzle_parsing.dart';
import 'package:detective_dark/features/puzzles/domain/entities/puzzle_definition.dart';
import 'package:detective_dark/features/puzzles/domain/repositories/puzzle_catalog_repository.dart';
import 'package:detective_dark/features/scene_engine/domain/services/rule_parser.dart';

/// Loads the puzzles from the puzzle files of every chapter
/// (`puzzles.json` or `puzzles/*.json`, both optional).
///
/// Pictures and effects inside a puzzle are parsed by the [RuleParser] it
/// is given (the scene engine's codecs, handed over by dependency
/// injection).
class AssetPuzzleCatalogRepository implements PuzzleCatalogRepository {
  const AssetPuzzleCatalogRepository(
    this._source,
    this._rules, {
    this.types = puzzleTypeParsers,
    this.chapterLimit,
  });

  final ContentAssetSource _source;
  final RuleParser _rules;

  /// The puzzle types this repository can read.
  final Map<String, PuzzleTypeParser> types;

  /// Loads only the first N chapters (content validation per prefix).
  final int? chapterLimit;

  @override
  Future<Result<Map<String, PuzzleDefinition>>> loadPuzzles(String caseId) {
    return guardContent(() async {
      final manifest = await CaseManifest.read(
        _source,
        caseId,
        chapterLimit: chapterLimit,
      );
      final puzzles = <String, PuzzleDefinition>{};

      for (final chapter in manifest.chapters) {
        final files = await readChapterFiles(
          _source,
          chapter,
          ContentType.puzzles,
          (json) => PuzzleParsing.parseFile(json, _rules, types),
        );
        for (final (file, entities) in files) {
          mergeUnique(
            puzzles,
            entities.map((puzzle) => MapEntry(puzzle.id, puzzle)),
            file: file,
            kind: 'puzzle',
          );
        }
      }

      return Map.unmodifiable(puzzles);
    });
  }
}
