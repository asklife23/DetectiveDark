import 'package:detective_dark/features/progress/domain/entities/chat_log_entry.dart';
import 'package:detective_dark/features/progress/domain/entities/collected_note.dart';
import 'package:equatable/equatable.dart';

/// Everything the game remembers about one playthrough.
///
/// It is immutable: every change returns a new copy (`withItem`,
/// `withFlag`, ...). A whole interaction is computed as one new
/// [GameProgress] and saved in one step, so a half-applied rule can never be
/// stored or drawn.
///
/// It holds only IDs, flags and keys, never texts (ADR 0003).
class GameProgress extends Equatable {
  const GameProgress({
    required this.caseId,
    required this.chapterId,
    required this.sceneStack,
    this.inventory = const [],
    this.notes = const [],
    this.flags = const {},
    this.hiddenHotspots = const {},
    this.visitedSceneIds = const {},
    this.chatLog = const [],
    this.spokenLines = const {},
    this.firedTriggers = const {},
    this.askedTopics = const {},
    this.solvedPuzzles = const {},
    this.puzzleStates = const {},
    this.playTimeSeconds = 0,
  });

  /// The chat log keeps only its newest entries, so a long playthrough
  /// cannot grow the save without bound (ADR 0013). The one constant.
  static const chatLogLimit = 200;

  final String caseId;
  final String chapterId;

  /// Navigation stack, root first: `[villa_exterior, statue_closeup]`.
  final List<String> sceneStack;

  /// Item IDs in the order they were picked up.
  final List<String> inventory;

  /// Collected notes in the order they were found.
  final List<CollectedNote> notes;

  final Set<String> flags;

  /// Permanently hidden hotspots, as [hotspotKey]s.
  final Set<String> hiddenHotspots;

  final Set<String> visitedSceneIds;

  /// The messages of the detective, oldest first; at most [chatLogLimit].
  /// It is a history for the player: **no game logic reads it**.
  final List<ChatLogEntry> chatLog;

  /// The `first` keys of two-form lines (`say` first/then, greetings) that
  /// have been spoken once. This, not [chatLog], decides which form plays.
  final Set<String> spokenLines;

  /// IDs of the triggers that have run. A trigger runs once (ADR 0014).
  final Set<String> firedTriggers;

  /// The dialogue topics the player has asked, as [topicKey]s (ADR 0016).
  /// The effects of a topic run only the first time it is asked.
  final Set<String> askedTopics;

  /// IDs of the puzzles the player has solved (ADR 0020). A solved puzzle
  /// stays solved and is not opened again.
  final Set<String> solvedPuzzles;

  /// Half-finished settings of puzzles that keep them (the direction of
  /// each piece): puzzle ID → one number per piece. What a number means is
  /// up to the puzzle type. The entry is removed when the puzzle is solved.
  final Map<String, List<int>> puzzleStates;

  final int playTimeSeconds;

  /// Hotspot IDs are unique only inside their scene, so a hidden hotspot is
  /// stored together with its scene.
  static String hotspotKey(String sceneId, String hotspotId) =>
      '$sceneId/$hotspotId';

  /// Topic IDs are unique only inside their dialogue, so an asked topic is
  /// stored together with its dialogue: `pharmacist/about_villa`.
  static String topicKey(String dialogueId, String topicId) =>
      '$dialogueId/$topicId';

  /// The scene the player is in. Null only for an empty stack.
  String? get currentSceneId => sceneStack.isEmpty ? null : sceneStack.last;

  int get unreadNoteCount => notes.where((note) => !note.isRead).length;

  bool hasItem(String itemId) => inventory.contains(itemId);

  bool hasNote(String noteId) => notes.any((note) => note.noteId == noteId);

  bool hasNoteEntry(String noteId, String entryId) =>
      notes.any((note) => note.noteId == noteId && note.hasEntry(entryId));

  bool hasFlag(String flag) => flags.contains(flag);

  bool hasVisited(String sceneId) => visitedSceneIds.contains(sceneId);

  bool hasSpoken(String lineKey) => spokenLines.contains(lineKey);

  bool hasFired(String triggerId) => firedTriggers.contains(triggerId);

  bool hasAsked(String dialogueId, String topicId) =>
      askedTopics.contains(topicKey(dialogueId, topicId));

  bool hasSolved(String puzzleId) => solvedPuzzles.contains(puzzleId);

  /// The stored setting of a puzzle; null when it has none.
  List<int>? puzzleState(String puzzleId) => puzzleStates[puzzleId];

  bool isHotspotHidden(String sceneId, String hotspotId) =>
      hiddenHotspots.contains(hotspotKey(sceneId, hotspotId));

  /// Adds the item at the end. No change if it is already there.
  GameProgress withItem(String itemId) =>
      hasItem(itemId) ? this : _copy(inventory: [...inventory, itemId]);

  GameProgress withoutItem(String itemId) => hasItem(itemId)
      ? _copy(inventory: [...inventory.where((id) => id != itemId)])
      : this;

  /// Adds the note at the end. No change if a note with that ID exists.
  GameProgress withNote(CollectedNote note) =>
      hasNote(note.noteId) ? this : _copy(notes: [...notes, note]);

  /// Adds a line to a collected note and makes that note unread again. No
  /// change if the note is not in the notebook or already has the line.
  GameProgress withNoteEntry(String noteId, CollectedNoteEntry entry) {
    if (!notes.any(
      (note) => note.noteId == noteId && !note.hasEntry(entry.entryId),
    )) {
      return this;
    }
    return _copy(
      notes: [
        for (final note in notes)
          if (note.noteId == noteId) note.withEntry(entry) else note,
      ],
    );
  }

