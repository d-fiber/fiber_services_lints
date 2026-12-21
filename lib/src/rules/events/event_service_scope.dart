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
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';
import 'package:fiber_services_lints/src/analysis/services/event_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on an event sent from another file than the one that declares
/// it: only the service of the file of an event sends it, and every other
/// service listens to it.
///
/// The build writes `send` for the file of the event alone, so such a
/// call does not compile; the rule says why, and which service to ask. It
/// also reports `sendInternal`, which only the generated code calls.
///
/// Bad:
///
/// ```dart
/// // lib/src/orders/order_service.dart
/// events.payments.paymentSucceeded.send(PaymentSucceeded(orderId: orderId));
/// ```
///
/// Good:
///
/// ```dart
/// // lib/src/orders/order_service.dart
/// await _payments.pay(orderId: orderId, amountCents: amountCents);
///
/// // lib/src/payments/payment_service.dart, in PaymentServiceImpl
/// events.payments.paymentSucceeded.send(PaymentSucceeded(orderId: orderId));
/// ```
///
/// There is no quick fix: the service of the event decides when it is
/// sent.
final class EventServiceScope extends AnalysisRule {
  /// The diagnostic: `{0}` is the code, `{1}` why it is wrong, `{2}` what
  /// to do.
  static const LintCode code = LintCode(
    'event_service_scope',
    "'{0}' {1}: only the service of the file of an event sends it.",
    correctionMessage: '{2}',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  EventServiceScope()
    : super(name: 'event_service_scope', description: 'Only the service of the file of an event sends it.');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));

  /// The contracts of the services of the library of [event], or the
  /// services themselves when they have no contract.
  static List<String> sendersOf(InterfaceElement event) => <String>[
    for (final element in event.library.classes)
      if (ServiceDeclaration.isServiceElement(element)) ?(ServiceDeclaration.contractOf(element)?.name ?? element.name),
  ];
}

/// Reports the sends that break [EventServiceScope].
final class _Visitor extends SimpleAstVisitor<void> {
  final EventServiceScope rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    final source = ServiceSource.of(node);
    if (source == null) return;
    node.accept(_Sends(rule: rule, source: source));
  }
}

/// Finds the sends of an event of another file, and the calls of
/// `sendInternal`.
final class _Sends extends RecursiveAstVisitor<void> {
  final EventServiceScope rule;
  final ServiceSource source;

  _Sends({required this.rule, required this.source});

  @override
  void visitMethodInvocation(MethodInvocation node) {
    super.visitMethodInvocation(node);
    final name = node.methodName.name;
    final stream = node.realTarget?.staticType;
    if ((name != 'send' && name != 'sendInternal') || !EventDeclaration.isEventStream(stream)) return;
    final event = stream is InterfaceType ? stream.typeArguments.firstOrNull?.element : null;
    if (name == 'sendInternal') {
      rule.reportAtNode(
        node,
        arguments: <Object>[
          node.toSource(),
          'calls sendInternal, which only the code the build writes calls',
          "Send the event with 'events.<folders>.<event>.send(...)' from the service of its file.",
        ],
      );
      return;
    }
    if (event is! InterfaceElement || source.declares(event)) return;
    final senders = EventServiceScope.sendersOf(event);
    rule.reportAtNode(
      node,
      arguments: <Object>[
        node.toSource(),
        "sends '${event.name}', an event of another file",
        senders.isEmpty
            ? "Move '${event.name}' into the file of the service that sends it."
            : "Only '${senders.first}' sends '${event.name}': ask it, through a member of its contract.",
      ],
    );
  }
}
