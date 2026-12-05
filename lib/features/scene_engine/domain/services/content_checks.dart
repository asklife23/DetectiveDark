import 'package:detective_dark/features/inventory/domain/entities/item_definition.dart';
import 'package:detective_dark/features/notebook/domain/entities/note_definition.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/case_content.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/condition.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/effect.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/normalized_rect.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/scene_visual.dart';
import 'package:detective_dark/features/scene_engine/domain/services/content_issue.dart';
import 'package:equatable/equatable.dart';

/// Names that exist in code and are only referenced by content.
class KnownStyleNames extends Equatable {
  const KnownStyleNames({
    required this.overlayStyles,
    required this.filterPresets,
    required this.placeholderStyles,
  });

  final Set<String> overlayStyles;
  final Set<String> filterPresets;
  final Set<String> placeholderStyles;

  @override
  List<Object?> get props => [overlayStyles, filterPresets, placeholderStyles];
}

/// The shared part of one content validation run: the checks every rule
/// needs (does this text exist, does this condition point at real things,
/// is this effect allowed here) and what must be remembered **across**
/// validators.
///
/// Scenes are checked by `ContentValidator`, conversations by the dialogue
/// feature's validator. Both write into one [ContentChecks], because some
/// rules span both: a flag set by a dialogue topic may be read by a
/// hotspot, a `first` line must be unique among `say` effects and
/// greetings together, and a text is "used" no matter who uses it. Call
/// [flagIssues] once every validator has run.
class ContentChecks {
  ContentChecks({
    required this.content,
    required this.items,
    required this.notes,
    required this.textKeysByLanguage,
    this.dialogueTopics = const {},
    this.puzzleIds = const {},
    Set<String>? usedTextKeys,
  }) : usedTextKeys = usedTextKeys ?? {};

  static const _insideNotOrAtLeast = 'inside not / atLeast';

  /// Absorbs floating point noise such as `0.76 + 0.11 = 0.8700000000000001`.
  static const _tolerance = 1e-9;

  final CaseContent content;
  final Map<String, ItemDefinition> items;
  final Map<String, NoteDefinition> notes;

  /// Language code → the text keys that exist in that language.
  final Map<String, Set<String>> textKeysByLanguage;

  /// The conversations that exist: dialogue ID → its topic IDs. Plain data
  /// instead of dialogue entities, so `scene_engine` does not depend on the
  /// dialogue feature (features must not depend on each other in a cycle).
  final Map<String, Set<String>> dialogueTopics;

  /// The puzzles that exist, as plain IDs (the scene engine does not
  /// depend on the puzzle feature).
  final Set<String> puzzleIds;

  /// Every text key the content refers to, collected while checking.
  final Set<String> usedTextKeys;

  /// The dialogues some `talk` effect opens, collected while checking.
  final talkedDialogueIds = <String>{};

  /// The puzzles some `openPuzzle` effect opens, collected while checking.
  final openedPuzzleIds = <String>{};

  final _issues = <ContentIssue>[];
  final _flagsRead = <String, String>{};
  final _flagsSet = <String>{};
  final _firstLines = <String, String>{};

  /// Everything found so far, by any validator.
  List<ContentIssue> get issues => List.unmodifiable(_issues);

  void add(String where, String message) =>
      _issues.add(ContentIssue(where, message));

  void warn(String where, String message) => _issues.add(
    ContentIssue(where, message, severity: ContentSeverity.warning),
  );

  /// [key] must exist in every supported language.
  void text(String where, String key) {
    usedTextKeys.add(key);
    textKeysByLanguage.forEach((language, keys) {
      if (!keys.contains(key)) add(where, 'missing text "$key" ($language)');
    });
  }

  void optionalText(String where, String? key) {
    if (key != null) text(where, key);
  }

  /// Checks what [condition] refers to and notes the flags it reads.
  ///
  /// [noUsingItem] names a place where `usingItem` is forbidden ("in a
  /// trigger"); null where it is allowed. Inside `not` and `atLeast` it is
  /// always forbidden, at any depth.
  void condition(String where, Condition condition, {String? noUsingItem}) {
    void inner(Condition c, {String? ban}) =>
        this.condition(where, c, noUsingItem: noUsingItem ?? ban);

    switch (condition) {
      case FlagSet(:final flag) || FlagNotSet(:final flag):
        _flagsRead.putIfAbsent(flag, () => where);
      case HasItem(:final itemId):
        if (!items.containsKey(itemId)) add(where, 'unknown item "$itemId"');
      case UsingItem(:final itemId):
        if (!items.containsKey(itemId)) add(where, 'unknown item "$itemId"');
        if (noUsingItem != null) {
          add(where, 'usingItem cannot be used $noUsingItem');
        }
      case HasNote(:final noteId):
        if (!notes.containsKey(noteId)) add(where, 'unknown note "$noteId"');
      case AllOf(:final conditions) || AnyOf(:final conditions):
        conditions.forEach(inner);
      case Not(condition: final negated):
        inner(negated, ban: _insideNotOrAtLeast);
      case AtLeast(:final count, :final conditions):
        if (count < 1 || count > conditions.length) {
          add(
            where,
            'atLeast count $count must be between 1 and '
            '${conditions.length}',
          );
        }
        for (final c in conditions) {
          inner(c, ban: _insideNotOrAtLeast);
        }
      case Visited(:final sceneId) || InScene(:final sceneId):
        if (!content.scenes.containsKey(sceneId)) {
          add(where, 'unknown scene "$sceneId"');
        }
      case HasAsked(:final dialogueId, :final topicId):
        final topics = dialogueTopics[dialogueId];
        if (topics == null) {
          add(where, 'unknown dialogue "$dialogueId"');
        } else if (!topics.contains(topicId)) {
          add(where, 'dialogue "$dialogueId" has no topic "$topicId"');
        }
      case HasSolved(:final puzzleId):
        if (!puzzleIds.contains(puzzleId)) {
          add(where, 'unknown puzzle "$puzzleId"');
        }
    }
  }

