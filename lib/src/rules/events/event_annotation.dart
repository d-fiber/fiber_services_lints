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
import 'package:fiber_services_lints/src/analysis/naming/snake_case.dart';
import 'package:fiber_services_lints/src/analysis/services/event_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';
import 'package:fiber_services_lints/src/rules/jobs/service_no_jobs_facade.dart';

/// A warning on an event a service sends by hand, through a
/// `StreamController` or another sink of its own: a class of `lib/src/`
/// given to the `add` of such a sink, or that it sends, is an event
/// without `@Event`.
///
/// With `@Event`, the build writes `events.<folders>.<event>`: only the
/// service of the file sends it, any service listens to it, and the
/// listens are closed between two tests.
///
/// Bad:
///
/// ```dart
/// final class PaymentSucceeded { ... }
///
/// final class PaymentServiceImpl extends ServiceImpl implements PaymentService {
///   final StreamController<PaymentSucceeded> _succeeded = StreamController<PaymentSucceeded>.broadcast();
/// }
/// ```
///
/// Good:
///
/// ```dart
/// @Event('payment_succeeded')
/// final class PaymentSucceeded { ... }
///
/// extension on PaymentServiceImpl {
///   void sendPaymentSucceeded(String orderId) =>
///       events.payments.paymentSucceeded.send(PaymentSucceeded(orderId: orderId));
/// }
/// ```
///
/// A model of `lib/models/` and a type of Dart are left alone. The quick
/// fix writes `@Event('<the class in snake_case>')` on a class of the
/// file; moving the controller to `events` stays for the developer.
final class EventAnnotation extends AnalysisRule {
  /// The diagnostic: `{0}` is the class, `{1}` its name in snake_case.
  static const LintCode code = LintCode(
    'event_annotation',
    "'{0}' is sent through a StreamController of a service without '@Event', so no other service can listen to it "
        'through events.',
    correctionMessage: "Annotate it with '@Event('{1}')', then send it with 'events' instead of the controller.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  EventAnnotation()
    : super(name: 'event_annotation', description: "An event a service sends is annotated with '@Event'.");

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));

  /// What [type] sends when it is a sink of `dart:async`, such as a
  /// `StreamController` or a `StreamSink`, or null.
  static DartType? sentTypeOf(DartType? type) {
    if (type is! InterfaceType) return null;
    for (final candidate in <InterfaceType>[type, ...type.allSupertypes]) {
      if (candidate.element.name == 'EventSink' && candidate.element.library.isDartAsync) {
        return candidate.typeArguments.firstOrNull;
      }
    }
    return null;
  }
}

/// Reports the events that break [EventAnnotation].
final class _Visitor extends SimpleAstVisitor<void> {
  final EventAnnotation rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    final source = ServiceSource.of(node);
    if (source == null || !source.isInSrc || ServiceDeclaration.inUnit(node).isEmpty) return;
    final uses = _Uses(source);
    node.accept(uses);
    final reported = <ClassElement>[];
    for (final MapEntry(key: element, value: use) in uses.found.entries) {
      if (reported.contains(element)) continue;
      reported.add(element);
      final declaration = <ClassDeclaration>[
        for (final member in node.declarations)
          if (member is ClassDeclaration && member.declaredFragment?.element == element) member,
      ].firstOrNull;
      final name = element.name ?? '';
      final arguments = <Object>[name, SnakeCase.of(name)];
      if (declaration != null) {
        rule.reportAtToken(declaration.namePart.typeName, arguments: arguments);
      } else {
        rule.reportAtNode(use, arguments: arguments);
      }
    }
  }
}

/// Finds the classes a service sends through a `StreamController`, each
/// with its first use.
final class _Uses extends RecursiveAstVisitor<void> {
  final ServiceSource source;
  final Map<ClassElement, AstNode> found = <ClassElement, AstNode>{};

  _Uses(this.source);

  @override
  void visitNamedType(NamedType node) {
    final sent = EventAnnotation.sentTypeOf(node.type);
    if (sent != null && ServiceNoJobsFacade.isInService(node)) {
      _add(type: sent, use: node);
    }
    super.visitNamedType(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.methodName.name == 'add' &&
        EventAnnotation.sentTypeOf(node.realTarget?.staticType) != null &&
        ServiceNoJobsFacade.isInService(node)) {
      final argument = node.argumentList.arguments.firstOrNull;
      if (argument is Expression) _add(type: argument.staticType, use: argument);
    }
    super.visitMethodInvocation(node);
  }

  void _add({required DartType? type, required AstNode use}) {
    final element = type?.element;
    if (element is! ClassElement || !source.isOwnSource(element) || EventDeclaration.isEventElement(element)) return;
    if (ServiceDeclaration.isServiceElement(element) || ServiceDeclaration.isContract(element)) return;
    found.putIfAbsent(element, () => use);
  }
}
