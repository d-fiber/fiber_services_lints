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
import 'package:fiber_services_lints/src/analysis/services/service_scope.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a method of a service marked `async` that awaits nothing:
/// `async` then only wraps what it returns in one more `Future`, and turns
/// the errors it throws into a `Future` that fails, which a caller that
/// does not await it never sees.
///
/// Bad:
///
/// ```dart
/// @override
/// Future<void> cancel() async {
///   _isBusy.value = false;
/// }
///
/// Future<bool> clearToken() async => _token.set(null);
/// ```
///
/// Good:
///
/// ```dart
/// @override
/// void cancel() => _isBusy.value = false; // and `void cancel();` in the contract
///
/// Future<bool> clearToken() => _token.set(null);
/// ```
///
/// A contract declares a `Future` only when its implementation awaits
/// something: an override that awaits nothing is made synchronous, in the
/// contract too. `init()`, `dispose()` and `start()` are left alone: `ServiceImpl`
/// declares them as `Future<void>`, so an override that awaits nothing has
/// no better form. An `await` in a function written inside the method, such
/// as a handler, does not count. A method with `async*` is left alone. The quick fix
/// removes `async` when the method returns a `Future` it is given, with
/// `=>` or a single `return`.
final class ServiceAsyncNeedsAwait extends AnalysisRule {
  /// The diagnostic: `{0}` is the method, `{1}` it written synchronous.
  static const LintCode code = LintCode(
    'service_async_needs_await',
    "'{0}' is async but awaits nothing: async only wraps its result in another Future.",
    correctionMessage: "Remove 'async'; when nothing is awaited, make it synchronous, in the contract too: '{1}'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceAsyncNeedsAwait()
    : super(name: 'service_async_needs_await', description: 'An async method of a service awaits something.');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));

  /// The methods of the services of [unit] that are async and await
  /// nothing.
  static List<MethodDeclaration> inUnit(CompilationUnit unit) => <MethodDeclaration>[
    if (ServiceSource.of(unit) != null)
      for (final scope in ServiceScope.inUnit(unit))
        for (final member in scope.allMembers)
          if (member is MethodDeclaration && !_isHook(member) && _isAsyncWithoutAwait(member.body)) member,
  ];

  /// The hooks a service overrides with `Future<void>`, as `ServiceImpl`
  /// declares them, whose body may await nothing.
  static const List<String> hooks = <String>['init', 'dispose', 'start'];

  static bool _isHook(MethodDeclaration method) =>
      hooks.contains(method.name.lexeme) && method.parameters?.parameters.isEmpty == true;

  static bool _isAsyncWithoutAwait(FunctionBody body) {
    if (!body.isAsynchronous || body.isGenerator) return false;
    final awaits = _Awaits();
    body.accept(awaits);
    return !awaits.isFound;
  }
}

/// Reports the methods that break [ServiceAsyncNeedsAwait].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceAsyncNeedsAwait rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    for (final method in ServiceAsyncNeedsAwait.inUnit(node)) {
      rule.reportAtToken(method.name, arguments: <Object>[method.name.lexeme, _synchronousOf(method)]);
    }
  }
}

/// [method] written synchronous, as `void toggle(TaskId id)` for
/// `Future<void> toggle(TaskId id) async`.
String _synchronousOf(MethodDeclaration method) {
  final returned = method.returnType;
  final type = returned is NamedType && returned.name.lexeme == 'Future'
      ? returned.typeArguments?.arguments.firstOrNull?.toSource() ?? 'void'
      : returned?.toSource() ?? 'void';
  return '$type ${method.name.lexeme}${method.parameters?.toSource() ?? ''}';
}

/// Whether a body awaits, outside of the functions written in it.
final class _Awaits extends RecursiveAstVisitor<void> {
  bool isFound = false;

  @override
  void visitAwaitExpression(AwaitExpression node) => isFound = true;

  @override
  void visitForEachPartsWithDeclaration(ForEachPartsWithDeclaration node) {
    if ((node.parent as ForStatement?)?.awaitKeyword != null) isFound = true;
    super.visitForEachPartsWithDeclaration(node);
  }

  @override
  void visitForEachPartsWithIdentifier(ForEachPartsWithIdentifier node) {
    if ((node.parent as ForStatement?)?.awaitKeyword != null) isFound = true;
    super.visitForEachPartsWithIdentifier(node);
  }

  @override
  void visitFunctionExpression(FunctionExpression node) {}
}
