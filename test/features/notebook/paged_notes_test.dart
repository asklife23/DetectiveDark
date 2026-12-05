import 'dart:convert';

import 'package:detective_dark/core/content/content_asset_source.dart';
import 'package:detective_dark/core/content/content_text_scope.dart';
import 'package:detective_dark/core/content/content_texts.dart';
import 'package:detective_dark/core/events/game_event_bus.dart';
import 'package:detective_dark/core/l10n/l10n.dart';
import 'package:detective_dark/core/theme/app_theme.dart';
import 'package:detective_dark/features/notebook/data/repositories/asset_note_catalog_repository.dart';
import 'package:detective_dark/features/notebook/domain/entities/note_definition.dart';
import 'package:detective_dark/features/notebook/domain/usecases/mark_note_read.dart';
import 'package:detective_dark/features/notebook/presentation/cubit/notebook_cubit.dart';
import 'package:detective_dark/features/notebook/presentation/widgets/note_page.dart';
import 'package:detective_dark/features/progress/data/repositories/in_memory_progress_repository.dart';
import 'package:detective_dark/features/progress/domain/entities/collected_note.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/case_content.dart';
import 'package:detective_dark/features/scene_engine/domain/services/content_checks.dart';
import 'package:detective_dark/features/scene_engine/domain/services/content_validator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_asset_bundle.dart';
import '../../helpers/game_app.dart';
import '../../helpers/slice_fixtures.dart';

const _chapter = 'assets/content/cases/case01/chapters/ch01';

String _file(Map<String, Object?> content) =>
    jsonEncode({'formatVersion': 1, ...content});

/// A case whose only chapter has the notes [notes].
Map<String, String> _caseWithNotes(List<Object?> notes) => {
  'assets/content/cases/case01/case.json': _file({
    'id': 'case01',
    'chapters': [
      {'id': 'ch01', 'entrySceneId': 'yard'},
    ],
  }),
  '$_chapter/scenes.json': _file({'scenes': <Object?>[]}),
  '$_chapter/items.json': _file({'items': <Object?>[]}),
  '$_chapter/notes.json': _file({'notes': notes}),
  '$_chapter/inspections.json': _file({'inspections': <Object?>[]}),
};

Map<String, Object?> _note({Object? bodyKey, Object? pages}) => {
  'id': 'diary',
  'category': 'document',
  'titleKey': 'diary_title',
  'bodyKey': ?bodyKey,
  'pages': ?pages,
};

const _diary = NoteDefinition(
  id: 'diary',
  category: NoteCategory.document,
  titleKey: 'diary_title',
  pages: ['diary_p1', 'diary_p2', 'diary_p3'],
  entries: [NoteEntryDefinition(id: 'margin', textKey: 'diary_margin')],
);

const _letter = NoteDefinition(
  id: 'letter',
  category: NoteCategory.document,
  titleKey: 'letter_title',
  pages: ['letter_body'],
);

