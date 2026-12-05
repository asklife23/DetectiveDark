import 'package:detective_dark/core/theme/app_durations.dart';
import 'package:detective_dark/features/puzzles/domain/entities/puzzle_definition.dart';
import 'package:detective_dark/features/puzzles/presentation/cubit/puzzle_cubit.dart';
import 'package:detective_dark/features/puzzles/presentation/widgets/puzzle_layers.dart';
import 'package:detective_dark/features/scene_engine/presentation/bloc/scene_bloc.dart';
import 'package:detective_dark/features/scene_engine/presentation/widgets/scene_viewport.dart';
import 'package:detective_dark/features/scene_engine/presentation/widgets/scene_visual_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Shows the open puzzle over the scene (ADR 0020).
///
/// A puzzle is not a panel: it is a close-up picture that covers the scene
/// area and is drawn through the same pipeline as a scene (background →
/// overlays → what the puzzle draws → noir filter), with the places to tap
/// on top. The message bar and the Back button are laid out above this
/// widget, so the detective can still comment and Back leaves the puzzle.
///
/// It lives in `app/` because it joins features: which puzzle is open is
/// part of the scene bloc's state, the picture pipeline belongs to the
/// scene engine and the puzzle itself to `puzzles`.
class ScenePuzzleArea extends StatelessWidget {
  const ScenePuzzleArea({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        // The scene bloc says which puzzle is open; the puzzle cubit runs it.
        BlocListener<SceneBloc, SceneState>(
          listenWhen: (previous, current) =>
              previous.activePuzzleId != current.activePuzzleId,
          listener: (context, state) {
            final cubit = context.read<PuzzleCubit>();
            final puzzleId = state.activePuzzleId;
            if (puzzleId == null) {
              cubit.leave();
              return;
            }
            cubit.open(puzzleId);
            // A puzzle the content does not have: do not leave the scene
            // locked under a view that never appeared.
            if (!cubit.state.isOpen) {
              context.read<SceneBloc>().add(const PuzzleClosed());
            }
          },
        ),
        // The cubit closes the view by itself when the puzzle is solved.
        BlocListener<PuzzleCubit, PuzzleState>(
          listenWhen: (previous, current) => previous.isOpen && !current.isOpen,
          listener: (context, _) =>
              context.read<SceneBloc>().add(const PuzzleClosed()),
        ),
      ],
      child: BlocSelector<PuzzleCubit, PuzzleState, PuzzleDefinition?>(
        selector: (state) => state.puzzle,
        builder: (context, puzzle) => AnimatedSwitcher(
          duration: AppDurations.sceneFadeOut,
          child: puzzle == null
              ? const SizedBox.shrink()
              : _PuzzleView(key: ValueKey(puzzle.id), puzzle: puzzle),
        ),
      ),
    );
  }
}

class _PuzzleView extends StatelessWidget {
  const _PuzzleView({required this.puzzle, super.key});

  final PuzzleDefinition puzzle;

  @override
  Widget build(BuildContext context) {
    // The scene below can neither be tapped nor read by a screen reader
    // while the puzzle covers it.
    return BlockSemantics(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {},
        child: SceneViewport(
          child: Stack(
            fit: StackFit.expand,
            children: [
              SceneVisualView(
                visual: puzzle.visual,
                underFilter: PuzzleDrawLayer(puzzle: puzzle),
              ),
              PuzzleTapLayer(puzzle: puzzle),
            ],
          ),
        ),
      ),
    );
  }
}
