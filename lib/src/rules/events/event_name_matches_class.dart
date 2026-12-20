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
import 'package:analyzer/error/error.dart';
import 'package:fiber_services_lints/src/analysis/naming/snake_case.dart';
import 'package:fiber_services_lints/src/analysis/services/event_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';
import 'package:fiber_services_lints/src/rules/events/event_name_format.dart';

/// A warning on an event whose name is not its class in snake_case: the
/// logs and the errors name the event as the code does, so a line of the
/// logs leads to its class.
///
/// Bad:
///
/// ```dart
/// @Event('paid')
/// final class PaymentSucceeded { ... }
/// ```
///
/// Good:
///
/// ```dart
/// @Event('payment_succeeded')
/// final class PaymentSucceeded { ... }
/// ```
///
/// A name that is not in snake_case is left to `event_name_format`. The
/// quick fix writes the class in snake_case, unless another event of the
/// file has it.
final class EventNameMatchesClass extends AnalysisRule {
  /// The diagnostic: `{0}` is the name, `{1}` the class, `{2}` the class in
  /// snake_case.
  static const LintCode code = LintCode(
    'event_name_matches_class',
    "The event '{1}' is named '{0}': an event is named after its class, in snake_case.",
    correctionMessage: "Name it '{2}'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  EventNameMatchesClass()
    : super(name: 'event_name_matches_class', description: 'An event is named after its class, in snake_case.');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the names that break [EventNameMatchesClass].
final class _Visitor extends SimpleAstVisitor<void> {
  final EventNameMatchesClass rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final event in EventDeclaration.inUnit(node)) {
      final literal = event.nameLiteral;
      if (literal == null || !EventNameFormat.format.hasMatch(literal.value)) continue;
      final expected = SnakeCase.of(event.name);
      if (literal.value == expected) continue;
      rule.reportAtNode(literal, arguments: <Object>[literal.value, event.name, expected]);
    }
  }
}