const _texts = ContentTexts({
  'diary_title': 'Diary',
  'diary_p1': 'First page.',
  'diary_p2': 'Second page.',
  'diary_p3': 'Third page.',
  'diary_margin': 'A note in the margin.',
  'letter_title': 'Letter',
  'letter_body': 'Dear sir.',
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('notes.json', () {
    Future<(Map<String, NoteDefinition>?, String)> load(
      Map<String, Object?> note,
    ) async {
      final result = await AssetNoteCatalogRepository(
        ContentAssetSource(FakeAssetBundle(_caseWithNotes([note]))),
      ).loadNotes('case01');
      return (result.valueOrNull, result.failureOrNull?.message ?? '');
    }

    test('a single body is one page', () async {
      final (notes, _) = await load(_note(bodyKey: 'diary_body'));

      expect(notes!['diary']!.pages, ['diary_body']);
      expect(notes['diary']!.isPaged, isFalse);
    });

    test('pages are read in order', () async {
      final (notes, _) = await load(_note(pages: ['diary_p1', 'diary_p2']));

      expect(notes!['diary']!.pages, ['diary_p1', 'diary_p2']);
      expect(notes['diary']!.isPaged, isTrue);
    });

    test('exactly one of bodyKey and pages', () async {
      final (_, both) = await load(
        _note(bodyKey: 'diary_body', pages: ['diary_p1']),
      );
      final (_, neither) = await load(_note());

      expect(both, contains('note "diary" has both "bodyKey" and "pages"'));
      expect(both, contains('notes.json'));
      expect(neither, contains('note "diary" needs either "bodyKey"'));
    });
  });

  group('validation', () {
    List<String> issuesOf(NoteDefinition note) => [
      for (final issue in const ContentValidator().validateWith(
        ContentChecks(
          content: const CaseContent(
            definition: CaseDefinition(id: 'case01', chapters: []),
            scenes: {},
            inspections: {},
          ),
          items: const {},
          notes: {note.id: note},
          textKeysByLanguage: {
            'en': {'generic_item_no_effect', ..._texts.keys},
          },
        ),
        styles: const KnownStyleNames(
          overlayStyles: {},
          filterPresets: {},
          placeholderStyles: {},
        ),
      ))
        issue.message,
    ];

    test('every page needs its text in every language', () {
      expect(issuesOf(_diary), isEmpty);
      expect(
        issuesOf(
          const NoteDefinition(
            id: 'diary',
            category: NoteCategory.document,
            titleKey: 'diary_title',
            pages: ['diary_p1', 'diary_p9'],
          ),
        ),
        ['missing text "diary_p9" (en)'],
      );
    });

    test('a note without pages', () {
      expect(
        issuesOf(
          const NoteDefinition(
            id: 'diary',
            category: NoteCategory.document,
            titleKey: 'diary_title',
            pages: [],
          ),
        ),
        ['has no pages'],
      );
    });
  });

  group('NotebookCubit turns pages', () {
    late InMemoryProgressRepository progress;
    late GameEventBus bus;
    late NotebookCubit cubit;

    setUp(() async {
      progress = InMemoryProgressRepository();
      bus = GameEventBus();
      final notes = [
        for (final note in [_diary, _letter])
          {
            'id': note.id,
            'category': 'document',
            'titleKey': note.titleKey,
            if (note.isPaged) 'pages': note.pages else 'bodyKey': note.pages[0],
          },
      ];
      cubit = NotebookCubit(
        catalogRepository: AssetNoteCatalogRepository(
          ContentAssetSource(FakeAssetBundle(_caseWithNotes(notes))),
        ),
        progressRepository: progress,
        markNoteRead: MarkNoteRead(progress),
        caseId: 'case01',
        eventBus: bus,
      );
      await cubit.load();
      await progress.save(
        newGame
            .withNote(const CollectedNote(noteId: 'diary', addedAtUtcMs: 1))
            .withNote(const CollectedNote(noteId: 'letter', addedAtUtcMs: 2)),
      );
      await pumpEventQueue();
    });

    tearDown(() async {
      await cubit.close();
      await progress.dispose();
      await bus.dispose();
    });

    test('forward and back, never past the first or the last page', () async {
      await cubit.selectNote('diary');
      expect(cubit.state.page, 0);

      cubit.previousPage();
      expect(cubit.state.page, 0);

      cubit
        ..nextPage()
        ..nextPage()
        ..nextPage();
      expect(cubit.state.page, 2);

      cubit.previousPage();
      expect(cubit.state.page, 1);
    });

    test('another note opens on its first page; closing the notebook keeps '
        'the page', () async {
      await cubit.selectNote('diary');
      cubit
        ..nextPage()
        ..closeNotebook()
        ..openNotebook();
      expect(cubit.state.page, 1);

      await cubit.selectNote('letter');
      expect(cubit.state.page, 0);
      cubit.nextPage();
      expect(cubit.state.page, 0, reason: 'a single page does not turn');
    });

    test('the page is never saved', () async {
      await cubit.selectNote('diary');
      final saved = progress.current;

      cubit.nextPage();
      await pumpEventQueue();

      expect(progress.current, saved);
    });
  });

  group('NotePage', () {
    Future<void> pumpPage(
      WidgetTester tester,
      NoteDefinition note, {
      int page = 0,
      VoidCallback? onNext,
      VoidCallback? onPrevious,
    }) async {
      tester.useLandscapePhone();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ContentTextScope(
            texts: _texts,
            child: Scaffold(
              body: NotePage(
                entry: NotebookEntry(
                  note: note,
                  isRead: true,
                  lines: note.entries,
                ),
                page: page,
                onNextPage: onNext,
                onPreviousPage: onPrevious,
              ),
            ),
          ),
        ),
      );
    }

    final l10n = lookupAppLocalizations(const Locale('en'));

    testWidgets('a note with one page has no page buttons', (tester) async {
      await pumpPage(tester, _letter);

      expect(find.text('Dear sir.'), findsOneWidget);
      expect(find.byTooltip(l10n.notebookNextPage), findsNothing);
      expect(find.text('1 / 1'), findsNothing);
    });

    testWidgets('a paged note shows one page, "2 / 3" and both buttons', (
      tester,
    ) async {
      var next = 0;
      var previous = 0;
      await pumpPage(
        tester,
        _diary,
        page: 1,
        onNext: () => next++,
        onPrevious: () => previous++,
      );

      expect(find.text('Second page.'), findsOneWidget);
      expect(find.text('First page.'), findsNothing);
      expect(find.text('2 / 3'), findsOneWidget);
      expect(
        find.text('A note in the margin.'),
        findsOneWidget,
        reason: 'the lines stay below every page',
      );

      await tester.tap(find.byTooltip(l10n.notebookNextPage));
      await tester.tap(find.byTooltip(l10n.notebookPreviousPage));
      expect((next, previous), (1, 1));
    });

    testWidgets('on the first page "previous" is off; on the last, "next"', (
      tester,
    ) async {
      var turns = 0;
      await pumpPage(
        tester,
        _diary,
        onNext: () => turns++,
        onPrevious: () => turns++,
      );
      await tester.tap(find.byTooltip(l10n.notebookPreviousPage));
      expect(turns, 0);
      expect(find.text('A note in the margin.'), findsOneWidget);

      await pumpPage(
        tester,
        _diary,
        page: 2,
        onNext: () => turns++,
        onPrevious: () => turns++,
      );
      await tester.tap(find.byTooltip(l10n.notebookNextPage));
      expect(turns, 0);
      expect(find.text('Third page.'), findsOneWidget);
    });
  });
}
