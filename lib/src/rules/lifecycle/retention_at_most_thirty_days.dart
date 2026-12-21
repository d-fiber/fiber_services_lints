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

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/error/error.dart';
import 'package:fiber_services_lints/src/analysis/retention/retention_option.dart';

/// A warning on a retention longer than 30 days written in the code: the
/// logs, the analytics, the measures of Chrono and the crashes of Blackbox
/// are diagnostic data kept on the device, which no package keeps longer
/// than 30 days. At run time a longer time is cut down to 30 days with a
/// warning; this rule says so before the app runs.
///
/// Bad:
///
/// ```dart
/// await FiberServices.initialize(log: const LogOptions(keepFor: Duration(days: 90)));
/// Future<void> initializeAnalytika() => Analytika.initialize(retentionDays: 90);
/// ```
///
/// Good:
///
/// ```dart
/// await FiberServices.initialize(log: const LogOptions(keepFor: Duration(days: 14)));
/// Future<void> initializeAnalytika() => Analytika.initialize();
/// ```
///
/// It reads `keepFor` of `LogOptions`, `Logan.initialize`, `ChronoOptions`
/// and `BlackboxOptions`, and `retentionDays` of `AnalytikaOptions` and
/// `Analytika.initialize`. A value only known when the app runs is left to
/// the run-time cut. The quick fix removes the argument, so the default of
/// 30 days applies.
final class RetentionAtMostThirtyDays extends AnalysisRule {
  /// The diagnostic: `{0}` is the parameter, `{1}` its class or method,
  /// `{2}` the longest value.
  static const LintCode code = LintCode(
    'retention_at_most_thirty_days',
    "'{0}' of '{1}' keeps the data longer than 30 days: data kept on the device is cut down to 30 days when the app "
        'runs.',
    correctionMessage: "Give 30 days or less, such as '{2}', or remove the argument to keep the default of 30 days.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  RetentionAtMostThirtyDays()
    : super(
        name: 'retention_at_most_thirty_days',
        description: 'The logs, analytics, measures and crashes are kept 30 days at most.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) {
    final visitor = _Visitor(this);
    registry
      ..addInstanceCreationExpression(this, visitor)
      ..addMethodInvocation(this, visitor);
  }
}

/// Reports the arguments that break [RetentionAtMostThirtyDays].
final class _Visitor extends SimpleAstVisitor<void> {
  final RetentionAtMostThirtyDays rule;

  _Visitor(this.rule);

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) =>
      _check(executable: node.constructorName.element, arguments: node.argumentList);

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final method = node.methodName.element;
    if (method is! MethodElement || !method.isStatic) return;
    _check(executable: method, arguments: node.argumentList);
  }

  void _check({required ExecutableElement? executable, required ArgumentList arguments}) {
    final tooLong = RetentionOption.tooLongIn(executable: executable, arguments: arguments);
    for (final MapEntry(key: argument, value: option) in tooLong.entries) {
      final owner = option.method == null ? option.type : '${option.type}.${option.method}';
      rule.reportAtNode(argument, arguments: <Object>[option.parameter, owner, option.longest]);
    }
  }
}
