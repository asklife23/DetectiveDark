import 'package:detective_dark/features/progress/domain/entities/game_progress.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/condition.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/effect.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/hotspot_definition.dart';
import 'package:detective_dark/features/scene_engine/domain/services/condition_evaluator.dart';
import 'package:equatable/equatable.dart';

/// What a tap on a hotspot (or on an item, ADR 0024) leads to.
class ResolvedInteraction extends Equatable {
  const ResolvedInteraction({
    required this.effects,
    this.usedItemId,
    this.shownItemId,
  });

  /// Nothing happens.
  static const none = ResolvedInteraction(effects: []);

  /// The effects to apply, in order. Empty when no rule matched.
  final List<Effect> effects;

  /// The selected item, when a rule accepted it.
  final String? usedItemId;

  /// The selected item, when the tap opens a conversation instead: the
  /// item is shown to the character (ADR 0016). It was not *used*.
  final String? shownItemId;

  @override
  List<Object?> get props => [effects, usedItemId, shownItemId];
}

/// Decides which of a list of rules runs: the rules of a tapped hotspot,
/// or the rules written in an item (combining, opening; ADR 0024). Pure
/// Dart, no state.
///
/// - Rules are read top to bottom; the first rule whose condition holds
///   runs.
/// - With an item selected, only rules that ask for that item
///   ([UsingItem] somewhere in their condition) are candidates. If none of
///   them holds, the detective gives the generic reaction and nothing else
///   happens: a wrong item never triggers the normal interaction.
/// - **The one exception is a character.** If no item rule took the item
///   and the rule that would run without an item contains a `talk`, that
///   rule runs and the item is handed on as [ResolvedInteraction
///   .shownItemId]: the conversation opens and the item is shown. So a
///   character needs no `usingItem` rule per item; an explicit one still
///   comes first.
/// - Without an item selected, [UsingItem] is always false.
class InteractionResolver {
  const InteractionResolver({this._evaluator = const ConditionEvaluator()});

  /// Text key of the reaction to an item that has no use here.
  static const genericItemNoEffectKey = 'generic_item_no_effect';

  final ConditionEvaluator _evaluator;

  /// [rules] in content order (`hotspot.interactions`,
  /// `CaseContent.rulesOfItem`).
  ResolvedInteraction resolve(
    List<InteractionRule> rules,
    GameProgress progress, {
    String? usingItemId,
  }) {
    if (usingItemId == null) return _withoutItem(rules, progress);

    for (final rule in rules) {
      final condition = rule.when;
      if (condition == null || !_asksFor(condition, usingItemId)) continue;
      if (_evaluator.evaluate(condition, progress, usingItemId: usingItemId)) {
        return ResolvedInteraction(
          effects: rule.effects,
          usedItemId: usingItemId,
        );
      }
    }

    // No item rule took the item. A character takes a look at it.
    final plain = _withoutItem(rules, progress);
    if (plain.effects.any((effect) => effect is Talk)) {
      return ResolvedInteraction(
        effects: plain.effects,
        shownItemId: usingItemId,
      );
    }
    return const ResolvedInteraction(effects: [Say(genericItemNoEffectKey)]);
  }

  /// The first rule whose condition holds for a tap without an item.
  ResolvedInteraction _withoutItem(
    List<InteractionRule> rules,
    GameProgress progress,
  ) {
    for (final rule in rules) {
      if (_evaluator.holds(rule.when, progress)) {
        return ResolvedInteraction(effects: rule.effects);
      }
    }
    return ResolvedInteraction.none;
  }

  bool _asksFor(Condition condition, String itemId) => switch (condition) {
    UsingItem(itemId: final asked) => asked == itemId,
    AllOf(:final conditions) ||
    AnyOf(:final conditions) => conditions.any((c) => _asksFor(c, itemId)),
    // `usingItem` is forbidden inside `not` and `atLeast` (the validator
    // rejects it), so those are never item rules.
    FlagSet() ||
    FlagNotSet() ||
    HasItem() ||
    HasNote() ||
    Not() ||
    AtLeast() ||
    Visited() ||
    InScene() ||
    HasAsked() ||
    HasSolved() => false,
  };
}
