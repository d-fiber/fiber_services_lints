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
import 'package:fiber_services_lints/src/analysis/services/listener_method.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a statement that a method of a service holds besides its
/// subscription to a stream: a `listenTo` method is one statement,
/// `_networkSub = stream.listen(handler)` or `stream.listen(handler)`, so
/// its name says all it does, and each other step is a method of its own.
///
/// Bad:
///
/// ```dart
/// extension on SyncServiceImpl {
///   void listenToNetwork() {
///     _networkSub = daemon.network.stream.listen(syncWhenOnline);
///     log.sync.following();
///     _userSub = sdk.user.listen((user) => _user.value = user);
///   }
/// }
/// ```
///
/// Good:
///
/// ```dart
/// @override
/// Future<void> init() async {
///   listenToNetwork();
///   logFollowing();
///   listenToUser();
/// }
///
/// extension on SyncServiceImpl {
///   void listenToNetwork() => _networkSub = daemon.network.stream.listen(syncWhenOnline);
///
///   void logFollowing() => log.sync.following();
///
///   void listenToUser() => _userSub = sdk.user.listen((user) => _user.value = user);
/// }
/// ```
///
/// Each statement besides the subscription is reported, a second
/// subscription too. The subscription itself is reported when it is
/// written in something else, such as an `if` or a cascade. The two
/// statements that cancel and reset the field first, which
/// `service_stream_resubscribe` asks for, are part of it. A block of one
/// statement becomes `=>` through `prefer_arrow_body` of fiber_lint. The
/// quick fix moves a second subscription to a method `listenTo` of its own,
/// and the other statements together to one method named after the first,
/// called right after the method where it is called, when it is called at
/// one place and the statements read no local variable.
final class ServiceStreamListenerAlone extends AnalysisRule {
  /// The diagnostic: `{0}` is the method.
  static const LintCode code = LintCode(
    'service_stream_listener_alone',
    "'{0}' subscribes to a stream: it holds that one subscription, written alone, and nothing else.",
    correctionMessage: "Move this statement out of '{0}', to a method called right after it.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceStreamListenerAlone()
    : super(
        name: 'service_stream_listener_alone',
        description: 'A method of a service that subscribes to a stream holds that subscription alone.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the statements that break [ServiceStreamListenerAlone].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceStreamListenerAlone rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final service in ServiceDeclaration.inUnit(node)) {
      for (final listener in ListenerMethod.of(service: service, unit: node)) {
        final name = <Object>[listener.method.name.lexeme];
        if (!listener.isPlainSubscription) {
          final body = listener.method.body;
          final subscription = listener.subscription;
          rule.reportAtNode(subscription ?? (body is ExpressionFunctionBody ? body.expression : body), arguments: name);
        }
        for (final statement in listener.extra) {
          rule.reportAtNode(statement, arguments: name);
        }
      }
    }
  }
}
