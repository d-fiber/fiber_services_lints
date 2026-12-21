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
import 'package:analyzer/dart/element/element.dart';
import 'package:fiber_services_lints/src/analysis/time/duration_literal.dart';

/// A parameter that says how long a Fiber package keeps its diagnostic
/// data on the device: the logs, the analytics, the measures of Chrono and
/// the crashes of Blackbox. Each one keeps them [maxDays] days at most, its
/// default, and cuts a longer time down to it at run time.
///
/// ```dart
/// const LogOptions(keepFor: Duration(days: 90)); // keepFor of LogOptions
/// Analytika.initialize(retentionDays: 90);       // retentionDays of Analytika.initialize
/// ```
final class RetentionOption {
  /// The most days a package keeps its diagnostic data, and the default.
  static const int maxDays = 30;

  /// Every parameter that sets a retention, matched by the package that
  /// declares it, so a package that is not a dependency is not needed.
  static const List<RetentionOption> all = <RetentionOption>[
    RetentionOption._(package: 'fiber_log', type: 'LogOptions', parameter: 'keepFor'),
    RetentionOption._(package: 'fiber_log', type: 'Logan', method: 'initialize', parameter: 'keepFor'),
    RetentionOption._(
      package: 'fiber_services_analytika',
      type: 'AnalytikaOptions',
      parameter: 'retentionDays',
      isCountOfDays: true,
    ),
    RetentionOption._(
      package: 'fiber_services_analytika',
      type: 'Analytika',
      method: 'initialize',
      parameter: 'retentionDays',
      isCountOfDays: true,
    ),
    RetentionOption._(package: 'fiber_chrono', type: 'ChronoOptions', parameter: 'keepFor'),
    RetentionOption._(package: 'fiber_blackbox', type: 'BlackboxOptions', parameter: 'keepFor'),
  ];

  /// The package that declares [type].
  final String package;

  /// The class of the constructor, or of the static [method].
  final String type;

  /// The static method that takes [parameter], null for a constructor.
  final String? method;

  /// The named parameter that sets the retention.
  final String parameter;

  /// Whether [parameter] is an `int` count of days rather than a `Duration`.
  final bool isCountOfDays;

  const RetentionOption._({
    required this.package,
    required this.type,
    required this.parameter,
    this.method,
    this.isCountOfDays = false,
  });

  /// The options [executable], a constructor or a static method, takes.
  static List<RetentionOption> of(ExecutableElement? executable) {
    final owner = executable?.enclosingElement;
    final uri = executable?.library.uri;
    if (executable == null || owner == null || uri == null || !uri.isScheme('package')) return const [];
    final method = executable is ConstructorElement ? null : executable.name;
    return <RetentionOption>[
      for (final option in all)
        if (option.package == uri.pathSegments.first && option.type == owner.name && option.method == method) option,
    ];
  }

  /// The arguments of [arguments] that keep the data longer than [maxDays],
  /// each with the option it sets.
  static Map<NamedArgument, RetentionOption> tooLongIn({
    required ExecutableElement? executable,
    required ArgumentList arguments,
  }) {
    final options = of(executable);
    return <NamedArgument, RetentionOption>{
      for (final argument in arguments.arguments.whereType<NamedArgument>())
        for (final option in options)
          if (option.parameter == argument.name.lexeme && option.isTooLong(argument.argumentExpression))
            argument: option,
    };
  }

  /// Whether [value], given to [parameter], keeps the data longer than
  /// [maxDays]; false when its value is not known before the app runs.
  bool isTooLong(Expression value) {
    final microseconds = isCountOfDays ? _daysOf(value) : DurationLiteral.microsecondsOf(value);
    return microseconds != null && microseconds > maxDays * Duration.microsecondsPerDay;
  }

  /// The longest value [parameter] takes, as code: `Duration(days: 30)`
  /// or `30`.
  String get longest => isCountOfDays ? '$maxDays' : 'Duration(days: $maxDays)';

  static int? _daysOf(Expression value) {
    final days = value.computeConstantValue()?.value?.toIntValue();
    return days == null ? null : days * Duration.microsecondsPerDay;
  }
}
