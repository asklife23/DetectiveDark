import 'package:detective_dark/features/progress/domain/entities/chat_log_entry.dart';
import 'package:detective_dark/features/progress/domain/entities/collected_note.dart';
import 'package:detective_dark/features/progress/domain/entities/game_progress.dart';

/// A progress that uses every field the save had in **format version 1**.
/// `test/fixtures/saves/save_v1.json` is this progress, written by the build
/// of that time; it must stay readable for ever.
const richProgressV1 = GameProgress(
  caseId: 'case01',
  chapterId: 'ch01',
  sceneStack: ['villa_exterior', 'statue_closeup'],
  inventory: ['brass_key', 'crowbar'],
  notes: [
    CollectedNote(noteId: 'torn_letter', addedAtUtcMs: 1700000000100),
    CollectedNote(
      noteId: 'person_pharmacist',
      addedAtUtcMs: 1700000000200,
      isRead: true,
      entries: [
        CollectedNoteEntry(entryId: 'alibi', addedAtUtcMs: 1700000000300),
        CollectedNoteEntry(entryId: 'lied', addedAtUtcMs: 1700000000400),
      ],
    ),
  ],
  flags: {'front_door_open', 'alarm_off'},
  hiddenHotspots: {'statue_closeup/key', 'villa_hall/crowbar'},
  visitedSceneIds: {'villa_exterior', 'statue_closeup'},
  chatLog: [
    ChatLogEntry(textKey: 'intro_line', sentAtUtcMs: 1700000000500),
    ChatLogEntry(
      sender: ChatSender.system,
      textKey: 'hint_header',
      params: {'step': '2'},
      sentAtUtcMs: 1700000000600,
    ),
  ],
  spokenLines: {'statue_first_look'},
  firedTriggers: {'both_witnesses_asked'},
  askedTopics: {'pharmacist/about_villa', 'barista/last_night'},
  playTimeSeconds: 754,
);

/// [richProgressV1] plus what format version 2 added (Phase 5.1): solved
/// puzzles and half-finished puzzle settings. `save_v2.json` is this one.
final GameProgress richProgressV2 = richProgressV1
    .withSolvedPuzzle('hall_strongbox')
    .withPuzzleState('demo_valves', const [1, 0, 3]);

/// A progress that uses **every** field of the save as it is today, for
/// tests that prove nothing is lost on the way to disk and back.
final GameProgress richProgress = richProgressV2;

/// The stored example saves: format version → the progress the file of
/// that version (`test/fixtures/saves/save_v<N>.json`) must decode to.
/// A new format version adds an entry and a file; old ones never change.
final savedExamples = <int, GameProgress>{
  1: richProgressV1,
  2: richProgressV2,
};
