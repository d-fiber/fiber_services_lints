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
import 'package:fiber_services_lints/src/analysis/services/job_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on `JobOutcome.retry()` in a job whose `retry` is
/// `RetryPolicy.none()`: such a job has a single attempt, so the queue
/// fails it for good instead of trying again.
///
/// Bad:
///
/// ```dart
/// @override
/// RetryPolicy get retry => const RetryPolicy.none();
///
/// @override
/// Future<JobOutcome> run(JobContext context) async =>
///     isOnline ? const JobOutcome.done() : const JobOutcome.retry();
/// ```
///
/// Good:
///
/// ```dart
/// @override
/// RetryPolicy get retry => const RetryPolicy.exponential(attempts: 5);
///
/// @override
/// Future<JobOutcome> run(JobContext context) async =>
///     isOnline ? const JobOutcome.done() : const JobOutcome.retry();
/// ```
///
/// There is no quick fix: the job either gets attempts or fails.
final class JobRetryWithoutAttempts extends AnalysisRule {
  /// The diagnostic: `{0}` is the job.
  static const LintCode code = LintCode(
    'job_retry_without_attempts',
    "'{0}' answers 'JobOutcome.retry()' but its retry is 'RetryPolicy.none()', so the queue fails it for good.",
    correctionMessage: "Give '{0}' a retry policy with attempts, or answer 'JobOutcome.fail(reason)'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  JobRetryWithoutAttempts()
    : super(
        name: 'job_retry_without_attempts',
        description: "A job answers 'JobOutcome.retry()' only when its retry policy allows another attempt.",
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));

  /// Whether [expression] builds the constructor [name] of the class
  /// [type] of fiber_services.
  static bool isBuilding({required Expression? expression, required String type, required String name}) {
    if (expression is! InstanceCreationExpression) return false;
    final element = expression.constructorName.element;
    final owner = element?.enclosingElement;
    return element is ConstructorElement &&
        element.name == name &&
        owner?.name == type &&
        ServiceDeclaration.isFromFiberServices(owner);
  }
}

/// Reports the jobs that break [JobRetryWithoutAttempts].
final class _Visitor extends SimpleAstVisitor<void> {
  final JobRetryWithoutAttempts rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final job in JobDeclaration.inUnit(node)) {
      final body = job.getterOf('retry')?.body;
      final returned = body is ExpressionFunctionBody ? body.expression : null;
      if (!JobRetryWithoutAttempts.isBuilding(expression: returned, type: 'RetryPolicy', name: 'none')) continue;
      job.node.accept(_Retries(rule: rule, job: job.name));
    }
  }
}

/// Finds each `JobOutcome.retry()` of a job.
final class _Retries extends RecursiveAstVisitor<void> {
  final JobRetryWithoutAttempts rule;
  final String job;

  _Retries({required this.rule, required this.job});

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (JobRetryWithoutAttempts.isBuilding(expression: node, type: 'JobOutcome', name: 'retry')) {
      rule.reportAtNode(node, arguments: <Object>[job]);
    }
    super.visitInstanceCreationExpression(node);
  }
}
