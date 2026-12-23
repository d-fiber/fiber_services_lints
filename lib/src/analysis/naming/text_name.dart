// Copyright (C) 2026 Fiber
//
// All rights reserved. This script, including its code and logic, is the
// exclusive property of Fiber. Redistribution, reproduction,
// or modification of any part of this script is strictly prohibited
// without prior written permission from Fiber.
//
// Conditions of use:
// - The code may not be copied, duplicated, or used, in whole or in part,
//   for any purpose without explicit authorization.
// - Redistribution of this code, with or without modification, is not
//   permitted unless expressly agreed upon by Fiber.
// - The name "Fiber" and any associated branding, logos, or
//   trademarks may not be used to endorse or promote derived products
//   or services without prior written approval.
//
// Disclaimer:
// THIS SCRIPT AND ITS CODE ARE PROVIDED "AS IS" WITHOUT WARRANTY OF ANY KIND,
// EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE, OR NON-INFRINGEMENT. IN NO EVENT SHALL
// Fiber BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL,
// EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING BUT NOT LIMITED TO LOSS OF USE,
// DATA, PROFITS, OR BUSINESS INTERRUPTION) ARISING OUT OF OR RELATED TO THE USE
// OR INABILITY TO USE THIS SCRIPT, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
//
// Unauthorized copying or reproduction of this script, in whole or in part,
// is a violation of applicable intellectual property laws and will result
// in legal action.

/// A name written as text in an annotation, such as the `name` of
/// `@Service` or the `tag` of `@Log`: written in snake_case, it becomes a
/// Dart member in lowerCamelCase.
///
/// ```dart
/// const TextName('shared_preferences').member; // sharedPreferences
/// const TextName('sharedPreferences').snakeCase; // shared_preferences
/// ```
extension type const TextName(String text) {
  /// The names the builds accept: lowercase letters and digits, in words
  /// joined by one underscore, starting with a letter.
  static final RegExp format = RegExp(r'^[a-z][a-z0-9]*(?:_[a-z0-9]+)*$');

  /// Whether the name is written in snake_case, starting with a letter.
  bool get isSnakeCase => format.hasMatch(text);

  /// The name in snake_case: `sharedPreferences` and `SharedPreferences`
  /// give `shared_preferences`.
  String get snakeCase => _words.join('_');

  /// The Dart member the build writes from the name: `shared_preferences`
  /// gives `sharedPreferences`.
  String get member {
    final words = _words;
    if (words.isEmpty) return '';
    return words.first + words.skip(1).map((word) => word[0].toUpperCase() + word.substring(1)).join();
  }

  /// Whether [member] is a reserved word of Dart, which no member can be
  /// named.
  bool get isReservedWord => _reservedWords.contains(member);

  /// Whether the name is in snake_case and gives a member that is not a
  /// reserved word, which is what the builds accept.
  bool get isValid => isSnakeCase && !isReservedWord;

  /// What is wrong with the name, to finish the sentence "The name 'x' ...",
  /// or null when [isValid].
  String? get fault => !isSnakeCase
      ? 'is not in snake_case starting with a letter'
      : (isReservedWord ? "gives '$member', a reserved word of Dart" : null);

  /// The name to write instead: [snakeCase] when the builds accept it, else
  /// [example].
  String suggestion(String example) {
    final fixed = TextName(snakeCase);
    return fixed.isValid ? fixed.text : example;
  }

  /// The words of the name, in lowercase, cut on every character that is
  /// neither a letter nor a digit and on the capitals of camelCase.
  List<String> get _words => text
      .replaceAllMapped(_camelHump, (match) => '${match[1]}_${match[2]}')
      .split(_separators)
      .where((word) => word.isNotEmpty)
      .map((word) => word.toLowerCase())
      .toList();
}

/// A lowercase letter or a digit followed by a capital, where camelCase
/// starts a new word.
final RegExp _camelHump = RegExp('([a-z0-9])([A-Z])');

/// The characters that separate two words: anything but a letter or a
/// digit.
final RegExp _separators = RegExp('[^A-Za-z0-9]+');

/// The reserved words of Dart, which cannot name a member.
const List<String> _reservedWords = <String>[
  'assert',
  'break',
  'case',
  'catch',
  'class',
  'const',
  'continue',
  'default',
  'do',
  'else',
  'enum',
  'extends',
  'false',
  'final',
  'finally',
  'for',
  'if',
  'in',
  'is',
  'new',
  'null',
  'rethrow',
  'return',
  'super',
  'switch',
  'this',
  'throw',
  'true',
  'try',
  'var',
  'void',
  'while',
  'with',
];
