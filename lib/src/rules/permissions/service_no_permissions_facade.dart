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
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on `Permissions.instance` in a services package: the build
/// finds the permissions of the app in the `permissions` getter of the
/// services, and writes the native files from them. A permission read
/// through `Permissions.instance` is missing from `Info.plist` and
/// `AndroidManifest.xml`, and its request throws a `PermissionSetupError`.
///
/// Bad:
///
/// ```dart
/// extension on ScanServiceImpl {
///   Future<PermissionStatus> allowCamera() => Permissions.instance.camera.request();
/// }
/// ```
///
/// Good:
///
/// ```dart
/// extension on ScanServiceImpl {
///   Future<PermissionStatus> allowCamera() => permissions.camera.request();
/// }
/// ```
final class ServiceNoPermissionsFacade extends AnalysisRule {
  /// The diagnostic: `{0}` is what to write instead.
  static const LintCode code = LintCode(
    'service_no_permissions_facade',
    "'Permissions.instance' is not seen by the build, which writes the native files from the 'permissions' getter "
        'of the services.',
    correctionMessage: '{0}',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceNoPermissionsFacade()
    : super(
        name: 'service_no_permissions_facade',
        description: "A service reads and asks the permissions through its 'permissions' getter only.",
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));

  /// Whether [element] is the `instance` of the `Permissions` of
  /// fiber_services.
  static bool isInstance(Element? element) {
    final owner = element?.enclosingElement;
    return element != null &&
        element.name == 'instance' &&
        owner is ClassElement &&
        owner.name == 'Permissions' &&
        ServiceDeclaration.isFromFiberServices(owner);
  }

  /// Whether [node] is in an instance member of a service: its class, or an
  /// extension on it.
  static bool isInService(AstNode node) {
    for (AstNode? parent = node; parent != null; parent = parent.parent) {
      if (parent is MethodDeclaration && parent.isStatic) return false;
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

/// Reports the uses that break [ServiceNoPermissionsFacade].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceNoPermissionsFacade rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    final source = ServiceSource.of(node);
    if (source == null || !source.isInSrc) return;
    node.accept(_Uses(rule));
  }
}

/// Finds each `Permissions.instance`.
final class _Uses extends RecursiveAstVisitor<void> {
  final ServiceNoPermissionsFacade rule;

  _Uses(this.rule);

  @override
  void visitImportDirective(ImportDirective node) {}

  @override
  void visitCommentReference(CommentReference node) {}

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    if (ServiceNoPermissionsFacade.isInstance(node.identifier.element)) {
      rule.reportAtNode(
        node,
        arguments: <Object>[
          ServiceNoPermissionsFacade.isInService(node)
              ? "Write 'permissions'."
              : "Read the permission in a service, through its 'permissions' getter, and give the screen its status.",
        ],
      );
    }
    super.visitPrefixedIdentifier(node);
  }
}
