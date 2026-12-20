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
import 'package:fiber_services_lints/src/analysis/services/job_members.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on the static `Jobs` read in a service: a service adds the jobs
/// of its file, and reads or changes any job, through its `jobs` getter,
/// while `Jobs` is what the screens read.
///
/// Bad:
///
/// ```dart
/// extension on BackupServiceImpl {
///   Future<JobId> upload(String name) => Jobs.enqueue(task: UploadBackup(name));
///
///   Future<bool> stop(JobId id) => Jobs.cancel(id);
/// }
/// ```
///
/// Good:
///
/// ```dart
/// extension on BackupServiceImpl {
///   Future<JobId> upload(String name) => jobs.backup.uploadBackup.add(UploadBackup(name));
///
///   Future<bool> stop(JobId id) => jobs.cancel(id);
/// }
/// ```
///
/// The quick fix writes `jobs.cancel`, `jobs.retry`, `jobs.pending` and the
/// other reads, and `jobs.<folders>.<job>.add(...)` for a job of the file
/// built in place, its `after` and `runAt` kept. A periodic job, or a job of
/// another file, is left to the developer: the queue adds the first, and
/// the service of the other file adds the second.
final class ServiceNoJobsFacade extends AnalysisRule {
  /// The diagnostic: `{0}` is the call, `{1}` what to write instead.
  static const LintCode code = LintCode(
    'service_no_jobs_facade',
    "'{0}' reaches the jobs through the static 'Jobs', which the screens read: a service goes through 'jobs'.",
    correctionMessage: '{1}',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceNoJobsFacade()
    : super(
        name: 'service_no_jobs_facade',
        description: "A service adds, reads and changes the jobs through its 'jobs' getter, never through 'Jobs'.",
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));

  /// Whether [element] is the static `Jobs` of fiber_services.
  static bool isJobsFacade(Element? element) =>
      element is ClassElement && element.name == 'Jobs' && ServiceDeclaration.isFromFiberServices(element);

  /// The expression of the call or the read of `Jobs` that holds [name],
  /// such as `Jobs.cancel(id)` or `Jobs.pending`.
  static Expression useOf(SimpleIdentifier name) {
    final parent = name.parent;
    if (parent is MethodInvocation && parent.target == name) return parent;
    if (parent is PrefixedIdentifier && parent.prefix == name) return parent;
    if (parent is PrefixedIdentifier && parent.identifier == name) return useOf(parent.identifier);
    return name;
  }

  /// What a service writes in place of [use], a use of `Jobs` in the file
  /// [uri] whose jobs are [unit]: `null` when there is no safe rewrite.
  static String? rewriteOf({required Expression use, required CompilationUnit unit, required Uri uri}) {
    if (use is PrefixedIdentifier) {
      return JobMembers.writerMembers.contains(use.identifier.name) ? 'jobs.${use.identifier.name}' : null;
    }
    if (use is! MethodInvocation) return null;
    final name = use.methodName.name;
    final arguments = use.argumentList.toSource();
    if (JobMembers.writerMembers.contains(name)) return 'jobs.$name$arguments';
    if (name != 'enqueue') return null;
    Expression? task;
    final others = <String>[];
    for (final argument in use.argumentList.arguments) {
      if (argument is NamedArgument && argument.name.lexeme == 'task') {
        task = argument.argumentExpression;
      } else {
        others.add(argument.toSource());
      }
    }
    if (task is! InstanceCreationExpression) return null;
    final job = task.constructorName.type.element;
    final declaration = <JobDeclaration>[
      for (final job in JobDeclaration.inUnit(unit))
        if (job.element == task.constructorName.type.element) job,
    ].firstOrNull;
    if (job == null || declaration == null || declaration.isPeriodic) return null;
    final path = <String>['jobs', ...JobMembers.foldersOf(uri), JobMembers.memberOf(declaration.name)].join('.');
    return '$path.add(${<String>[task.toSource(), ...others].join(', ')})';
  }

  /// Whether [node] is in an instance member of a service of [unit]: its
  /// class, or an extension on it.
  static bool isInService(AstNode node) {
    for (AstNode? parent = node; parent != null; parent = parent.parent) {
      if (parent is MethodDeclaration && parent.isStatic) return false;
      if (parent is FieldDeclaration && parent.isStatic) return false;
      if (parent is ClassDeclaration) {
        final element = parent.declaredFragment?.element;
        return element != null && ServiceDeclaration.isServiceElement(element);
      }
      if (parent is ExtensionDeclaration) {
        final extended = parent.declaredFragment?.element.extendedType.element;
        return extended is ClassElement && ServiceDeclaration.isServiceElement(extended);
      }
    }
    return false;
  }
}

/// Reports the uses that break [ServiceNoJobsFacade].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceNoJobsFacade rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    final source = ServiceSource.of(node);
    if (source == null || !source.isInSrc || ServiceDeclaration.inUnit(node).isEmpty) return;
    node.accept(_Uses(rule: rule, unit: node, uri: source.uri));
  }
}

/// Finds each use of `Jobs` in the members of a service.
final class _Uses extends RecursiveAstVisitor<void> {
  final ServiceNoJobsFacade rule;
  final CompilationUnit unit;
  final Uri uri;

  _Uses({required this.rule, required this.unit, required this.uri});

  @override
  void visitImportDirective(ImportDirective node) {}

  @override
  void visitCommentReference(CommentReference node) {}

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (!ServiceNoJobsFacade.isJobsFacade(node.element) || !ServiceNoJobsFacade.isInService(node)) return;
    final use = ServiceNoJobsFacade.useOf(node);
    final rewrite = ServiceNoJobsFacade.rewriteOf(use: use, unit: unit, uri: uri);
    rule.reportAtNode(
      use,
      arguments: <Object>[
        use.toSource(),
        rewrite != null
            ? "Write '$rewrite'."
            : "Add the jobs of this file with 'jobs.<folders>.<job>.add', and ask the service of another file to add "
                  'its own.',
      ],
    );
  }
}
