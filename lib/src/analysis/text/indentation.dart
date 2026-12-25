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

/// Moves code written at one indentation to another, as a fix that moves a
/// body from a method to a function, or back, needs.
///
/// ```dart
/// Indentation.of(content: content, offset: node.offset); // '    '
/// Indentation.shift(text: body, by: -2); // each line after the first two spaces to the left
/// ```
abstract final class Indentation {
  /// The spaces that start the line of [offset] in [content].
  static String of({required String content, required int offset}) {
    final start = content.lastIndexOf('\n', offset - 1) + 1;
    return RegExp(r'^ *').stringMatch(content.substring(start)) ?? '';
  }

  /// [text] with each line after the first moved [by] spaces, to the right
  /// when positive; a line never loses more spaces than it has.
  static String shift({required String text, required int by}) {
    if (by == 0) return text;
    final lines = text.split('\n');
    return <String>[
      lines.first,
      for (final line in lines.skip(1))
        if (line.trim().isEmpty)
          ''
        else if (by > 0)
          '${' ' * by}$line'
        else
          line.substring((RegExp(r'^ *').stringMatch(line) ?? '').length.clamp(0, -by)),
    ].join('\n');
  }
}
