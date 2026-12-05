// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'DetectiveDark';

  @override
  String get backTooltip => 'Back';

  @override
  String get closeTooltip => 'Close';

  @override
  String get exitHint => 'Press back again to leave the game.';

  @override
  String get gameLoadFailed => 'The case files could not be opened.';

  @override
  String get retryButton => 'Try again';

  @override
  String get saveTooNewTitle =>
      'This saved case comes from a newer version of the game.';

  @override
  String get saveTooNewBody =>
      'Update the game to continue. Your progress is safe.';

  @override
  String get saveCorruptTitle => 'Your saved case could not be read.';

  @override
  String get saveCorruptBody =>
      'It was set aside, not deleted. You can start a new case.';

  @override
  String get newGameButton => 'New game';

  @override
  String get inventoryLabel => 'Inventory';

  @override
  String get inventoryEmpty => 'Nothing yet';

  @override
  String get notebookTooltip => 'Notebook';

  @override
  String get notebookTabDocuments => 'Documents';

  @override
  String get notebookTabObservations => 'Observations';

  @override
  String get notebookTabPeople => 'People';

  @override
  String get notebookEmptyDocuments =>
      'No papers yet. Somebody always leaves something behind.';

  @override
  String get notebookEmptyObservations =>
      'Nothing worth writing down. Not yet.';

  @override
  String get notebookEmptyPeople => 'No names. Only shadows, so far.';

  @override
  String get notebookSelectHint => 'Pick a note to read it.';

  @override
  String get dialogueTopicNew => 'new';

  @override
  String get dialogueTopicAsked => 'asked';

  @override
  String get dialogueContinueHint => 'Tap to continue';

  @override
  String get dialogueNoTopics => 'Nothing to ask. Not yet.';

  @override
  String get dialogueShowEvidence => 'Show evidence';

  @override
  String get notebookShowButton => 'Show';

  @override
  String get notebookPickEvidenceHint => 'Pick the note to show.';

  @override
  String get chatTooltip => 'Thoughts';

  @override
  String get chatHistoryEmpty => 'Nothing on my mind yet.';

  @override
  String get debugHotspotsTooltip => 'Show hotspots';

  @override
  String get devMenuTooltip => 'Developer menu';

  @override
  String get devMenuTitle => 'Developer menu';

  @override
  String get devMenuTabScenes => 'Scenes';

  @override
  String get devMenuTabItems => 'Items';

  @override
  String get devMenuTabNotes => 'Notes';

  @override
  String get devMenuTabFlags => 'Flags';

  @override
  String get devMenuTabPuzzles => 'Puzzles';

  @override
  String get devMenuTabPresets => 'Presets';

  @override
  String get devMenuReset => 'Reset progress';

  @override
  String get devMenuNoPresets => 'This build contains no presets.';

  @override
  String get devMenuActionFailed => 'That did not work. See the log.';

  @override
  String get devMenuCopySave => 'Copy save';

  @override
  String get devMenuPasteSave => 'Paste save';

  @override
  String get devMenuSaveCopied => 'Save copied to the clipboard.';

  @override
  String get keypadClear => 'Clear';

  @override
  String get keypadEnter => 'Enter';

  @override
  String keypadDisplay(String code) {
    return 'Display: $code';
  }

  @override
  String get itemOpen => 'Open';

  @override
  String notebookPageOf(int current, int total) {
    return '$current / $total';
  }

  @override
  String get notebookNextPage => 'Next page';

  @override
  String get notebookPreviousPage => 'Previous page';
}
