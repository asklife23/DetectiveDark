import 'package:equatable/equatable.dart';

/// A question about the state of the game, answered with yes or no.
///
/// Conditions guard interaction rules (`when`), hotspot visibility
/// (`visibleWhen`) and visual variants. The class is `sealed`: the evaluator
/// must handle every kind, and adding a kind is an architecture decision
/// (ADR first).
sealed class Condition extends Equatable {
  const Condition();
}

/// True when [flag] has been set.
final class FlagSet extends Condition {
  const FlagSet(this.flag);

  final String flag;

  @override
  List<Object?> get props => [flag];
}

/// True while [flag] has not been set.
final class FlagNotSet extends Condition {
  const FlagNotSet(this.flag);

  final String flag;

  @override
  List<Object?> get props => [flag];
}

/// True while the item is in the inventory.
final class HasItem extends Condition {
  const HasItem(this.itemId);

  final String itemId;

  @override
  List<Object?> get props => [itemId];
}

/// True when the player tapped with exactly this item selected.
final class UsingItem extends Condition {
  const UsingItem(this.itemId);

  final String itemId;

  @override
  List<Object?> get props => [itemId];
}

/// True when the note is in the notebook.
final class HasNote extends Condition {
  const HasNote(this.noteId);

  final String noteId;

  @override
  List<Object?> get props => [noteId];
}

/// True when every condition in [conditions] is true.
final class AllOf extends Condition {
  const AllOf(this.conditions);

  final List<Condition> conditions;

  @override
  List<Object?> get props => [conditions];
}

/// True when at least one condition in [conditions] is true.
final class AnyOf extends Condition {
  const AnyOf(this.conditions);

  final List<Condition> conditions;

  @override
  List<Object?> get props => [conditions];
}

/// True when [condition] is false.
///
/// `usingItem` is not allowed inside (the content validator rejects it):
/// "tapped with anything but the key" is not a rule the game has.
final class Not extends Condition {
  const Not(this.condition);

  final Condition condition;

  @override
  List<Object?> get props => [condition];
}

/// True when at least [count] of [conditions] are true ("two of these
/// three clues").
final class AtLeast extends Condition {
  const AtLeast(this.count, this.conditions);

  final int count;
  final List<Condition> conditions;

  @override
  List<Object?> get props => [count, conditions];
}

/// True once the player has been in the scene.
final class Visited extends Condition {
  const Visited(this.sceneId);

  final String sceneId;

  @override
  List<Object?> get props => [sceneId];
}

/// True while the scene is the one on screen: the top of the navigation
/// stack. Scenes further down the stack do not count.
final class InScene extends Condition {
  const InScene(this.sceneId);

  final String sceneId;

  @override
  List<Object?> get props => [sceneId];
}

/// True once the player has asked the topic of a conversation (ADR 0016).
/// Written `{"topicAsked": "dialogueId/topicId"}` in content.
///
/// It carries plain IDs: the scene engine knows nothing else about
/// conversations (the dialogue feature depends on it, not the other way
/// round).
final class HasAsked extends Condition {
  const HasAsked({required this.dialogueId, required this.topicId});

  final String dialogueId;
  final String topicId;

  @override
  List<Object?> get props => [dialogueId, topicId];
}

/// True once the puzzle is solved (ADR 0020). Written
/// `{"puzzleSolved": "id"}` in content. (`PuzzleSolved` is the event.)
final class HasSolved extends Condition {
  const HasSolved(this.puzzleId);

  final String puzzleId;

  @override
  List<Object?> get props => [puzzleId];
}
