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
import 'package:fiber_services_lints/src/analysis/services/handler_size.dart';
import 'package:fiber_services_lints/src/analysis/services/misplaced_handler.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on the handler of a subscription written in the wrong place:
/// a simple handler is a function written in the `listen`, where it reads
/// at once, and a complex one is a method of the extension, given by name,
/// so the `listenTo` method stays one line.
///
/// Bad:
///
/// ```dart
/// extension on SyncServiceImpl {
///   void listenToUser() => _userSub = sdk.user.listen(showUser);
///
///   void showUser(User user) => _user.value = user;
///
///   void listenToNetwork() => _networkSub = daemon.network.stream.listen((network) {
///     for (final task in _tasks.value) { ... }
///   });
/// }
/// ```
///
/// Good:
///
/// ```dart
/// extension on SyncServiceImpl {
///   void listenToUser() => _userSub = sdk.user.listen((user) => _user.value = user);
///
///   void listenToNetwork() => _networkSub = daemon.network.stream.listen(onNetwork);
///
///   void onNetwork(NetworkState network) {
///     for (final task in _tasks.value) { ... }
///   }
/// }
/// ```
///
/// A handler is simple with at most [HandlerSize.maxSimpleStatements]
/// statements and no loop, `try`, `switch` nor function of its own. A
/// subscription nested in it counts as one statement, with the two lines
/// that cancel the previous one, and its own handler is judged apart. A
/// method given by name is reported only when that `listen` is its one
/// use. The quick fixes write the method in the `listen` and remove it, or
/// move the function to a method `on` and what the stream gives, such as
/// `onNetwork`, when it reads no local variable.
final class ServiceStreamListenerHandler extends AnalysisRule {
  /// The diagnostic: `{0}` says what the handler is and where it goes.
  static const LintCode code = LintCode(
    'service_stream_listener_handler',
    '{0}: a simple handler is a function written in the listen, a complex one a method of the extension given by '
        'name.',
    correctionMessage: '{1}',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceStreamListenerHandler()
    : super(
        name: 'service_stream_listener_handler',
        description: 'A simple handler is written in the listen, a complex one is a method of the extension.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the handlers that break [ServiceStreamListenerHandler].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceStreamListenerHandler rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final service in ServiceDeclaration.inUnit(node)) {
      for (final misplaced in MisplacedHandler.of(service: service, unit: node)) {
        final method = misplaced.method;
        final handler = misplaced.handler;
        if (method == null && handler is FunctionExpression) {
          rule.reportAtNode(
            handler.parameters ?? handler,
            arguments: <Object>[
              'This handler is complex, with ${misplaced.size.reason}',
              'Move it to a method of the extension and give that method to the listen by name.',
            ],
          );
        } else if (method != null) {
          rule.reportAtNode(
            handler,
            arguments: <Object>[
              "'${method.name.lexeme}' is simple and handles only this subscription",
              "Write it as a function in the listen, and remove '${method.name.lexeme}'.",
            ],
          );
        }
      }
    }
  }
}
