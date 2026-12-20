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
import 'package:fiber_services_lints/src/analysis/services/job_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on an `every` that does not return a constant, positive
/// `Duration`: the queue reads it at each start to schedule the job, and an
/// interval that is not positive stops the start.
///
/// Bad:
///
/// ```dart
/// @override
/// Duration? get every => Duration(hours: _hours);
/// ```
///
/// Good:
///
/// ```dart
/// @override
/// Duration? get every => const Duration(hours: 6);
/// ```
///
/// `null` is allowed: the job is then not periodic. There is no quick fix:
/// only the developer knows the interval.
final class JobEveryConstant extends AnalysisRule {
  /// The diagnostic: `{0}` is the job, `{1}` what its `every` returns.
  static const LintCode code = LintCode(
    'job_every_constant',
    "The 'every' of '{0}' {1}: the queue schedules the job from a constant, positive interval.",
    correctionMessage: "Return a constant, positive 'Duration', such as 'const Duration(hours: 6)'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  JobEveryConstant()
    : super(name: 'job_every_constant', description: "The 'every' of a job returns a constant, positive Duration.");

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));

  /// What is wrong with what the getter [every] returns, or null when it is
  /// a constant `Duration` above zero, or `null`.
  static String? faultOf(MethodDeclaration every) {
    final returned = _returnedOf(every.body);
    if (returned == null) return 'does more than return a value';
    final value = returned.computeConstantValue()?.value;
    if (value == null) return 'returns a value that is not constant';
    if (value.isNull) return null;
    final microseconds = value.getField('inMicroseconds')?.toIntValue() ?? _microsecondsOf(returned);
    if (microseconds == null) return null;
    return microseconds > 0 ? null : 'returns an interval that is not positive';
  }

  /// The microseconds per unit of the named parameters of `Duration`.
  static const Map<String, int> _units = <String, int>{
    'days': Duration.microsecondsPerDay,
    'hours': Duration.microsecondsPerHour,
    'minutes': Duration.microsecondsPerMinute,
    'seconds': Duration.microsecondsPerSecond,
    'milliseconds': Duration.microsecondsPerMillisecond,
    'microseconds': 1,
  };

  /// The microseconds of `Duration(...)` written in [expression], from its
  /// arguments, for a `Duration` whose value does not tell them.
  static int? _microsecondsOf(Expression expression) {
    if (expression is! InstanceCreationExpression || expression.constructorName.type.name.lexeme != 'Duration') {
      return null;
    }
    var total = 0;
    for (final argument in expression.argumentList.arguments) {
      if (argument is! NamedArgument) return null;
      final unit = _units[argument.name.lexeme];
      final count = argument.argumentExpression.computeConstantValue()?.value?.toIntValue();
      if (unit == null || count == null) return null;
      total += unit * count;
    }
    return total;
  }

  static Expression? _returnedOf(FunctionBody body) {
    if (body is ExpressionFunctionBody) return body.expression;
    if (body is! BlockFunctionBody) return null;
    final statements = body.block.statements;
    if (statements.length != 1) return null;
    final statement = statements.single;
    return statement is ReturnStatement ? statement.expression : null;
  }
}

/// Reports the jobs that break [JobEveryConstant].
final class _Visitor extends SimpleAstVisitor<void> {
  final JobEveryConstant rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final job in JobDeclaration.inUnit(node)) {
      final every = job.getterOf('every');
      final fault = every == null ? null : JobEveryConstant.faultOf(every);
      if (every == null || fault == null) continue;
      rule.reportAtToken(every.name, arguments: <Object>[job.name, fault]);
    }
  }
}
