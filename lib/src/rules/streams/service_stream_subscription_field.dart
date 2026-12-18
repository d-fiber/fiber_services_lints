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
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_listen.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';
import 'package:fiber_services_lints/src/analysis/services/subscription_field.dart';

/// A warning on a subscription to a stream that a service does not keep as
/// it should: each one is kept in a field, so `dispose()` can cancel it, and
/// that field is private, named `_<what>Sub`, nullable, neither `late` nor
/// `final`, and declared last in the class, below `dispose`.
///
/// Bad:
///
/// ```dart
/// @Service()
/// final class SyncServiceImpl extends ServiceImpl implements SyncService {
///   late StreamSubscription<NetworkState> _networkChanges;
///   ...
/// }
///
/// extension on SyncServiceImpl {
///   void listenToUser() => sdk.user.listen(showUser);
/// }
/// ```
///
/// Good:
///
/// ```dart
/// @Service()
/// final class SyncServiceImpl extends ServiceImpl implements SyncService {
///   ...
///   @override
///   Future<void> dispose() => cancelSubscriptions();
///
///   StreamSubscription<NetworkState>? _networkSub;
///   StreamSubscription<User>? _userSub;
/// }
///
/// extension on SyncServiceImpl {
///   void listenToUser() => _userSub = sdk.user.listen(showUser);
/// }
/// ```
///
/// A field that keeps a subscription is set when the service subscribes, and
/// set back to `null` when it subscribes again, so it is nullable and never
/// `late` nor `final`. The quick fix on a field renames it and its uses,
/// makes it nullable, drops `late` and `final`, and moves it to the bottom
/// of the class. A `listen` whose subscription is kept nowhere has no fix:
/// declare the field, then write the subscription to it.
final class ServiceStreamSubscriptionField extends AnalysisRule {
  /// The diagnostic: `{0}` is what breaks the rule, such as
  /// `'_networkChanges' is late`.
  static const LintCode code = LintCode(
    'service_stream_subscription_field',
    '{0}: a service keeps each subscription to a stream in a private, nullable field named '
        "'_<what>Sub', declared last in its class.",
    correctionMessage: '{1}',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceStreamSubscriptionField()
    : super(
        name: 'service_stream_subscription_field',
        description: 'A service keeps each subscription in a private, nullable _<what>Sub field, declared last.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the subscriptions that break [ServiceStreamSubscriptionField].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceStreamSubscriptionField rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final service in ServiceDeclaration.inUnit(node)) {
      for (final listen in ServiceListen.of(service: service, unit: node)) {
        if (listen.field != null) continue;
        rule.reportAtNode(
          listen.node.methodName,
          arguments: <Object>[
            "This subscription is kept in no field of '${service.name.lexeme}'",
            "Declare a field 'StreamSubscription<T>? _<what>Sub;' at the bottom of the class, and write the "
                'subscription to it.',
          ],
        );
      }
      for (final field in SubscriptionField.of(service: service, unit: node)) {
        if (field.problems.isEmpty) continue;
        final problems = field.problems.length == 1
            ? field.problems.single
            : '${field.problems.sublist(0, field.problems.length - 1).join(', ')} and ${field.problems.last}';
        rule.reportAtToken(
          field.variable.name,
          arguments: <Object>[
            "'${field.variable.name.lexeme}' $problems",
            "Declare it 'StreamSubscription<T>? ${field.expectedName};' at the bottom of the class.",
          ],
        );
      }
    }
  }
}
