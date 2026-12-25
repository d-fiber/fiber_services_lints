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

import 'dart:math';

import 'package:analyzer/dart/ast/token.dart';

/// The name of the typed message a raw log becomes, made from the words of
/// its text: `paymentCancelled` for 'Payment cancelled.'.
abstract final class LogMessageName {
  /// The words a method is never named after.
  static const List<String> _articles = <String>['a', 'an', 'the'];

  /// The name of a message: its words up to its first value or its first
  /// punctuation, at most [_wordsInAName], `paymentCancelled` for
  /// 'Payment cancelled.', without a last word such as `for`, then the
  /// words after them while the name is taken, then a number.
  static String of({required List<String> words, required int leading, required List<String> taken}) {
    bool isUsable(String word) =>
        Keyword.keywords[word.toLowerCase()] == null && !_articles.contains(word.toLowerCase());
    final usable = <String>[
      for (final word in words)
        if (isUsable(word)) word,
    ];
    if (usable.isEmpty) return _numbered(base: 'message', taken: taken);
    final usableLeading = words.take(leading).where(isUsable).length;
    var count = min(usableLeading == 0 ? usable.length : usableLeading, _wordsInAName);
    while (count > 1 && _linkWords.contains(usable[count - 1].toLowerCase())) {
      count--;
    }
    String nameOf(int count) => <String>[
      usable.first.toLowerCase(),
      for (final word in usable.skip(1).take(count - 1)) '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}',
    ].join();
    for (var length = count; length <= usable.length; length++) {
      final name = nameOf(length);
      if (!taken.contains(name)) return name;
    }
    return _numbered(base: nameOf(count), taken: taken);
  }

  /// The most words a message is named after.
  static const int _wordsInAName = 3;

  /// The words a name does not end with.
  static const List<String> _linkWords = <String>[
    'and',
    'at',
    'by',
    'for',
    'from',
    'in',
    'into',
    'of',
    'on',
    'or',
    'to',
    'with',
  ];

  static String _numbered({required String base, required List<String> taken}) {
    if (!taken.contains(base)) return base;
    var index = 2;
    while (taken.contains('$base$index')) {
      index++;
    }
    return '$base$index';
  }
}
