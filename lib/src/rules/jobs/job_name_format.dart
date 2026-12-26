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

import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/error/error.dart';
import 'package:fiber_lint/rule_kit.dart';
import 'package:fiber_services_lints/src/analysis/jobs/job_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on the name of a `@Job` that the queue would refuse, or that
/// another job of the file already has: the name is what the jobs kept on
/// the device are found by, made of lowercase letters, digits and
/// underscores, starting with a letter, and unique in the app.
///
/// Bad:
///
/// ```dart
/// @Job(name: 'UploadPhoto')
/// final class UploadPhoto extends JobTask { ... }
/// ```
///
/// Good:
///
/// ```dart
/// @Job(name: 'upload_photo')
/// final class UploadPhoto extends JobTask { ... }
/// ```
///
/// The rule sees one file at a time: the build refuses two jobs of one name
/// in two files. There is no quick fix: a name already shipped stays.
final class JobNameFormat extends CodeRule {
  /// The diagnostic: `{0}` is the name, `{1}` what is wrong with it.
  static const LintCode code = LintCode(
    'job_name_format',
    "The job name '{0}' {1}: a job is saved under a name of lowercase letters, digits and underscores, unique in "
        'the app.',
    correctionMessage: "Name it in snake_case, starting with a letter, such as 'upload_photo', once per app.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The names the queue accepts.
  static final RegExp format = RegExp(r'^[a-z][a-z0-9_]*$');

  /// The rule, as the plugin registers it.
  JobNameFormat() : super(code: code, description: 'A job name is in snake_case and unique in the app.');

  /// The name [annotation] gives its job: the `name:` of
  /// `@Job(name: 'upload_photo')`, `null` without one.
  static Expression? nameOf(Annotation? annotation) {
    for (final argument in annotation?.arguments?.arguments ?? const <Expression>[]) {
      if (argument is NamedArgument && argument.name.lexeme == 'name') return argument.argumentExpression;
    }
    return null;
  }

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(rule: this, context: context));
}

/// Reports the names that break [JobNameFormat].
final class _Visitor extends RuleVisitor<JobNameFormat> {
  _Visitor({required super.rule, required super.context});

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    final seen = <String>[];
    for (final job in JobDeclaration.inUnit(node)) {
      final argument = JobNameFormat.nameOf(job.annotation);
      if (argument is! SimpleStringLiteral) continue;
      final name = argument.value;
      final fault = !JobNameFormat.format.hasMatch(name)
          ? 'is not in snake_case starting with a letter'
          : (seen.contains(name) ? 'names another job of this file too' : null);
      seen.add(name);
      if (fault != null) rule.reportAtNode(argument, arguments: <Object>[name, fault]);
    }
  }
}
