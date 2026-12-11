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

/// The snake case of a Dart name, as Fiber writes the names a type is
/// known by outside the code: a log tag, an analytics event.
///
/// The words of the name are written in lower case and joined by `_`, and
/// an acronym is one word, so `HTTPClient` gives `http_client`:
///
/// ```dart
/// SnakeCase.of('TasksSyncSkipped'); // 'tasks_sync_skipped'
/// SnakeCase.of('LaunchCounter'); // 'launch_counter'
/// ```
abstract final class SnakeCase {
  /// [name] in snake case.
  static String of(String name) {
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

  static bool _startsWord({required String text, required int index}) {
    final previous = text[index - 1];
    final isPreviousUpper = previous != previous.toLowerCase();
    if (!isPreviousUpper) return previous != '_';
    final isNextPresent = index + 1 < text.length;
    return isNextPresent && text[index + 1] != text[index + 1].toUpperCase();
  }
}
