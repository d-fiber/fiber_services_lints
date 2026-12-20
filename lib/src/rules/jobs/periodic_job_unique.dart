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

/// A warning on a periodic job that overrides `unique`: the queue keeps a
/// single job per periodic task, under the name of its `@Job`, so a key
/// counts for nothing.
///
/// Bad:
///
/// ```dart
/// @Job('daily_backup')
/// final class DailyBackup extends JobTask {
///   const DailyBackup();
///
///   @override
///   Duration? get every => const Duration(days: 1);
///
///   @override
///   JobKey? get unique => const JobKey('backup');
/// }
/// ```
///
/// Good:
///
/// ```dart
/// @Job('daily_backup')
/// final class DailyBackup extends JobTask {
///   const DailyBackup();
///
///   @override
///   Duration? get every => const Duration(days: 1);
/// }
/// ```
///
/// The quick fix deletes the getter.
final class PeriodicJobUnique extends AnalysisRule {
  /// The diagnostic: `{0}` is the job.
  static const LintCode code = LintCode(
    'periodic_job_unique',
    "'{0}' is periodic, so its 'unique' counts for nothing: the queue keeps one job per periodic task.",
    correctionMessage: "Delete the 'unique' of '{0}'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  PeriodicJobUnique() : super(name: 'periodic_job_unique', description: "A periodic job does not override 'unique'.");

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the jobs that break [PeriodicJobUnique].
final class _Visitor extends SimpleAstVisitor<void> {
  final PeriodicJobUnique rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final job in JobDeclaration.inUnit(node)) {
      final unique = job.getterOf('unique');
      if (unique == null || !job.isPeriodic) continue;
      rule.reportAtToken(unique.name, arguments: <Object>[job.name]);
    }
  }
}
