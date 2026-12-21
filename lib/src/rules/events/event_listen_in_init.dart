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
import 'package:fiber_services_lints/src/analysis/services/listen_to_method.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_listen.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';
import 'package:fiber_services_lints/src/analysis/services/stream_listen.dart';

/// A warning on a listen of an event that does not run once, from the
/// `init()` of a service: such a listen keeps no field, is never
/// cancelled by the service, and is closed when the services stop.
///
/// "From `init()`" means that it runs once from there, through the
/// `listenTo` method `init()` calls, never that it is written in the body
/// of `init()`, where `service_overrides_call_extension` reports it.
///
/// Bad:
///
/// ```dart
/// extension on OrderServiceImpl {
///   void onNetwork(DeviceNetwork network) => listenToPaymentSucceeded();
///
///   void listenToPaymentSucceeded() =>
///       events.payments.paymentSucceeded.listen((paymentSucceeded) => _paid.add(paymentSucceeded.orderId));
/// }
/// ```
///
/// Good:
///
/// ```dart
/// @override
/// void init() => listenToPaymentSucceeded();
///
/// extension on OrderServiceImpl {
///   void listenToPaymentSucceeded() =>
///       events.payments.paymentSucceeded.listen((paymentSucceeded) => _paid.add(paymentSucceeded.orderId));
/// }
/// ```
///
/// A lazy service has no `init()`, and a job or a function is no service:
/// neither listens. A listener that must ignore the events for a while
/// tests its state in its handler. There is no quick fix.
final class EventListenInInit extends AnalysisRule {
  /// The diagnostic: `{0}` is where the listen is.
  static const LintCode code = LintCode(
    'event_listen_in_init',
    'This listen of an event {0}: a service listens to an event once, from its init(), and the listen is closed '
        'when the services stop.',
    correctionMessage:
        "Call the 'listenTo' method that holds it from 'init()' alone, and test the state of the service in the "
        'handler.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  EventListenInInit()
    : super(name: 'event_listen_in_init', description: 'A service listens to an event once, from its init().');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the listens that break [EventListenInInit].
final class _Visitor extends SimpleAstVisitor<void> {
  final EventListenInInit rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    final finder = _Listens();
    node.accept(finder);
    if (finder.found.isEmpty) return;
    final inServices = <MethodInvocation, String?>{};
    for (final service in ServiceDeclaration.inUnit(node)) {
      final isLazy = ServiceDeclaration.isLazy(service.element);
      for (final listen in ServiceListen.of(service: service, unit: node)) {
        inServices[listen.node] = isLazy
            ? 'is in a lazy service, which has no init()'
            : (ListenToMethod.runsOnce(listen: listen, service: service, unit: node) ? null : 'can run again');
      }
    }
    for (final listen in finder.found) {
      final where = inServices.containsKey(listen) ? inServices[listen] : 'is not in a service';
      if (where != null) rule.reportAtNode(listen.methodName, arguments: <Object>[where]);
    }
  }
}

/// Finds the listens of an event.
final class _Listens extends RecursiveAstVisitor<void> {
  final List<MethodInvocation> found = <MethodInvocation>[];

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (StreamListen.isListen(node) && EventDeclaration.isEventListen(node)) found.add(node);
    super.visitMethodInvocation(node);
  }
}
