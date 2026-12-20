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
/// void listenToNetwork() => daemon.network.stream.listen((network) {
///   _userSub = sdk.user.listen(showUser);
/// });
/// ```
///
/// Good:
///
/// ```dart
/// void listenToNetwork() => daemon.network.stream.listen((network) {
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
///
/// A `listenTo` method that can run again, called from a handler or from
/// any other method than `init()`, cancels the previous subscription
/// itself, above a blank line; its caller never does:
///
/// ```dart
/// void onNetwork(DeviceNetwork network) {
///   if (!network.isOnline) return;
///   listenToMessages();
/// }
///
/// void listenToMessages() {
///   _pendingSub?.cancel();
///   _pendingSub = null;
///
///   _pendingSub = _messages.stream.listen(onMessages);
/// }
/// ```
///
/// A `listenTo` called once, from `init()`, has nothing to cancel and stays
/// an arrow. The quick fix moves the two statements from the caller into
/// the `listenTo`, writes them there when they are missing, or removes them
/// from a `listenTo` that runs once.
final class ServiceStreamResubscribe extends AnalysisRule {
  /// The diagnostic: `{0}` is the field of the nested subscription.
  static const LintCode code = LintCode(
    'service_stream_resubscribe',
    '{0}',
    correctionMessage: '{1}',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The message and the correction of a subscription nested in a handler
  /// that does not cancel [field] first.
  static List<Object> nested(String field) => <Object>[
    "'$field' subscribes again each time the outer stream gives a value: the handler first cancels the previous "
        'subscription.',
    "Write '$field?.cancel();' then '$field = null;' right above '$field = ....listen(...)'.",
  ];

  /// The message and the correction of [method], which can run again and
  /// does not cancel [field] first.
  static List<Object> missing({required String method, required String field}) => <Object>[
    "'$method' can run again while '$field' is subscribed: it first cancels the previous subscription.",
    "Write '$field?.cancel();' and '$field = null;', then a blank line, above '$field = ....listen(...)' in "
        "'$method'.",
  ];

  /// The message and the correction of [caller], which cancels [field]
  /// before it calls [method].
  static List<Object> inCaller({required String caller, required String method, required String field}) => <Object>[
    "'$caller' cancels '$field' before it calls '$method': '$method' cancels it itself, since it can run again.",
    "Move '$field?.cancel();' and '$field = null;' to the top of '$method', above a blank line.",
  ];

  /// The message and the correction of [method], which runs once and
  /// cancels [field] all the same.
  static List<Object> needless({required String method, required String field}) => <Object>[
    "'$method' runs once, from 'init()': '$field' has no previous subscription to cancel.",
    "Remove '$field?.cancel();' and '$field = null;', and write '$method' as an arrow.",
  ];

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
        rule.reportAtNode(listen.node.methodName, arguments: ServiceStreamResubscribe.nested(resubscription.field));
      }
      for (final listenTo in ListenToMethod.of(service: service, unit: node)) {
        final method = listenTo.method.name.lexeme;
        final field = listenTo.field;
        if (listenTo.isStartOnly) {
          final cancel = listenTo.cancel;
          if (cancel != null && listenTo.calls.isNotEmpty) {
            rule.reportAtNode(
              cancel,
              arguments: ServiceStreamResubscribe.needless(method: method, field: field),
            );
          }
          continue;
        }
        if (!listenTo.hasCancel && !EventDeclaration.isEventListen(listenTo.listener.listen.node)) {
          rule.reportAtNode(
            listenTo.listener.listen.node.methodName,
            arguments: ServiceStreamResubscribe.missing(method: method, field: field),
          );
        }
        for (final call in listenTo.calls) {
          final cancels = listenTo.cancelsAround(call);
          if (cancels.isEmpty) continue;
          final caller = call.thisOrAncestorOfType<MethodDeclaration>()?.name.lexeme ?? method;
          rule.reportAtNode(
            cancels.first,
            arguments: ServiceStreamResubscribe.inCaller(caller: caller, method: method, field: field),
          );
        }
      }
    }
  }
}
