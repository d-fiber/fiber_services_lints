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
import 'package:fiber_services_lints/src/analysis/services/stream_listen.dart';

/// A warning on an override of a service with more than one guard, an `if`
/// that returns or throws: the conditions under which the service acts are
/// then spread over the override, and the next one adds a third. They go
/// into one method of the extension that says what they check.
///
/// Bad:
///
/// ```dart
/// @override
/// Future<void> vote({required PollId pollId, required OptionId optionId}) async {
///   if (hasVoted(pollId)) return;
///   if (isClosed(pollId)) return;
///   await recordVote(pollId: pollId, optionId: optionId);
/// }
/// ```
///
/// Good:
///
/// ```dart
/// @override
/// Future<void> vote({required PollId pollId, required OptionId optionId}) async {
///   if (!canVote(pollId)) return;
///   await recordVote(pollId: pollId, optionId: optionId);
/// }
///
/// extension on PollServiceImpl {
///   bool canVote(PollId pollId) => !hasVoted(pollId) && !isClosed(pollId);
/// }
/// ```
///
/// A guard is an `if` with no `else` whose body is a `return` or a `throw`.
/// The guards written at any depth of the override count.
final class ServiceOverrideSingleGuard extends AnalysisRule {
  /// The diagnostic: `{0}` is the override, `{1}` how many guards it has,
  /// `{2}` its name with a capital.
  static const LintCode code = LintCode(
    'service_override_single_guard',
    "'{0}' has {1} guards: an override keeps one, and the checks go into a method of the extension.",
    correctionMessage:
        "Move the checks into a method of the extension, such as 'can{2}()', and guard with "
        "'if (!can{2}()) return;'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceOverrideSingleGuard()
    : super(name: 'service_override_single_guard', description: 'An override of a service keeps one guard.');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the overrides that break [ServiceOverrideSingleGuard].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceOverrideSingleGuard rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final scope in ServiceScope.inUnit(node)) {
      for (final member in scope.members) {
        if (member is! MethodDeclaration || !ServiceScope.isOverride(member)) continue;
        final guards = _Guards();
        member.body.accept(guards);
        if (guards.found.length < 2) continue;
        final name = member.name.lexeme;
        rule.reportAtToken(
          guards.found[1].ifKeyword,
          arguments: <Object>[name, guards.found.length, StreamListen.capitalized(name)],
        );
      }
    }
  }
}

/// Collects the guards of a body.
final class _Guards extends RecursiveAstVisitor<void> {
  final List<IfStatement> found = <IfStatement>[];

  @override
  void visitIfStatement(IfStatement node) {
    if (node.elseStatement == null && _isExit(node.thenStatement)) found.add(node);
    super.visitIfStatement(node);
  }

  @override
  void visitFunctionExpression(FunctionExpression node) {}

  static bool _isExit(Statement statement) => switch (statement) {
    ReturnStatement() => true,
    ExpressionStatement(expression: ThrowExpression()) => true,
    Block(statements: <Statement>[final only]) => _isExit(only),
    _ => false,
  };
}
