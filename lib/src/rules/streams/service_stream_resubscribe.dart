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
import 'package:fiber_services_lints/src/analysis/services/resubscription.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_listen.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a subscription written in the handler of another one that
/// does not cancel the previous one first: the handler runs for each value
/// of the outer stream, and each run would add a subscription that nothing
/// cancels any more.
///
/// Bad:
///
/// ```dart
/// void listenToNetwork() => _networkSub = daemon.network.stream.listen((network) {
///   _userSub = sdk.user.listen(showUser);
/// });
/// ```
///
/// Good:
///
/// ```dart
/// void listenToNetwork() => _networkSub = daemon.network.stream.listen((network) {
///   _userSub?.cancel();
///   _userSub = null;
///   _userSub = sdk.user.listen(showUser);
/// });
/// ```
///
/// The three statements come in this order, right above one another, on
/// the same field. The nested subscription is written to a field, as
/// `service_stream_subscription_field` asks. The quick fix writes the
/// missing statements, and turns an arrow handler into a block to hold
/// them.
final class ServiceStreamResubscribe extends AnalysisRule {
  /// The diagnostic: `{0}` is the field of the nested subscription.
  static const LintCode code = LintCode(
    'service_stream_resubscribe',
    "'{0}' subscribes again each time the outer stream gives a value: the handler first cancels the previous "
        'subscription.',
    correctionMessage: "Write '{0}?.cancel();' then '{0} = null;' right above '{0} = ....listen(...)'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceStreamResubscribe()
    : super(
        name: 'service_stream_resubscribe',
        description: 'A subscription nested in a handler cancels the previous one before it subscribes again.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the subscriptions that break [ServiceStreamResubscribe].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceStreamResubscribe rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final service in ServiceDeclaration.inUnit(node)) {
      for (final listen in ServiceListen.of(service: service, unit: node)) {
        final resubscription = Resubscription.of(listen);
        if (resubscription == null || resubscription.isComplete) continue;
        rule.reportAtNode(listen.node.methodName, arguments: <Object>[resubscription.field]);
      }
    }
  }
}