  GameProgress withNoteRead(String noteId) {
    if (!notes.any((note) => note.noteId == noteId && !note.isRead)) {
      return this;
    }
    return _copy(
      notes: [
        for (final note in notes)
          if (note.noteId == noteId) note.markedRead() else note,
      ],
    );
  }

  GameProgress withFlag(String flag) =>
      hasFlag(flag) ? this : _copy(flags: {...flags, flag});

  GameProgress withHiddenHotspot(String sceneId, String hotspotId) =>
      isHotspotHidden(sceneId, hotspotId)
      ? this
      : _copy(
          hiddenHotspots: {...hiddenHotspots, hotspotKey(sceneId, hotspotId)},
        );

  GameProgress withSceneStack(List<String> stack) =>
      _copy(sceneStack: List.unmodifiable(stack));

  GameProgress withVisited(String sceneId) => hasVisited(sceneId)
      ? this
      : _copy(visitedSceneIds: {...visitedSceneIds, sceneId});

  /// Appends a message. Unlike the other changes this is not idempotent:
  /// the detective may say the same line twice. Beyond [chatLogLimit] the
  /// oldest entries are dropped.
  GameProgress withChatEntry(ChatLogEntry entry) {
    final log = [...chatLog, entry];
    return _copy(
      chatLog: log.length > chatLogLimit
          ? log.sublist(log.length - chatLogLimit)
          : log,
    );
  }

  /// Remembers that the two-form line [lineKey] was spoken. No change if it
  /// already was.
  GameProgress withSpokenLine(String lineKey) =>
      hasSpoken(lineKey) ? this : _copy(spokenLines: {...spokenLines, lineKey});

  /// Remembers that the trigger has run. No change if it already has.
  GameProgress withFiredTrigger(String triggerId) => hasFired(triggerId)
      ? this
      : _copy(firedTriggers: {...firedTriggers, triggerId});

  /// Remembers that the topic was asked. No change if it already was.
  GameProgress withAskedTopic(String dialogueId, String topicId) =>
      hasAsked(dialogueId, topicId)
      ? this
      : _copy(askedTopics: {...askedTopics, topicKey(dialogueId, topicId)});

  /// Marks the puzzle as solved and drops its half-finished setting. No
  /// change if it already was solved.
  GameProgress withSolvedPuzzle(String puzzleId) => hasSolved(puzzleId)
      ? this
      : _copy(
          solvedPuzzles: {...solvedPuzzles, puzzleId},
          puzzleStates: {
            for (final entry in puzzleStates.entries)
              if (entry.key != puzzleId) entry.key: entry.value,
          },
        );

  /// Stores the setting of an unsolved puzzle. No change for a solved
  /// puzzle or an equal setting.
  GameProgress withPuzzleState(String puzzleId, List<int> values) {
    final current = puzzleStates[puzzleId];
    if (hasSolved(puzzleId)) return this;
    if (current != null &&
        current.length == values.length &&
        Iterable<int>.generate(
          values.length,
        ).every((index) => current[index] == values[index])) {
      return this;
    }
    return _copy(
      puzzleStates: {...puzzleStates, puzzleId: List.unmodifiable(values)},
    );
  }

  /// The same progress with another play time. The play time is counted
  /// by the save, not by the game rules: it is stamped when the progress is
  /// written.
  GameProgress withPlayTime(int seconds) =>
      seconds == playTimeSeconds ? this : _copy(playTimeSeconds: seconds);

  GameProgress _copy({
    int? playTimeSeconds,
    List<String>? sceneStack,
    List<String>? inventory,
    List<CollectedNote>? notes,
    Set<String>? flags,
    Set<String>? hiddenHotspots,
    Set<String>? visitedSceneIds,
    List<ChatLogEntry>? chatLog,
    Set<String>? spokenLines,
    Set<String>? firedTriggers,
    Set<String>? askedTopics,
    Set<String>? solvedPuzzles,
    Map<String, List<int>>? puzzleStates,
  }) {
    return GameProgress(
      caseId: caseId,
      chapterId: chapterId,
      sceneStack: sceneStack ?? this.sceneStack,
      inventory: inventory ?? this.inventory,
      notes: notes ?? this.notes,
      flags: flags ?? this.flags,
      hiddenHotspots: hiddenHotspots ?? this.hiddenHotspots,
      visitedSceneIds: visitedSceneIds ?? this.visitedSceneIds,
      chatLog: chatLog ?? this.chatLog,
      spokenLines: spokenLines ?? this.spokenLines,
      firedTriggers: firedTriggers ?? this.firedTriggers,
      askedTopics: askedTopics ?? this.askedTopics,
      solvedPuzzles: solvedPuzzles ?? this.solvedPuzzles,
      puzzleStates: puzzleStates ?? this.puzzleStates,
      playTimeSeconds: playTimeSeconds ?? this.playTimeSeconds,
    );
  }

  @override
  List<Object?> get props => [
    caseId,
    chapterId,
    sceneStack,
    inventory,
    notes,
    flags,
    hiddenHotspots,
    visitedSceneIds,
    chatLog,
    spokenLines,
    firedTriggers,
    askedTopics,
    solvedPuzzles,
    puzzleStates,
    playTimeSeconds,
  ];
}
