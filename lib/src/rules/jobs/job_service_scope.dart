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
import 'package:fiber_services_lints/src/rules/jobs/service_no_jobs_facade.dart';

/// A warning when a job reads another service than the one of its file, or
/// when a service builds a job of another file to add it.
///
/// A job is a step of the service of its file: it reads that service with
/// `context.service`, the same object the app uses or the fake of a test,
/// and only that service adds it. A job that needs another service asks
/// the service of its file, which receives it in its constructor.
///
/// Bad:
///
/// ```dart
/// // lib/src/backup/backup_service.dart
/// @Job('daily_backup')
/// final class DailyBackup extends JobTask {
///   @override
///   Future<JobOutcome> run(JobContext context) async {
///     await context.service<UploadService>().send();
///     return const JobOutcome.done();
///   }
/// }
/// ```
///
/// Good:
///
/// ```dart
/// // lib/src/backup/backup_service.dart
/// @Job('daily_backup')
/// final class DailyBackup extends JobTask {
///   @override
///   Future<JobOutcome> run(JobContext context) async {
///     await context.service<BackupService>().backUp();
///     return const JobOutcome.done();
///   }
/// }
/// ```
///
/// The build refuses the same `context.service`; the rule says it in the
/// editor. There is no quick fix: only the developer knows which service
/// should do the work.
final class JobServiceScope extends AnalysisRule {
  /// The diagnostic: `{0}` is the code, `{1}` why it is wrong, `{2}` what
  /// to do.
  static const LintCode code = LintCode(
    'job_service_scope',
    "'{0}' {1}: a job reads, and is added by, the service of its own file only.",
    correctionMessage: '{2}',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  JobServiceScope()
    : super(
        name: 'job_service_scope',
        description: 'A job reads the service of its file, and only that service adds it.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));

  /// Whether [node] is `context.service<T>()` on a `JobContext` of
  /// fiber_services.
  static bool isServiceRead(MethodInvocation node) {
    if (node.methodName.name != 'service') return false;
    final target = node.realTarget?.staticType?.element;
    return target is ClassElement && target.name == 'JobContext' && ServiceDeclaration.isFromFiberServices(target);
  }
}

/// Reports the reads and the jobs that break [JobServiceScope].
final class _Visitor extends SimpleAstVisitor<void> {
  final JobServiceScope rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    final source = ServiceSource.of(node);
    if (source == null) return;
    final contracts = <InterfaceElement>[
      for (final service in ServiceDeclaration.inUnit(node))
        ServiceDeclaration.contractOf(service.element) ?? service.element,
    ];
    node.accept(_Uses(rule: rule, contracts: contracts, source: source));
  }
}

/// Finds the reads of another service in a job, and the jobs of another
/// file built in a service.
final class _Uses extends RecursiveAstVisitor<void> {
  final JobServiceScope rule;
  final List<InterfaceElement> contracts;
  final ServiceSource source;

  _Uses({required this.rule, required this.contracts, required this.source});

  @override
  void visitMethodInvocation(MethodInvocation node) {
    super.visitMethodInvocation(node);
    if (!JobServiceScope.isServiceRead(node) || JobDeclaration.enclosing(node) == null) return;
    final read = node.typeArgumentTypes?.firstOrNull?.element;
    if (read == null || contracts.contains(read)) return;
    final names = <String>[for (final contract in contracts) contract.name ?? ''];
    rule.reportAtNode(
      node,
      arguments: <Object>[
        node.toSource(),
        contracts.isEmpty ? 'reads a service from a file without service' : 'reads another service than its file',
        contracts.isEmpty
            ? "Move the job into the file of '${read.name}'."
            : "Read 'context.service<${names.first}>()', which receives '${read.name}' in its constructor.",
      ],
    );
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    super.visitInstanceCreationExpression(node);
    final job = node.constructorName.type.element;
    if (job is! ClassElement || !JobDeclaration.isJob(job) || source.declares(job)) return;
    if (!ServiceNoJobsFacade.isInService(node)) return;
    rule.reportAtNode(
      node,
      arguments: <Object>[
        node.toSource(),
        "builds '${job.name}', a job of another file",
        "Ask the service of the file of '${job.name}' to add it.",
      ],
    );
  }
}
