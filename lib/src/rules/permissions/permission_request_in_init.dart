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

/// A warning on a permission asked in the `init()` of a service, or in a
/// method of its extension that `init()` calls: the dialog of the system
/// would show as the app starts, before the user sees why it is needed.
///
/// A service exposes the status and a method that asks; the screen calls
/// it when the user reaches the feature.
///
/// Bad:
///
/// ```dart
/// @override
/// Future<void> init() => permissions.camera.request();
/// ```
///
/// Good:
///
/// ```dart
/// @override
/// Future<PermissionStatus> allowCamera() => requestCamera();
/// ```
final class PermissionRequestInInit extends AnalysisRule {
  /// The diagnostic: `{0}` is the call.
  static const LintCode code = LintCode(
    'permission_request_in_init',
    "'{0}' asks for a permission as the app starts, before the user knows why.",
    correctionMessage: 'Expose a method that asks, and let the screen call it when the user reaches the feature.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  PermissionRequestInInit()
    : super(name: 'permission_request_in_init', description: 'A service never asks for a permission from its init().');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addMethodDeclaration(this, _Visitor(this));

  /// Whether [node] asks for a permission: `request`, `requestAll` or
  /// `selectMore` on the `permissions` getter of a service.
  static bool isRequest(MethodInvocation node) {
    const names = <String>['request', 'requestAll', 'selectMore'];
    if (!names.contains(node.methodName.name)) return false;
    var target = node.realTarget;
    while (target != null) {
      switch (target) {
        case SimpleIdentifier(:final element):
          return _isGetter(element);
        case PrefixedIdentifier(:final prefix):
          target = prefix;
        case PropertyAccess(target: final inner):
          target = inner;
        default:
          return false;
      }
    }
    return false;
  }

  static bool _isGetter(Element? element) =>
      element is GetterElement &&
      element.name == 'permissions' &&
      element.enclosingElement.name == 'ServiceImpl' &&
      ServiceDeclaration.isFromFiberServices(element);
}

/// Reports the requests of an `init()`.
final class _Visitor extends SimpleAstVisitor<void> {
  final PermissionRequestInInit rule;

  _Visitor(this.rule);

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    if (node.name.lexeme != 'init' || node.isStatic) return;
    final owner = node.thisOrAncestorOfType<ClassDeclaration>();
    final element = owner?.declaredFragment?.element;
    if (owner == null || element == null || !ServiceDeclaration.isServiceElement(element)) return;
    final helpers = _helpersOf(owner);
    node.body.accept(_Requests(rule: rule, helpers: helpers, reported: node));
  }

  /// The methods of the extensions on the service in the same file, by
  /// element.
  static Map<Element, MethodDeclaration> _helpersOf(ClassDeclaration service) {
    final unit = service.parent;
    final element = service.declaredFragment?.element;
    if (unit is! CompilationUnit || element == null) return const <Element, MethodDeclaration>{};
    return <Element, MethodDeclaration>{
      for (final declaration in unit.declarations.whereType<ExtensionDeclaration>())
        if (declaration.declaredFragment?.element.extendedType.element == element)
          for (final member in declaration.body.members.whereType<MethodDeclaration>())
            if (member.declaredFragment?.element case final Element method) method: member,
    };
  }
}

/// Finds the requests of a body, and of the helpers it calls, reporting
/// them at the call in `init()`.
final class _Requests extends RecursiveAstVisitor<void> {
  final PermissionRequestInInit rule;
  final Map<Element, MethodDeclaration> helpers;
  final AstNode reported;
  final List<Element> _visited = <Element>[];

  _Requests({required this.rule, required this.helpers, required this.reported});

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (PermissionRequestInInit.isRequest(node)) {
      rule.reportAtNode(node, arguments: <Object>[node.toSource()]);
    } else if (node.methodName.element case final Element element) {
      final helper = helpers[element];
      if (helper != null && !_visited.contains(element)) {
        _visited.add(element);
        final finder = _Finder();
        helper.body.accept(finder);
        if (finder.isAsking) rule.reportAtNode(node, arguments: <Object>[node.toSource()]);
      }
    }
    super.visitMethodInvocation(node);
  }
}

/// Whether a body asks for a permission.
final class _Finder extends RecursiveAstVisitor<void> {
  bool isAsking = false;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (PermissionRequestInInit.isRequest(node)) isAsking = true;
    super.visitMethodInvocation(node);
  }
}
