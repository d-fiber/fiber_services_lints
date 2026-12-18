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
import 'package:fiber_services_lints/src/analysis/services/service_scope.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a getter of a service that computes its value, with a
/// loop, a `where`, a sort or a method that does one of those, rather than
/// reading a field or an observable: the work runs again on each read, a
/// screen that reads it on each frame included, and a caller cannot tell.
///
/// Bad:
///
/// ```dart
/// @override
/// int get usedBytes => sumSizes();
///
/// extension on ImageCacheServiceImpl {
///   int sumSizes() => _images.values.fold(0, (total, image) => total + image.length);
/// }
/// ```
///
/// Good:
///
/// ```dart
/// @override
/// Observable<int> get usedBytes => _usedBytes.toObservable();
///
/// extension on ImageCacheServiceImpl {
///   void keep(String url, Uint8List bytes) {
///     _images[url] = bytes;
///     _usedBytes.value += bytes.length;
///   }
/// }
/// ```
///
/// A loop, a `for` in a collection, and `where`, `map`, `fold`, `reduce`,
/// `any`, `every`, `firstWhere`, `sort` and the like on a collection are
/// work, also in a method of the implementation or of its extension that
/// the getter calls. The getters of the implementation and of the
/// extensions on it are read.
final class ServiceGetterNoWork extends AnalysisRule {
  /// The diagnostic: `{0}` is the getter, `{1}` the work.
  static const LintCode code = LintCode(
    'service_getter_no_work',
    "'{0}' computes its value with {1} on each read: a getter of a service only reads a field or an observable.",
    correctionMessage:
        "Keep the value of '{0}' in a field or an observable, set where what it is computed from changes, and "
        'return it.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The methods of a collection that go through it.
  static const Set<String> collectionWork = <String>{
    'any',
    'every',
    'expand',
    'firstWhere',
    'fold',
    'forEach',
    'indexWhere',
    'join',
    'lastIndexWhere',
    'lastWhere',
    'map',
    'reduce',
    'singleWhere',
    'skipWhile',
    'sort',
    'sorted',
    'takeWhile',
    'where',
    'whereType',
  };

  /// The rule, as the plugin registers it.
  ServiceGetterNoWork()
    : super(name: 'service_getter_no_work', description: 'A getter of a service reads a field or an observable.');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the getters that break [ServiceGetterNoWork].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceGetterNoWork rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final scope in ServiceScope.inUnit(node)) {
      final methods = <Element, MethodDeclaration>{
        for (final member in scope.allMembers)
          if (member is MethodDeclaration && !member.isGetter && !member.isSetter)
            if (member.declaredFragment?.element case final Element element) element: member,
      };
      for (final member in scope.allMembers) {
        if (member is! MethodDeclaration || !member.isGetter || member.isStatic) continue;
        final work = _workOf(body: member.body, methods: methods, seen: <Element>{});
        if (work == null) continue;
        rule.reportAtToken(member.name, arguments: <Object>[member.name.lexeme, work]);
      }
    }
  }

  /// What [body] does that is work, or null, reading the [methods] it calls.
  static String? _workOf({
    required FunctionBody body,
    required Map<Element, MethodDeclaration> methods,
    required Set<Element> seen,
  }) {
    final work = _Work();
    body.accept(work);
    if (work.found case final String found) return found;
    for (final call in work.calls) {
      final method = methods[call.methodName.element];
      final element = call.methodName.element;
      if (method == null || element == null || !seen.add(element)) continue;
      if (_workOf(body: method.body, methods: methods, seen: seen) != null) {
        return "'${call.methodName.name}()', which goes through a collection";
      }
    }
    return null;
  }
}

/// Finds the first work of a body, and the methods it calls.
final class _Work extends RecursiveAstVisitor<void> {
  String? found;
  final List<MethodInvocation> calls = <MethodInvocation>[];

  @override
  void visitForStatement(ForStatement node) => found ??= 'a loop';

  @override
  void visitWhileStatement(WhileStatement node) => found ??= 'a loop';

  @override
  void visitDoStatement(DoStatement node) => found ??= 'a loop';

  @override
  void visitForElement(ForElement node) => found ??= "a 'for' in a collection";

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final name = node.methodName.name;
    final target = node.realTarget?.staticType;
    if (ServiceGetterNoWork.collectionWork.contains(name) &&
        (ServiceScope.isDartType(target, 'Iterable') || ServiceScope.isDartType(target, 'Map'))) {
      found ??= "'$name'";
    }
    if (node.realTarget == null || node.realTarget is ThisExpression) calls.add(node);
    super.visitMethodInvocation(node);
  }

  @override
  void visitFunctionExpression(FunctionExpression node) {}
}
