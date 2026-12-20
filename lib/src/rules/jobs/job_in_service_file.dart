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

/// A warning on a job declared anywhere else than in the file of the
/// service that adds it.
///
/// A job is a step of its service that runs later: it reads what the
/// service reads, and the service is the only one that adds it, through
/// the `jobs` the build writes for the jobs of its file. Kept
/// in the file of the service, above its contract, the job is found where
/// its service is, and nothing else depends on it; `service_file_order`
/// places it after the log messages.
///
/// Bad:
///
/// ```dart
/// // lib/src/jobs/upload_photo.dart
/// @Job('upload_photo')
/// final class UploadPhoto extends JobTask { ... }
/// ```
///
/// Good:
///
/// ```dart
/// // lib/src/photos/photo_service.dart
/// @Job('upload_photo')
/// final class UploadPhoto extends JobTask { ... }
///
/// abstract interface class PhotoService { ... }
///
/// @Service()
/// final class PhotoServiceImpl extends ServiceImpl implements PhotoService { ... }
///
/// extension on PhotoServiceImpl {
///   Future<JobId> enqueueUploadPhoto(PhotoId photo) => jobs.photos.uploadPhoto.add(UploadPhoto(photo));
/// }
/// ```
///
/// A periodic job, which overrides `every`, is added by the queue: it stays
/// in the file of the service whose work it does, the one it reads with
/// `context.service`, even though no service adds it. There is no quick
/// fix: only the developer knows which service it belongs to.
final class JobInServiceFile extends AnalysisRule {
  /// The diagnostic: `{0}` is the job, `{1}` where it is.
  static const LintCode code = LintCode(
    'job_in_service_file',
    "'{0}' {1}: a job is declared in the file of the service that adds it, above its contract.",
    correctionMessage: "Move '{0}' above the contract of the service that adds it.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  JobInServiceFile()
    : super(name: 'job_in_service_file', description: 'A job is declared in the file of the service that adds it.');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the jobs that break [JobInServiceFile].
final class _Visitor extends SimpleAstVisitor<void> {
  final JobInServiceFile rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    final jobs = JobDeclaration.inUnit(node);
    if (jobs.isEmpty) return;
    final hasService = ServiceDeclaration.inUnit(node).isNotEmpty;
    for (final job in jobs) {
      final where = !hasService
          ? 'is declared in a file without service'
          : (job.isPeriodic || _isUsed(unit: node, job: job) ? null : 'is not added in the file of its service');
      if (where == null) continue;
      rule.reportAtToken(job.node.namePart.typeName, arguments: <Object>[job.name, where]);
    }
  }

  static bool _isUsed({required CompilationUnit unit, required JobDeclaration job}) {
    final finder = _UseFinder(job.element);
    for (final declaration in unit.declarations) {
      if (declaration != job.node) declaration.accept(finder);
    }
    return finder.isFound;
  }
}

/// Finds a use of a job: its type, or a call of its constructor.
final class _UseFinder extends RecursiveAstVisitor<void> {
  final ClassElement job;
  bool isFound = false;

  _UseFinder(this.job);

  @override
  void visitNamedType(NamedType node) {
    if (node.element == job) isFound = true;
    super.visitNamedType(node);
  }
}
