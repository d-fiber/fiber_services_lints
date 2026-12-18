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
import 'package:fiber_services_lints/src/analysis/logs/raw_log_call.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a log written as a free text in `lib/src/`, with a method
/// of the `log` of a service, such as `log.info`, or of `Log`: a service
/// writes only the typed messages of its `@LogMessages` group, each
/// declared once with its severity, its text and its values.
///
/// Bad:
///
/// ```dart
/// log.info(message: 'Paying $amountCents cents for ${_cart.lines.length} lines.', tag: paymentTag);
/// ```
///
/// Good:
///
/// ```dart
/// @LogMessages(tag: 'payment')
/// abstract final class PaymentLogs {
///   @InfoLog('Paying {amountCents} cents for {lineCount} lines.')
///   void paying({required int amountCents, required int lineCount});
/// }
///
/// log.payment.paying(amountCents: amountCents, lineCount: _cart.lines.length);
/// ```
///
/// The quick fix declares the message in the group of the file, creating
/// the group and its `part` when there is none, turns each value the text
/// shows into a named parameter, and calls the message; then
/// `dart run fiber_services:build` writes it. It is not offered for a text
/// that is not a literal, nor for `data`.
final class TypedLogMessagesOnly extends AnalysisRule {
  /// The diagnostic: `{0}` is the call, such as `log.info`.
  static const LintCode code = LintCode(
    'typed_log_messages_only',
    "'{0}' writes a free text: a service writes only the typed messages of its @LogMessages group.",
    correctionMessage:
        "Declare the message in the group of the file, such as \"@InfoLog('Paying {amountCents} cents.') "
        "void paying({required int amountCents});\", run 'dart run fiber_services:build', then call "
        "'log.<group>.paying(amountCents: ...)'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  TypedLogMessagesOnly()
    : super(
        name: 'typed_log_messages_only',
        description: 'A service writes only the typed messages of its @LogMessages group.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addMethodInvocation(this, _Visitor(this));
}

/// Reports the calls that break [TypedLogMessagesOnly].
final class _Visitor extends SimpleAstVisitor<void> {
  final TypedLogMessagesOnly rule;

  _Visitor(this.rule);

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final call = RawLogCall.of(node);
    final unit = node.root;
    if (call == null || unit is! CompilationUnit || !(ServiceSource.of(unit)?.isInSrc ?? false)) return;
    final target = node.target;
    rule.reportAtNode(node, arguments: <Object>['${target?.toSource() ?? ''}.${call.severity}']);
  }
}
