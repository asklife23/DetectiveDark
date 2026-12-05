import 'package:equatable/equatable.dart';

/// The notebook section a note belongs to.
enum NoteCategory {
  /// Letters, clippings, receipts, photos.
  document,

  /// Conclusions the detective draws.
  observation,

  /// The file of a person: what is known about a witness or a possible
  /// culprit. Who counts as one of the accused is decided by the case
  /// (Phase 5), not by this category.
  person,
}

/// A line that can be added to a note while the game goes on (ADR 0015):
/// a statement in the file of a person.
class NoteEntryDefinition extends Equatable {
  const NoteEntryDefinition({required this.id, required this.textKey});

  /// Unique inside its note.
  final String id;
  final String textKey;

  @override
  List<Object?> get props => [id, textKey];
}

/// Something the player can read in the notebook and later present as
/// evidence.
class NoteDefinition extends Equatable {
  const NoteDefinition({
    required this.id,
    required this.category,
    required this.titleKey,
    required this.pages,
    this.imageAsset,
    this.entries = const [],
  });

  final String id;
  final NoteCategory category;
  final String titleKey;

  /// The text of the note, page by page (text keys). A note written with a
  /// single `bodyKey` has one page; a diary has several (`pages`). Which
  /// page is open is interface state; the note is evidence as a whole.
  final List<String> pages;

  final String? imageAsset;

  /// The lines this note can gain (the catalog). Which of them the player
  /// has is stored in the progress; the `addNoteEntry` effect adds one.
  final List<NoteEntryDefinition> entries;

  /// Whether the notebook turns pages for this note.
  bool get isPaged => pages.length > 1;

  NoteEntryDefinition? entry(String entryId) {
    for (final entry in entries) {
      if (entry.id == entryId) return entry;
    }
    return null;
  }

  @override
  List<Object?> get props => [
    id,
    category,
    titleKey,
    pages,
    imageAsset,
    entries,
  ];
}
