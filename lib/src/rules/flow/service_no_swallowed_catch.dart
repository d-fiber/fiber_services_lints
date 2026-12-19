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
import 'package:fiber_services_lints/src/analysis/services/service_scope.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a `catch` of a service that neither throws the error again
/// nor logs it: the failure is lost, and nothing, in the console or in the
/// logs sent from a device, says it happened.
///
/// Bad:
///
/// ```dart
/// Future<void> sendReceipt(int amountCents) async {
///   try {
///     await _mailer.send(amountCents);
///   } catch (error) {
///     _isBusy.value = false;
///   }
/// }
/// ```
///
/// Good:
///
/// ```dart
/// Future<void> sendReceipt(int amountCents) async {
///   try {
///     await _mailer.send(amountCents);
///   } catch (error) {
///     log.payment.receiptFailed(error: '$error');
///     _isBusy.value = false;
///   }
/// }
/// ```
///
/// A `catch` logs with `log`, a typed message of the group of the service
/// as `typed_log_messages_only` asks, or ends with `rethrow` or `throw`.
/// The implementation and the extensions on it are read.
final class ServiceNoSwallowedCatch extends AnalysisRule {
  /// The diagnostic: `{0}` is the member the catch is in.
  static const LintCode code = LintCode(
    'service_no_swallowed_catch',
    "This catch in '{0}' neither logs the error nor throws it again: the failure is lost, and nothing says it "
        'happened.',
    correctionMessage:
        "Log it with a typed message of the group of the service, such as 'log.<group>.{0}Failed(error: "
        "'\$error')', or end the catch with 'rethrow'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceNoSwallowedCatch()
    : super(name: 'service_no_swallowed_catch', description: 'A catch of a service logs the error or rethrows it.');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the catches that break [ServiceNoSwallowedCatch].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceNoSwallowedCatch rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final scope in ServiceScope.inUnit(node)) {
      for (final member in scope.allMembers) {
        if (member is! MethodDeclaration) continue;
        final catches = _Catches();
        member.body.accept(catches);
        for (final clause in catches.clauses) {
          final handling = _Handling();
          clause.body.accept(handling);
          if (handling.isHandled) continue;
          rule.reportAtToken(clause.onKeyword ?? clause.catchKeyword!, arguments: <Object>[member.name.lexeme]);
        }
      }
    }
  }
}

/// Collects the catch clauses of a body.
final class _Catches extends RecursiveAstVisitor<void> {
  final List<CatchClause> clauses = <CatchClause>[];

  @override
  void visitCatchClause(CatchClause node) {
    clauses.add(node);
    super.visitCatchClause(node);
  }
}

/// Whether a catch logs or throws.
final class _Handling extends RecursiveAstVisitor<void> {
  bool isHandled = false;

  @override
  void visitRethrowExpression(RethrowExpression node) => isHandled = true;

  @override
  void visitThrowExpression(ThrowExpression node) => isHandled = true;

  /// The names that write a log: the `log` of the service, and `Logan` or
  /// the `Log` of fiber_log 1.
  static const List<String> _loggers = <String>['log', 'Logan', 'Log'];

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (!_loggers.contains(node.name) || node.inDeclarationContext()) return;
    isHandled = true;
  }

  @override
  void visitCatchClause(CatchClause node) {}

  @override
  void visitFunctionExpression(FunctionExpression node) {}
}
