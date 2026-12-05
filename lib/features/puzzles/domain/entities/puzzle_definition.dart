import 'package:detective_dark/features/scene_engine/domain/entities/effect.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/normalized_rect.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/scene_visual.dart';
import 'package:equatable/equatable.dart';

/// A puzzle: a close-up picture with places to tap on it (ADR 0020).
///
/// This is the part every puzzle shares. Each type (a keypad, a set of
/// pieces to turn) is a subclass that adds its own fields and says where
/// the player can tap.
abstract class PuzzleDefinition extends Equatable {
  const PuzzleDefinition({
    required this.id,
    required this.visual,
    this.onSolved = const [],
    this.wrongSay,
  });

  /// Unique inside the case.
  final String id;

  /// The close-up the puzzle is played on: the same shape as the picture
  /// of a scene, drawn through the same pipeline.
  final SceneVisual visual;

  /// What happens when the puzzle is solved. Only effects that change the
  /// progress (`say`, `setFlag`, `addNote`, `addNoteEntry`, `giveItem`).
  final List<Effect> onSolved;

  /// What the detective says after a wrong attempt; null for silence.
  /// A wrong attempt costs nothing.
  final Say? wrongSay;

  /// The name of the type in content (`"type": "keypad"`).
  String get type;

  /// Every place the player can tap, by a name for error messages
  /// (`key 7`, `piece v1`). They follow the rules of hotspots: inside the
  /// picture and outside the strip of the message bar.
  Map<String, NormalizedRect> get tapAreas;

  @override
  List<Object?> get props => [id, visual, onSolved, wrongSay];
}