  /// Checks what [effect] refers to and notes the flag it sets.
  void effect(String where, Effect effect) {
    switch (effect) {
      case GoToScene(:final sceneId):
        if (!content.scenes.containsKey(sceneId)) {
          add(where, 'unknown scene "$sceneId"');
        }
      case GiveItem(:final itemId) || ConsumeItem(:final itemId):
        if (!items.containsKey(itemId)) add(where, 'unknown item "$itemId"');
      case AddNote(:final noteId):
        if (!notes.containsKey(noteId)) add(where, 'unknown note "$noteId"');
      case AddNoteEntry(:final noteId, :final entryId):
        final note = notes[noteId];
        if (note == null) {
          add(where, 'unknown note "$noteId"');
        } else if (note.entry(entryId) == null) {
          add(where, 'note "$noteId" has no entry "$entryId"');
        }
      case SetFlag(:final flag):
        _flagsSet.add(flag);
      case Say(:final messageKey, :final repeatKey):
        text(where, messageKey);
        if (repeatKey != null) {
          text(where, repeatKey);
          firstLine(where, messageKey);
        }
      case Inspect(:final inspectionId):
        if (!content.inspections.containsKey(inspectionId)) {
          add(where, 'unknown inspection "$inspectionId"');
        }
      case Talk(:final dialogueId):
        talkedDialogueIds.add(dialogueId);
        if (!dialogueTopics.containsKey(dialogueId)) {
          add(where, 'unknown dialogue "$dialogueId"');
        }
      case OpenPuzzle(:final puzzleId):
        openedPuzzleIds.add(puzzleId);
        if (!puzzleIds.contains(puzzleId)) {
          add(where, 'unknown puzzle "$puzzleId"');
        }
      case HideHotspot():
        break;
    }
  }

  /// A picture: its placeholder, filter preset and overlay text.
  void visual(String where, SceneVisual visual, KnownStyleNames styles) {
    if (!styles.placeholderStyles.contains(visual.placeholderStyle)) {
      add(where, 'unknown placeholder style "${visual.placeholderStyle}"');
    }
    final preset = visual.filterPreset;
    if (preset != null && !styles.filterPresets.contains(preset)) {
      add(where, 'unknown filter preset "$preset"');
    }
    overlays(where, visual.overlays, styles);
  }

  /// Overlay text of a visual or of an object in a scene.
  void overlays(
    String where,
    List<VisualOverlay> overlays,
    KnownStyleNames styles,
  ) {
    for (final overlay in overlays) {
      if (!overlay.rect.isValid) {
        add(where, 'overlay rect is outside 0–1 or empty');
      }
      switch (overlay) {
        case TextOverlay(:final textKey, :final style):
          text('$where / overlay', textKey);
          if (!styles.overlayStyles.contains(style)) {
            add(where, 'unknown overlay style "$style"');
          }
      }
    }
  }

  /// A place the player taps (a hotspot, a key or a piece of a puzzle): it
  /// must lie inside the picture and outside the strip along the bottom
  /// edge that the interface keeps for the detective message bar.
  void tapArea(
    String where,
    NormalizedRect rect, {
    required double reservedBottomStrip,
  }) {
    if (!rect.isValid) add(where, 'rect is outside 0–1 or empty');
    if (rect.bottom > 1 - reservedBottomStrip + _tolerance) {
      add(
        where,
        'reaches into the bottom strip kept for the message bar '
        '(bottom ${rect.bottom.toStringAsFixed(3)}, limit '
        '${(1 - reservedBottomStrip).toStringAsFixed(3)})',
      );
    }
  }

  /// Checks a list of effects of a place where only some kinds are
  /// [allowed] (`onFirstEnter`, a trigger, a dialogue topic). [allowedNames]
  /// is the list shown in the message.
  void restrictedEffects(
    String where,
    List<Effect> effects, {
    required bool Function(Effect effect) allowed,
    required String allowedNames,
  }) {
    for (final effect in effects) {
      if (!allowed(effect)) {
        add(
          where,
          '${effect.runtimeType} is not allowed here (only $allowedNames)',
        );
      }
      this.effect(where, effect);
    }
  }

  /// The `first` key of a two-form line (`say` first/then, a greeting) must
  /// be unique in the case: it is the key under which "already said" is
  /// saved, so a second use would start out as already spoken.
  void firstLine(String where, String key) {
    final earlier = _firstLines[key];
    if (earlier == null) {
      _firstLines[key] = where;
    } else {
      add(where, 'first line "$key" is already used at $earlier');
    }
  }

  /// A flag that is read but never set is almost always a typo. Call this
  /// last: every validator must have seen its `setFlag` effects first.
  ///
  /// Adds the issues to [issues] and returns them.
  List<ContentIssue> flagIssues() {
    final found = <ContentIssue>[];
    _flagsRead.forEach((flag, where) {
      if (!_flagsSet.contains(flag)) {
        found.add(ContentIssue(where, 'flag "$flag" is read but never set'));
      }
    });
    _issues.addAll(found);
    return found;
  }
}
