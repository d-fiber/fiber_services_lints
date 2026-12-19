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

/// A warning on `Services` or `FiberServices`, the classes the builder
/// generates, read in a file of `lib/src/` that declares a service or a
/// job: a service asks for the services it needs in its constructor, so
/// the builder knows what to create first and a test passes a fake.
///
/// Bad:
///
/// ```dart
/// @Service()
/// final class CartServiceImpl extends ServiceImpl implements CartService {
///   @override
///   Future<void> pay() => Services.payments.payment.charge(total);
/// }
/// ```
///
/// Good:
///
/// ```dart
/// @Service()
/// final class CartServiceImpl extends ServiceImpl implements CartService {
///   final PaymentService _payment;
///
///   CartServiceImpl(this._payment);
///
///   @override
///   Future<void> pay() => _payment.charge(total);
/// }
/// ```
///
/// The `run` of a job is left alone: the queue creates a job from its
/// arguments, with no service to give it, so it reads the service that does
/// the work through `Services`:
///
/// ```dart
/// @Job('upload_photo')
/// final class UploadPhoto extends JobTask {
///   @override
///   Future<JobOutcome> run(JobContext context) => Services.photos.upload.send(id);
/// }
/// ```
///
/// There is no quick fix: a service that receives another one may close a
/// cycle that the builder refuses.
final class ServiceNoServicesFacade extends AnalysisRule {
  /// The diagnostic: `{0}` is what is read, `{1}` what to write instead.
  static const LintCode code = LintCode(
    'service_no_services_facade',
    "'{0}' reads the services through the generated facade: {1}.",
    correctionMessage:
        'Receive the service in the constructor, as a private field named after its getter; only the run of a job '
        'reads Services.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The names of the classes the builder generates to reach the services.
  static const List<String> facades = <String>['Services', 'FiberServices'];

  /// The rule, as the plugin registers it.
  ServiceNoServicesFacade()
    : super(
        name: 'service_no_services_facade',
        description:
            'A service receives the services it needs in its constructor and never reads Services, except in the '
            'run of a job.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));

  /// Whether [element] is `Services` or `FiberServices` of a generated file.
  static bool isFacade(Element? element) =>
      element is ClassElement &&
      facades.contains(element.name) &&
      (element.library.uri.path.endsWith('.g.dart') || ServiceDeclaration.isFromFiberServices(element));
}

/// Reports the reads that break [ServiceNoServicesFacade].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceNoServicesFacade rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    final source = ServiceSource.of(node);
    if (source == null || !source.isInSrc) return;
    if (ServiceDeclaration.inUnit(node).isEmpty && JobDeclaration.inUnit(node).isEmpty) return;
    node.accept(_Reads(rule));
  }
}

/// Finds each read of the facade outside the `run` of a job.
final class _Reads extends RecursiveAstVisitor<void> {
  final ServiceNoServicesFacade rule;

  _Reads(this.rule);

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    if (_isRunOfJob(node)) return;
    super.visitMethodDeclaration(node);
  }

  @override
  void visitImportDirective(ImportDirective node) {}

  @override
  void visitExportDirective(ExportDirective node) {}

  @override
  void visitCommentReference(CommentReference node) {}

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (!ServiceNoServicesFacade.isFacade(node.element)) return;
    final read = _outermost(node);
    final element = read.staticType?.element;
    final isService = _isService(read);
    rule.reportAtNode(
      read,
      arguments: <Object>[
        read.toSource(),
        isService
            ? "receive the '${element?.name}' in the constructor"
            : 'a service only reads the services it receives in its constructor',
      ],
    );
  }

  static bool _isService(Expression read) {
    final element = read.staticType?.element;
    return element is InterfaceElement && ServiceDeclaration.isContract(element);
  }

  /// The read of the facade up to the service it reaches, such as
  /// `Services.tasks.task`, or up to the call of a member of the facade,
  /// such as `Services.initialize()`.
  static Expression _outermost(SimpleIdentifier node) {
    Expression read = node;
    while (!_isService(read)) {
      final parent = read.parent;
      if (parent is PrefixedIdentifier && parent.prefix == read) {
        read = parent;
      } else if (parent is PropertyAccess && parent.target == read) {
        read = parent;
      } else if (parent is MethodInvocation && parent.target == node) {
        return parent;
      } else {
        return read;
      }
    }
    return read;
  }

  static bool _isRunOfJob(MethodDeclaration method) {
    if (method.name.lexeme != 'run' || method.isStatic) return false;
    final owner = method.parent?.parent;
    return owner is ClassDeclaration && JobDeclaration.of(owner) != null;
  }
}
