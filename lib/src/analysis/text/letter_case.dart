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

/// The letter cases Fiber writes a name in, so that every rule and fix
/// spells a name the same way.
///
/// ```dart
/// LetterCase.snakeCaseOf('TasksSyncSkipped'); // 'tasks_sync_skipped'
/// LetterCase.camelCaseOf('shop_cart'); // 'shopCart'
/// LetterCase.capitalized('_tasks'); // 'Tasks'
/// ```
abstract final class LetterCase {
  /// [name] in snake case, as Fiber writes the names a type is known by
  /// outside the code: a log tag, an analytics event.
  ///
  /// The words of the name are written in lower case and joined by `_`, and
  /// an acronym is one word, so `HTTPClient` gives `http_client`.
  static String snakeCaseOf(String name) {
    final buffer = StringBuffer();
    for (var i = 0; i < name.length; i++) {
      final char = name[i];
      final isUpper = char != char.toLowerCase();
      if (isUpper && i > 0 && _startsWord(text: name, index: i)) {
        buffer.write('_');
      }
      buffer.write(char.toLowerCase());
    }
    return buffer.toString();
  }

  /// [text] in lowerCamelCase, its words split on `_`, `-` and on a small
  /// letter or a digit followed by a capital, as the build of fiber_services
  /// writes it: `shop_cart` gives `shopCart`, `HTTPClient` gives
  /// `httpclient`.
  static String camelCaseOf(String text) {
    final words = text
        .replaceAllMapped(RegExp('([a-z0-9])([A-Z])'), (match) => '${match[1]}_${match[2]}')
        .split(RegExp('[_-]+'))
        .where((word) => word.isNotEmpty)
        .map((word) => word.toLowerCase())
        .toList();
    if (words.isEmpty) return '';
    return words.first + words.skip(1).map((word) => word[0].toUpperCase() + word.substring(1)).join();
  }

  /// [name] without its leading `_`, with a capital first letter, to follow
  /// a verb in the name of a member: `Tasks` for `_tasks`.
  static String capitalized(String name) {
    final bare = name.replaceFirst(RegExp('^_+'), '');
    return bare.isEmpty ? bare : '${bare[0].toUpperCase()}${bare.substring(1)}';
  }

  static bool _startsWord({required String text, required int index}) {
    final previous = text[index - 1];
    final isPreviousUpper = previous != previous.toLowerCase();
    if (!isPreviousUpper) return previous != '_';
    final isNextPresent = index + 1 < text.length;
    return isNextPresent && text[index + 1] != text[index + 1].toUpperCase();
  }
}
