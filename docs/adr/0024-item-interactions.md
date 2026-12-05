# 0024. Item interactions: combining two items and opening one

- **Status:** Accepted
- **Date:** 2026-12-05

## Context

Until now an item was used only on the scene: select it in the panel, tap a hotspot. Chapter 1 needs two more
uses: two items that become one (the halves of a torn photograph) and an item with something inside (an envelope
that holds a letter). Both are rules ("when this, do that"), and the game already has one rule language with one
resolver and one effect pipeline.

The natural place to write such a rule is the item itself, in `items.json`. But `ItemDefinition` lives in
`inventory/domain`, and the dependency direction is fixed: `scene_engine` → `inventory`. If `inventory` held
`InteractionRule` (a scene engine class), the features would import each other in a loop, which the architecture
test forbids.

## Decision

- **Content:** an item may carry `interactions`, written exactly like a hotspot's rules:
  `{"when": {"usingItem": "photo_half_b"}, "do": [...]}` combines; a rule that holds without another item opens.
  Allowed effects: `say`, `setFlag`, `addNote`, `addNoteEntry`, `giveItem`, `consumeItem` (no navigation, no panels,
  no `openPuzzle`, no `hideHotspot`: nothing leaves the item panel).
- **The scene engine reads the rules.** `scene_engine/data` reads only `id` and `interactions` of each item and
  merges them into `CaseContent.itemRules` (item ID → rules). The inventory's strict DTO knows the key but does not
  interpret it. `inventory` stays free of the rule language.
- **Use cases in `scene_engine/domain`:** `CombineItems(selected, target)` tries both directions, so a combination
  is written once: the target's rules that ask for the selected item, then the selected item's rules that ask for
  the target; when neither holds, the generic reaction. `OpenItem(itemId)` runs the rule that holds without another
  item; `canOpen` tells the examine card whether to offer "Open". Both go through the effect pipeline (ADR 0014).
- **The resolver takes a list of rules** instead of a hotspot. Hotspots and items share it; behaviour is unchanged.
- **Interface (`app/` and the scene bloc):** with item A selected, a tap on item B in the panel combines them; the
  selection is cleared either way (to change the selection, tap A again first). While a conversation is open a
  tap on an item still shows it to the character. The examine card shows "Open" while the item can be opened;
  pressing it closes the card, then the rule runs.

## Consequences

- A combination or a container is content only: a rule in `items.json`, no code.
- The rules of an item and its name live in one file but are read by two features. A typo in `interactions` is a
  content error reported with the item's ID; the content validator checks the rules like hotspot rules (references,
  allowed effects, an item used on itself).
- The scene bloc handles two more events (`ItemsCombined`, `ItemOpened`) and keeps whether the open examine card
  belongs to an item that can be opened.
- Selecting another item now takes two taps (put A back, pick B), because a tap on B with A selected means
  "combine". Playtesting (7.4c) will show whether that is clear enough.
