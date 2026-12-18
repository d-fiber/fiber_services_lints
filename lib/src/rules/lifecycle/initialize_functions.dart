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
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';
import 'package:fiber_services_lints/src/analysis/services/service_types.dart';

/// A warning on what `dart run fiber_services:build` refuses about the
/// functions `Services.initialize()` calls before it creates any service:
/// an `@Initialize()` outside `lib/init.dart`, a declaration of
/// `lib/init.dart` that is not one of them, and one of them with another
/// shape than a public top-level function without parameter that returns
/// `void` or `Future<void>`.
///
/// Bad:
///
/// ```dart
/// // lib/src/cloud/sync_service.dart
/// @Initialize()
/// Future<void> openFirebase() => Firebase.initializeApp();
///
/// // lib/init.dart
/// @Initialize()
/// void openFirebase() async => Firebase.initializeApp();
/// ```
///
/// Good:
///
/// ```dart
/// // lib/init.dart
/// @Initialize()
/// Future<void> openFirebase() => Firebase.initializeApp();
/// ```
///
/// The functions of `lib/init.dart` are called first, in the order of the
/// file, each one awaited. The file holds them, its imports, and the
/// private `final` preferences they read. There
/// is no quick fix.
final class InitializeFunctions extends AnalysisRule {
  /// The path of the file of the functions, from `lib/`.
  static const String file = 'init.dart';

  /// The diagnostic: `{0}` is what is wrong, `{1}` how to fix it.
  static const LintCode code = LintCode(
    'initialize_functions',
    '{0}.',
    correctionMessage: '{1}',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  InitializeFunctions()
    : super(
        name: 'initialize_functions',
        description: "The @Initialize() functions are public functions of 'lib/init.dart' without parameter.",
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the declarations that break [InitializeFunctions].
final class _Visitor extends SimpleAstVisitor<void> {
  final InitializeFunctions rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    final source = ServiceSource.of(node);
    if (source == null) return;
    final segments = source.uri.pathSegments;
    final isInitFile = segments.length == 2 && segments.last == InitializeFunctions.file;
    if (!isInitFile) {
      final finder = _AnnotationFinder();
      node.accept(finder);
      for (final annotation in finder.found) {
        _report(
          node: annotation,
          what: "'@Initialize()' is outside 'lib/${InitializeFunctions.file}': the build refuses it",
          how: "Move the function to 'lib/${InitializeFunctions.file}'.",
        );
      }
      return;
    }
    for (final directive in node.directives) {
      if (directive is ImportDirective) continue;
      _report(
        node: directive,
        what:
            "'lib/${InitializeFunctions.file}' holds a directive other than an import: it holds only its "
            "'@Initialize()' functions and their preferences",
        how:
            "Move it out of 'lib/${InitializeFunctions.file}', which keeps only its imports, its '@Initialize()' "
            'functions and their preferences.',
      );
    }
    for (final declaration in node.declarations) {
      if (_isOwnPreference(declaration)) continue;
      if (declaration is! FunctionDeclaration || !declaration.metadata.any(_isInitialize)) {
        _report(
          node: declaration,
          what:
              "'lib/${InitializeFunctions.file}' holds a declaration that is neither an '@Initialize()' function "
              "nor one of their preferences: it holds only its '@Initialize()' functions and their private, final "
              'preferences',
          how:
              "Move it out of 'lib/${InitializeFunctions.file}', which keeps only its imports, its '@Initialize()' "
              'functions and their preferences.',
        );
        continue;
      }
      final problem = _problemOf(declaration);
      if (problem != null) {
        rule.reportAtToken(
          declaration.name,
          arguments: <Object>[
            "'${declaration.name.lexeme}' $problem: the build refuses it",
            'Write a public function without parameter that returns void, or Future<void>.',
          ],
        );
      }
    }
  }

  void _report({required AstNode node, required String what, required String how}) =>
      rule.reportAtNode(node, arguments: <Object>[what, how]);

  /// Whether [declaration] is a private `final` preference the functions
  /// read, such as `final _lastLaunch = PreferenceDateTimeOrNull(key: 'init.last_launch');`.
  static bool _isOwnPreference(CompilationUnitMember declaration) {
    if (declaration is! TopLevelVariableDeclaration || !declaration.variables.isFinal) return false;
    return declaration.variables.variables.every(
      (variable) =>
          variable.name.lexeme.startsWith('_') && ServiceTypes.isPreference(variable.declaredFragment?.element.type),
    );
  }

  static String? _problemOf(FunctionDeclaration declaration) {
    final function = declaration.functionExpression;
    final body = function.body;
    if (declaration.name.lexeme.startsWith('_')) return 'is private';
    if (function.typeParameters != null) return 'has type parameters';
    if ((function.parameters?.parameters ?? const <FormalParameter>[]).isNotEmpty) return 'has parameters';
    if (body.isGenerator) return 'is a generator';
    final returned = declaration.returnType;
    final type = returned?.type;
    if (returned == null || type == null) return 'does not write its return type';
    if (type is VoidType) return body.isAsynchronous ? "is 'async' and returns void" : null;
    final isFutureOfVoid =
        type is InterfaceType &&
        type.isDartAsyncFuture &&
        returned.question == null &&
        type.typeArguments.length == 1 &&
        type.typeArguments.single is VoidType;
    return isFutureOfVoid ? null : "returns '${returned.toSource()}'";
  }

  static bool _isInitialize(Annotation annotation) {
    final element = annotation.element;
    final type = element is ConstructorElement ? element.enclosingElement : null;
    return type?.name == 'Initialize' && ServiceDeclaration.isFromFiberServices(type);
  }
}

/// Finds the `@Initialize()` annotations of a file.
final class _AnnotationFinder extends RecursiveAstVisitor<void> {
  final List<Annotation> found = <Annotation>[];

  @override
  void visitAnnotation(Annotation node) {
    if (_Visitor._isInitialize(node)) {
      found.add(node);
    }
    super.visitAnnotation(node);
  }
}
