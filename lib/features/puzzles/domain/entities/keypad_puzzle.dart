import 'package:detective_dark/features/puzzles/domain/entities/puzzle_definition.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/normalized_rect.dart';
import 'package:equatable/equatable.dart';

/// One key of a keypad: what it types and where it is on the picture.
class KeypadKey extends Equatable {
  const KeypadKey({required this.value, required this.rect});

  /// A single character (`"7"`), or [KeypadPuzzle.clearValue] /
  /// [KeypadPuzzle.enterValue].
  final String value;

  final NormalizedRect rect;

  /// Whether the key types a character (and is not clear or enter).
  bool get types =>
      value != KeypadPuzzle.clearValue && value != KeypadPuzzle.enterValue;

  @override
  List<Object?> get props => [value, rect];
}

/// What one key press does to the code typed so far ([KeypadPuzzle.press]).
sealed class KeypadStep extends Equatable {
  const KeypadStep();
}

/// The press changes nothing (a full display, enter with nothing typed, a
/// value that is not on the keypad).
class KeypadUnchanged extends KeypadStep {
  const KeypadUnchanged();

  @override
  List<Object?> get props => const [];
}

/// The display now shows [typed].
class KeypadTyped extends KeypadStep {
  const KeypadTyped(this.typed);

  final String typed;

  @override
  List<Object?> get props => [typed];
}

/// The player tries [code]: they pressed enter, or the keypad has no enter
/// key and the code reached the length of the solution.
class KeypadAttempt extends KeypadStep {
  const KeypadAttempt(this.code);

  final String code;

  @override
  List<Object?> get props => [code];
}

/// A lock with a code (`"type": "keypad"`, plan 5.2).
///
/// The keys are painted in the close-up picture; the game only lays tap
/// areas over them and draws the digits of the display (ADR 0011, 0020).
/// What has been typed is interface state and is never saved.
class KeypadPuzzle extends PuzzleDefinition {
  const KeypadPuzzle({
    required super.id,
    required super.visual,
    required this.keys,
    required this.displayRect,
    required this.displayStyle,
    required this.solution,
    this.keyLabelStyle,
    super.onSolved,
    super.wrongSay,
  });

  /// The value of the key that empties the display.
  static const clearValue = 'clear';

  /// The value of the key that tries the typed code.
  static const enterValue = 'enter';

  /// In the order of the content (a grid is read row by row).
  final List<KeypadKey> keys;

  /// Where the game draws the typed digits.
  final NormalizedRect displayRect;

  /// The overlay text style of the digits on the display.
  final String displayStyle;

  /// The code that opens the lock.
  final String solution;

  /// When set, the game writes the value of each typing key on the key in
  /// this overlay text style, for pictures whose keys carry no digits.
  final String? keyLabelStyle;

  /// Without an enter key, a code is tried as soon as it is long enough.
  bool get hasEnter => keys.any((key) => key.value == enterValue);

  /// The values of the keys that type a character.
  Set<String> get typingValues => {
    for (final key in keys)
      if (key.types) key.value,
  };

  /// What pressing the key [value] does when [typed] is on the display.
  /// Pure: the caller keeps what was typed.
  KeypadStep press(String typed, String value) {
    if (value == clearValue) return const KeypadTyped('');
    if (value == enterValue) {
      return typed.isEmpty ? const KeypadUnchanged() : KeypadAttempt(typed);
    }
    if (!typingValues.contains(value) || typed.length >= solution.length) {
      return const KeypadUnchanged();
    }
    final next = typed + value;
    return !hasEnter && next.length == solution.length
        ? KeypadAttempt(next)
        : KeypadTyped(next);
  }

  /// Whether [code] opens the lock.
  bool accepts(String code) => code == solution;

  @override
  String get type => 'keypad';

  @override
  Map<String, NormalizedRect> get tapAreas => {
    for (final key in keys) 'key ${key.value}': key.rect,
  };

  @override
  List<Object?> get props => [
    ...super.props,
    keys,
    displayRect,
    displayStyle,
    solution,
    keyLabelStyle,
  ];
}
