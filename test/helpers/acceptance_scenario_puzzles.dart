import 'dart:ui';

import 'package:detective_dark/core/l10n/l10n.dart';
import 'package:detective_dark/core/placeholders/placeholder_art.dart';
import 'package:detective_dark/core/placeholders/placeholder_styles.dart';
import 'package:detective_dark/features/inventory/presentation/widgets/item_sidebar.dart';
import 'package:detective_dark/features/puzzles/presentation/widgets/keypad_layers.dart';
import 'package:flutter_test/flutter_test.dart';

import 'game_app.dart';

/// The acceptance scenario of phase 5 (plan.md, "bulmaca demosu"), played
/// on the real game screen. It goes on where the market steps (12–20) end:
/// in front of the garden statue.
Future<void> playPuzzleSteps(
  WidgetTester tester, {
  required PointerDeviceKind pointer,
}) async {
  final l10n = lookupAppLocalizations(const Locale('en'));

  final back = find.byTooltip(l10n.backTooltip);
  final door = find.bySemanticsLabel('Front door');
  final doorway = find.bySemanticsLabel('Open doorway');
  final strongbox = find.bySemanticsLabel('Strongbox');
  final keypad = find.byType(KeypadTapLayer);
  Finder key(String label) =>
      find.descendant(of: keypad, matching: find.bySemanticsLabel(label));
  Finder inPanel(String name) => find.descendant(
    of: find.byType(ItemSidebar),
    matching: find.bySemanticsLabel(name),
  );
  final photoInPanel = inPanel('Torn photograph, left half');
  final otherHalfInPanel = inPanel('Torn photograph, right half');
  final restoredInPanel = inPanel('Photograph, taped together');
  final marketSign = find.bySemanticsLabel('Signpost to the market');
  final photoOnTable = find.bySemanticsLabel(
    'Scrap of paper on the café table',
  );
  final strongboxInScene = find.byWidgetPredicate(
    (widget) =>
        widget is PlaceholderArt &&
        widget.style == PlaceholderStyles.spriteStrongbox,
  );

  Finder says(String start) => find.bySemanticsLabel(RegExp('^$start'));

  Future<void> tap(Finder finder) async {
    await tester.tap(finder, kind: pointer);
    await tester.pumpFor();
  }

  Future<void> type(String keys) async {
    for (final value in keys.split('')) {
      await tester.tap(key(value), kind: pointer);
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  // 21. Back to the villa: the house number is drawn by the game. Into the
  //     hall: a strongbox stands in the corner. A tap opens its close-up
  //     over the hall (Back appears); a wrong code empties the display,
  //     the detective comments, nothing else happens. Back → the hall.
  await tap(back);
  expect(find.text('17'), findsOneWidget);
  await tap(door);
  await tap(doorway);
  expect(strongbox, findsOneWidget);
  expect(strongboxInScene, findsOneWidget);

  await tap(strongbox);
  expect(keypad, findsOneWidget);
  expect(find.text('HOME · CAFÉ'), findsOneWidget);
  expect(back, findsOneWidget);
  await type('1234');
  await tap(key(l10n.keypadEnter));
  expect(says('The box takes the number'), findsOneWidget);
  await tester.pumpFor(const Duration(seconds: 1));
  expect(find.text('––––'), findsOneWidget);
  await tap(back);
  expect(keypad, findsNothing);
  expect(strongbox, findsOneWidget);

  // 22. The code: the house number (17), then the number on the café door
  //     (42), in the order of the plate. The box opens: half a photograph
  //     lands in the item panel, the detective speaks, the close-up
  //     closes. Another tap only gets a line; the keypad stays shut.
  await tap(strongbox);
  await type('1742');
  expect(find.text('1742'), findsOneWidget);
  await tap(key(l10n.keypadEnter));
  await tester.pumpFor(const Duration(seconds: 1));
  expect(keypad, findsNothing);
  expect(photoInPanel, findsOneWidget);
  expect(says('The bolts slide back'), findsOneWidget);
  await tap(strongbox);
  expect(keypad, findsNothing);
  expect(says('Empty now'), findsOneWidget);

  // 23. The ledger is a note with two pages: it turns forward and back.
  await tap(find.byTooltip(l10n.notebookTooltip));
  await tap(find.text(l10n.notebookTabDocuments));
  await tap(find.text('Ledger from the strongbox'));
  expect(find.text('1 / 2'), findsOneWidget);
  expect(find.textContaining('Every Friday the same entry'), findsOneWidget);
  await tap(find.byTooltip(l10n.notebookNextPage));
  expect(find.text('2 / 2'), findsOneWidget);
  expect(find.textContaining('paid in full'), findsOneWidget);
  await tap(find.byTooltip(l10n.notebookPreviousPage));
  expect(find.text('1 / 2'), findsOneWidget);
  await tap(find.byTooltip(l10n.closeTooltip));

  // 24. The other half lies on the café table in the market. With one
  //     half selected, a tap on the other joins them: both leave the
  //     panel, the taped photograph arrives.
  await tap(back);
  await tap(back);
  await tap(marketSign);
  expect(find.text('42'), findsOneWidget);
  await tap(photoOnTable);
  await tester.pumpFor(const Duration(seconds: 1));
  expect(photoOnTable, findsNothing);
  expect(otherHalfInPanel, findsOneWidget);
  await tap(photoInPanel);
  await tap(otherHalfInPanel);
  await tester.pumpFor(const Duration(seconds: 1));
  expect(photoInPanel, findsNothing);
  expect(otherHalfInPanel, findsNothing);
  expect(restoredInPanel, findsOneWidget);
  expect(says('The tear lines up'), findsOneWidget);
}
