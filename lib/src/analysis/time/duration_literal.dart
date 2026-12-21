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

import 'package:analyzer/dart/ast/ast.dart';

/// The length of a `Duration` written in the code, in microseconds, read
/// from its constant value or, when the analyzer does not give it, from the
/// arguments of `Duration(...)`.
///
/// ```dart
/// DurationLiteral.microsecondsOf(expression); // 3600000000 for const Duration(hours: 1)
/// ```
abstract final class DurationLiteral {
  /// The microseconds per unit of the named parameters of `Duration`.
  static const Map<String, int> _units = <String, int>{
    'days': Duration.microsecondsPerDay,
    'hours': Duration.microsecondsPerHour,
    'minutes': Duration.microsecondsPerMinute,
    'seconds': Duration.microsecondsPerSecond,
    'milliseconds': Duration.microsecondsPerMillisecond,
    'microseconds': 1,
  };

  /// The microseconds of the constant `Duration` [expression], or null when
  /// it is not a constant `Duration` whose length can be read.
  static int? microsecondsOf(Expression expression) {
    final value = expression.computeConstantValue()?.value;
    final stored = value?.getField('_duration')?.toIntValue();
    return stored ?? argumentsOf(expression);
  }

  /// The microseconds of `Duration(...)` written in [expression], from its
  /// arguments, or null when it is not such a call with constant arguments.
  static int? argumentsOf(Expression expression) {
    if (expression is! InstanceCreationExpression || expression.constructorName.type.name.lexeme != 'Duration') {
      return null;
    }
    var total = 0;
    for (final argument in expression.argumentList.arguments) {
      if (argument is! NamedArgument) return null;
      final unit = _units[argument.name.lexeme];
      final count = argument.argumentExpression.computeConstantValue()?.value?.toIntValue();
      if (unit == null || count == null) return null;
      total += unit * count;
    }
    return total;
  }
}
