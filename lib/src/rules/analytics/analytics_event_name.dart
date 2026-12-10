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
import 'package:fiber_services_lints/src/analysis/analytics/analytics_event.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on an analytics event, a class that extends `AnalytikaEvent`,
/// sent with another name than its class in snake case: the dashboards
/// then read the same name as the code, and two events never share one.
///
/// Bad:
///
/// ```dart
/// final class TaskAdded extends AnalytikaEvent {
///   static const AnalytikaEventName eventName = AnalytikaEventName('new_task');
/// }
/// ```
///
/// Good:
///
/// ```dart
/// final class TaskAdded extends AnalytikaEvent {
///   static const AnalytikaEventName eventName = AnalytikaEventName('task_added');
/// }
/// ```
///
/// Every `AnalytikaEventName('...')` of the class is read, a static
/// constant or the `name` getter. Renaming the class renames the event,
/// so the data sent before and after it are kept under two names.
final class AnalyticsEventName extends AnalysisRule {
  /// The diagnostic: `{0}` is the name written, `{1}` the event, `{2}` its
  /// name.
  static const LintCode code = LintCode(
    'analytics_event_name',
    "'{0}' is not the name of the event '{1}': an event is sent with the name of its class in snake case, '{2}'.",
    correctionMessage: "Write '{2}'. The data already sent stays under '{0}'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  AnalyticsEventName()
    : super(
        name: 'analytics_event_name',
        description: 'An analytics event is sent with the name of its class in snake case.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the names that break [AnalyticsEventName].
final class _Visitor extends SimpleAstVisitor<void> {
  final AnalyticsEventName rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final event in AnalyticsEvent.inUnit(node)) {
      for (final literal in event.wrong) {
        rule.reportAtNode(literal, arguments: <Object>[literal.value, event.node.namePart.typeName.lexeme, event.name]);
      }
    }
  }
}
