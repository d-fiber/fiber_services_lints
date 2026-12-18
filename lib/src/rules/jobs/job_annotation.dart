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
import 'package:fiber_services_lints/src/analysis/naming/snake_case.dart';
import 'package:fiber_services_lints/src/analysis/services/job_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a job without `@Job`: the builder registers only the jobs
/// annotated with it, so `Jobs.enqueue` would throw `unknownJob` when it
/// runs.
///
/// Bad:
///
/// ```dart
/// final class UploadPhoto extends JobTask { ... }
/// ```
///
/// Good:
///
/// ```dart
/// @Job('upload_photo')
/// final class UploadPhoto extends JobTask { ... }
/// ```
///
/// The quick fix writes `@Job('<the class in snake_case>')`. The name is
/// what the jobs kept on the device are found by: keep it once a version
/// is shipped.
final class JobAnnotation extends AnalysisRule {
  /// The diagnostic: `{0}` is the job, `{1}` its name in snake_case.
  static const LintCode code = LintCode(
    'job_annotation',
    "'{0}' extends 'JobTask' without '@Job', so the builder never registers it and 'Jobs.enqueue' throws.",
    correctionMessage: "Annotate it with '@Job('{1}')'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  JobAnnotation() : super(name: 'job_annotation', description: "A job is annotated with '@Job'.");

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the jobs that break [JobAnnotation].
final class _Visitor extends SimpleAstVisitor<void> {
  final JobAnnotation rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final job in JobDeclaration.inUnit(node)) {
      if (job.annotation != null) continue;
      rule.reportAtToken(job.node.namePart.typeName, arguments: <Object>[job.name, SnakeCase.of(job.name)]);
    }
  }
}
