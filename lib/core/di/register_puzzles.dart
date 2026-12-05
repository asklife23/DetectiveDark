import 'package:detective_dark/core/content/content_asset_source.dart';
import 'package:detective_dark/core/content/content_paths.dart';
import 'package:detective_dark/core/time/clock.dart';
import 'package:detective_dark/features/progress/domain/repositories/progress_repository.dart';
import 'package:detective_dark/features/puzzles/data/repositories/asset_puzzle_catalog_repository.dart';
import 'package:detective_dark/features/puzzles/domain/repositories/puzzle_catalog_repository.dart';
import 'package:detective_dark/features/puzzles/domain/usecases/report_wrong_attempt.dart';
import 'package:detective_dark/features/puzzles/domain/usecases/save_puzzle_state.dart';
import 'package:detective_dark/features/puzzles/domain/usecases/solve_puzzle.dart';
import 'package:detective_dark/features/puzzles/presentation/cubit/puzzle_cubit.dart';
import 'package:detective_dark/features/scene_engine/domain/repositories/scene_content_repository.dart';
import 'package:detective_dark/features/scene_engine/domain/services/effect_pipeline.dart';
import 'package:detective_dark/features/scene_engine/domain/services/rule_parser.dart';
import 'package:get_it/get_it.dart';

/// Puzzles (ADR 0020): the puzzle catalog, the use cases that change the
/// game (they write through the shared [EffectPipeline]) and the cubit of
/// the puzzle view.
///
/// Must run after `registerSceneEngine`: the catalog needs its
/// [RuleParser], the use cases its pipeline.
void registerPuzzles(GetIt getIt) {
  getIt
    ..registerLazySingleton<PuzzleCatalogRepository>(
      () => AssetPuzzleCatalogRepository(
        getIt<ContentAssetSource>(),
        getIt<RuleParser>(),
      ),
    )
    ..registerLazySingleton<SolvePuzzle>(
      () => SolvePuzzle(
        pipeline: getIt<EffectPipeline>(),
        clock: getIt<Clock>(),
      ),
    )
    ..registerLazySingleton<SavePuzzleState>(
      () => SavePuzzleState(
        pipeline: getIt<EffectPipeline>(),
        clock: getIt<Clock>(),
      ),
    )
    ..registerLazySingleton<ReportWrongAttempt>(
      () => ReportWrongAttempt(
        pipeline: getIt<EffectPipeline>(),
        clock: getIt<Clock>(),
      ),
    )
    ..registerFactory<PuzzleCubit>(
      () => PuzzleCubit(
        catalogRepository: getIt<PuzzleCatalogRepository>(),
        contentRepository: getIt<SceneContentRepository>(),
        progressRepository: getIt<ProgressRepository>(),
        solvePuzzle: getIt<SolvePuzzle>(),
        savePuzzleState: getIt<SavePuzzleState>(),
        reportWrongAttempt: getIt<ReportWrongAttempt>(),
        caseId: ContentPaths.defaultCaseId,
      ),
    );
}
