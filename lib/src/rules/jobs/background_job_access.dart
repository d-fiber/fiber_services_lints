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
import 'package:fiber_services_lints/src/rules/jobs/job_service_scope.dart';

/// A warning on what a background task cannot reach: a task of
/// `@Job('…', isBackground: true)` runs in a worker isolate, away from the
/// services, the logs, the analytics, the device and the screens of the
/// app.
///
/// It reports `context.service`, the `log`, `analytika`, `daemon` and
/// `events` of the task, and `Services`, `Logan`, `Analytika`, `Jobs`,
/// `EventHub` and the widgets of Flutter, which the build refuses in such a task.
///
/// Bad:
///
/// ```dart
/// @Job('hash_file', isBackground: true)
/// final class HashFile extends JobTask {
///   @override
///   Future<JobOutcome> run(JobContext context) async {
///     log.info(message: 'Hashing $path.');
///     ...
///   }
/// }
/// ```
///
/// Good:
///
/// ```dart
/// @Job('hash_file', isBackground: true)
/// final class HashFile extends JobTask {
///   @override
///   Future<JobOutcome> run(JobContext context) async {
///     final hash = hashOf(File(path).readAsBytesSync());
///     return hash == null ? const JobOutcome.fail('The file is empty.') : const JobOutcome.done();
///   }
/// }
/// ```
///
/// The task returns what is worth logging in its result, which the queue
/// logs with each attempt, and takes what it needs as its fields. There is
/// no quick fix: the task either changes or runs without `isBackground`.
final class BackgroundJobAccess extends AnalysisRule {
  /// The diagnostic: `{0}` is what the task reaches, `{1}` what it is.
  static const LintCode code = LintCode(
    'background_job_access',
    "'{0}' is {1}, which a background task cannot reach from its worker isolate.",
    correctionMessage:
        "Return what to log in the result, such as 'JobOutcome.fail(reason)', pass the values the task needs as its "
        "fields, or run it without 'isBackground'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The getters of `JobTask` that live on the main isolate.
  static const List<String> helpers = <String>['log', 'analytika', 'daemon', 'events'];

  /// The singletons the app starts on the main isolate, by the start of the
  /// library that declares them.
  static const Map<String, List<String>> singletons = <String, List<String>>{
    'Logan': <String>['package:fiber_log/'],
    'Analytika': <String>['package:fiber_services_analytika/', 'package:fiber_analytika/'],
    'Jobs': <String>['package:fiber_services/', 'package:fiber_web_services/'],
    'EventHub': <String>['package:fiber_services/'],
  };

  /// The layers of Flutter that draw the screens.
  static const List<String> screenLayers = <String>['widgets', 'material', 'cupertino', 'rendering', 'scheduler'];

  /// The rule, as the plugin registers it.
  BackgroundJobAccess()
    : super(
        name: 'background_job_access',
        description:
            'A background task reaches nothing of the main isolate: services, logs, analytics, device, screens.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the background tasks that break [BackgroundJobAccess].
final class _Visitor extends SimpleAstVisitor<void> {
  final BackgroundJobAccess rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final job in JobDeclaration.inUnit(node)) {
      if (job.isBackground) job.node.accept(_Reaches(rule));
    }
  }
}

/// Finds what a background task reaches of the main isolate.
final class _Reaches extends RecursiveAstVisitor<void> {
  final BackgroundJobAccess rule;

  _Reaches(this.rule);

  @override
  void visitAnnotation(Annotation node) {}

  @override
  void visitCommentReference(CommentReference node) {}

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (JobServiceScope.isServiceRead(node)) {
      rule.reportAtNode(node, arguments: <Object>[node.toSource(), 'a service of the app']);
      return;
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final what = _whatOf(node.element);
    if (what != null) rule.reportAtNode(node, arguments: <Object>[node.name, what]);
  }

  @override
  void visitNamedType(NamedType node) {
    final what = _whatOf(node.element);
    if (what != null) {
      rule.reportAtToken(node.name, arguments: <Object>[node.name.lexeme, what]);
      return;
    }
    super.visitNamedType(node);
  }

  static String? _whatOf(Element? element) {
    if (element == null) return null;
    final library = '${element.library?.uri}';
    if (element is GetterElement && BackgroundJobAccess.helpers.contains(element.name)) {
      final owner = element.enclosingElement;
      if (owner is ClassElement &&
          owner.name == JobDeclaration.jobTask &&
          ServiceDeclaration.isFromFiberServices(owner)) {
        return 'a tool of the main isolate';
      }
    }
    if (element is! InterfaceElement) return null;
    if (element.name == 'Services' && library.endsWith('/gen/services.g.dart')) return 'the services of the app';
    final packages = BackgroundJobAccess.singletons[element.name];
    if (packages != null && packages.any(library.startsWith)) return 'a singleton the app starts on the main isolate';
    for (final layer in BackgroundJobAccess.screenLayers) {
      if (library.startsWith('package:flutter/src/$layer/')) return 'a part of the screens';
    }
    return null;
  }
}
