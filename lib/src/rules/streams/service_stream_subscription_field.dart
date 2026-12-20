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
import 'package:fiber_services_lints/src/analysis/services/event_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/listen_to_method.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_listen.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';
import 'package:fiber_services_lints/src/analysis/services/stream_listen.dart';
import 'package:fiber_services_lints/src/analysis/services/subscription_field.dart';

/// A warning on a subscription to a stream kept where it should not be.
///
/// A service lives as long as the app, so a subscription that runs once,
/// from `init()` or a `listenTo` that only `init()` calls, is never
/// cancelled: it is kept in no field. A subscription that can run again,
/// from a handler, an override the app calls or a `listenTo` called from
/// there, cancels the previous one first, so it is kept in a field, and
/// that field is private, named `_<what>Sub`, nullable, neither `late` nor
/// `final`, and declared last in the class.
///
/// Bad:
///
/// ```dart
/// @Service()
/// final class MessageServiceImpl extends ServiceImpl implements MessageService {
///   @override
///   void init() => listenToNetwork();
///
///   StreamSubscription<DeviceNetwork>? _networkSub; // runs once
///   late StreamSubscription<int> _pendingChanges; // late, not named _pendingSub
/// }
/// ```
///
/// Good:
///
/// ```dart
/// @Service()
/// final class MessageServiceImpl extends ServiceImpl implements MessageService {
///   @override
///   void init() => listenToNetwork();
///
///   StreamSubscription<int>? _pendingSub;
/// }
///
/// extension on MessageServiceImpl {
///   void listenToNetwork() => daemon.network.stream.listen(onNetwork);
///
///   void onNetwork(DeviceNetwork network) => listenToPending();
///
///   void listenToPending() {
///     _pendingSub?.cancel();
///     _pendingSub = null;
///
///     _pendingSub = _messages.pending.listen(onPending);
///   }
/// }
/// ```
///
/// Which `listenTo` can run again is read as `service_stream_resubscribe`
/// reads it. The quick fixes remove the field of a subscription that runs
/// once and its assignment; declare the field of a subscription that can
/// run again and write the subscription to it, which
/// `service_stream_resubscribe` then cancels first; and on a field of the
/// wrong shape, rename it and its uses, make it nullable, drop `late` and
/// `final`, and move it to the bottom of the class.
final class ServiceStreamSubscriptionField extends AnalysisRule {
  /// The diagnostic: `{0}` is what is wrong, `{1}` how to fix it.
  static const LintCode code = LintCode(
    'service_stream_subscription_field',
    '{0}',
    correctionMessage: '{1}',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceStreamSubscriptionField()
    : super(
        name: 'service_stream_subscription_field',
        description:
            'A subscription that runs once is kept in no field; one that can run again is kept in a private, '
            'nullable _<what>Sub field, declared last.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));

  /// The fields of [service] that keep only subscriptions that run once,
  /// each with the first of them.
  static Map<FieldElement, ServiceListen> fieldsOfOnce({
    required ServiceDeclaration service,
    required CompilationUnit unit,
  }) {
    final once = <FieldElement, ServiceListen>{};
    final again = <FieldElement>{};
    for (final listen in ServiceListen.of(service: service, unit: unit)) {
      final field = listen.field;
      if (field == null) continue;
      if (ListenToMethod.runsOnce(listen: listen, service: service, unit: unit)) {
        once.putIfAbsent(field, () => listen);
      } else {
        again.add(field);
      }
    }
    return <FieldElement, ServiceListen>{
      for (final entry in once.entries)
        if (!again.contains(entry.key)) entry.key: entry.value,
    };
  }

  /// The subscriptions of [service] that can run again and are kept in no
  /// field. A listen of an event that can run again is left to
  /// `event_listen_in_init`.
  static List<ServiceListen> unkeptOf({required ServiceDeclaration service, required CompilationUnit unit}) =>
      <ServiceListen>[
        for (final listen in ServiceListen.of(service: service, unit: unit))
          if (listen.field == null &&
              !EventDeclaration.isEventListen(listen.node) &&
              !ListenToMethod.runsOnce(listen: listen, service: service, unit: unit))
            listen,
      ];

  /// The name of the field that keeps [listen], `_networkSub` for
  /// `listenToNetwork`.
  static String fieldNameOf(ServiceListen listen) {
    final method = listen.method.name.lexeme;
    final listenTo = StreamListen.isListenerName(method) ? method : StreamListen.nameOf(listen.node);
    final what = listenTo.substring(StreamListen.prefix.length);
    return '_${what[0].toLowerCase()}${what.substring(1)}Sub';
  }
}

/// Reports the subscriptions that break [ServiceStreamSubscriptionField].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceStreamSubscriptionField rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final service in ServiceDeclaration.inUnit(node)) {
      for (final listen in ServiceStreamSubscriptionField.unkeptOf(service: service, unit: node)) {
        final name = ServiceStreamSubscriptionField.fieldNameOf(listen);
        rule.reportAtNode(
          listen.node.methodName,
          arguments: <Object>[
            "The subscription of '${listen.method.name.lexeme}' can run again and is kept in no field: a "
                'subscription that can run again is kept in a field, to cancel it before it subscribes again.',
            "Declare 'StreamSubscription<T>? $name;' at the bottom of '${service.name.lexeme}', and write the "
                'subscription to it.',
          ],
        );
      }
      final once = ServiceStreamSubscriptionField.fieldsOfOnce(service: service, unit: node);
      for (final field in SubscriptionField.of(service: service, unit: node)) {
        final element = field.variable.declaredFragment?.element;
        final listen = once[element];
        final name = field.variable.name.lexeme;
        if (listen != null) {
          rule.reportAtToken(
            field.variable.name,
            arguments: <Object>[
              "'$name' keeps the subscription of '${listen.method.name.lexeme}', which runs once: a subscription "
                  'that runs once is never cancelled, so it is kept in no field.',
              "Remove '$name' and its assignment.",
            ],
          );
          continue;
        }
        if (field.problems.isEmpty) continue;
        final problems = field.problems.length == 1
            ? field.problems.single
            : '${field.problems.sublist(0, field.problems.length - 1).join(', ')} and ${field.problems.last}';
        rule.reportAtToken(
          field.variable.name,
          arguments: <Object>[
            "'$name' $problems: a service keeps a subscription that can run again in a private, nullable field "
                "named '_<what>Sub', declared last in its class.",
            "Declare it 'StreamSubscription<T>? ${field.expectedName};' at the bottom of the class.",
          ],
        );
      }
    }
  }
}
