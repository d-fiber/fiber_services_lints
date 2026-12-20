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
import 'package:fiber_services_lints/src/analysis/services/event_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on an event declared anywhere else than in the file of the
/// service that sends it.
///
/// An event is what a service tells the others: only the service of its
/// file sends it, through the `send` the build writes for that file, and
/// any service listens to it. Kept in the file of its service, above its
/// contract, the event is read with what sends it; `service_file_order`
/// places it after the jobs.
///
/// Bad:
///
/// ```dart
/// // lib/models/payments/payment_succeeded.dart
/// @Event('payment_succeeded')
/// final class PaymentSucceeded { ... }
/// ```
///
/// Good:
///
/// ```dart
/// // lib/src/payments/payment_service.dart
/// part '../../gen/events/payments/payment_service.g.dart';
///
/// @Event('payment_succeeded')
/// final class PaymentSucceeded { ... }
///
/// abstract interface class PaymentService { ... }
///
/// @Service()
/// final class PaymentServiceImpl extends ServiceImpl implements PaymentService { ... }
/// ```
///
/// There is no quick fix: only the developer knows which service sends the
/// event.
final class EventInService extends AnalysisRule {
  /// The diagnostic: `{0}` is the event.
  static const LintCode code = LintCode(
    'event_in_service',
    "'{0}' is an event declared in a file that declares no service: an event is declared in the file of the service "
        'that sends it.',
    correctionMessage: "Move '{0}' above the contract of the service that sends it.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  EventInService()
    : super(name: 'event_in_service', description: 'An event is declared in the file of the service that sends it.');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the events that break [EventInService].
final class _Visitor extends SimpleAstVisitor<void> {
  final EventInService rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null || ServiceDeclaration.inUnit(node).isNotEmpty) return;
    for (final event in EventDeclaration.inUnit(node)) {
      rule.reportAtToken(event.node.namePart.typeName, arguments: <Object>[event.name]);
    }
  }
}
