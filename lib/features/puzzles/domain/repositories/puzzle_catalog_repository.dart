import 'package:detective_dark/core/error/result.dart';
import 'package:detective_dark/features/puzzles/domain/entities/puzzle_definition.dart';

/// The puzzles of a case, by ID.
abstract interface class PuzzleCatalogRepository {
  Future<Result<Map<String, PuzzleDefinition>>> loadPuzzles(String caseId);
}
