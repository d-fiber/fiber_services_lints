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
import 'package:fiber_services_lints/src/analysis/services/implementation_members.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';
import 'package:fiber_services_lints/src/analysis/services/service_types.dart';

/// A warning on an implementation that returns, through its contract, an
/// observable the app could change, typed as an `Observable<T>`.
///
/// An `ObservableBoolean` or a `PreferenceBoolean` returned as an
/// `Observable<bool>` is still an `ObservableBoolean`: a cast gives the app
/// its `set`. Its `toObservable()` is a view that can only be read.
///
/// Bad:
///
/// ```dart
/// @override
/// Observable<bool> get showDone => _showDone;
/// ```
///
/// Good:
///
/// ```dart
/// @override
/// Observable<bool> get showDone => _showDone.toObservable();
/// ```
///
/// The quick fix adds `.toObservable()`.
final class ReadOnlyObservableFromService extends AnalysisRule {
  /// The diagnostic: `{0}` is the member, `{1}` the type returned.
  static const LintCode code = LintCode(
    'read_only_observable_from_service',
    "'{0}' returns a '{1}', which the app could cast and change: a service returns the read-only view of its "
        'observables and of its preferences.',
    correctionMessage: "Return its 'toObservable()'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ReadOnlyObservableFromService()
    : super(
        name: 'read_only_observable_from_service',
        description: 'A service returns the toObservable() of its observables and preferences.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));

  /// The expressions the members of the contracts of the implementations of
  /// [unit] return that can be changed, each with its member.
  static List<WritableReturn> inUnit(CompilationUnit unit) {
    if (ServiceSource.of(unit) == null) return const <WritableReturn>[];
    final found = <WritableReturn>[];
    for (final service in ServiceDeclaration.inUnit(unit)) {
      final members = ImplementationMembers.of(service: service, unit: unit);
      if (members == null) continue;
      for (final member in members.members) {
        if (member is! MethodDeclaration || members.partOf(member) != ImplementationPart.contract) continue;
        if (ServiceTypes.isWritable(member.declaredFragment?.element.returnType)) continue;
        for (final expression in _returnedBy(member.body)) {
          final type = expression.staticType;
          if (ServiceTypes.isWritable(type)) {
            found.add(WritableReturn(member: member, expression: expression, type: type!.getDisplayString()));
          }
        }
      }
    }
    return found;
  }

  static List<Expression> _returnedBy(FunctionBody body) {
    if (body is ExpressionFunctionBody) return <Expression>[body.expression];
    final collector = _Returns();
    body.accept(collector);
    return collector.expressions;
  }
}

/// An expression a member of a contract returns that can be changed.
final class WritableReturn {
  /// The member of the implementation.
  final MethodDeclaration member;

  /// The expression returned.
  final Expression expression;

  /// The type of [expression], as written.
  final String type;

  /// The [expression] of type [type] that [member] returns.
  const WritableReturn({required this.member, required this.expression, required this.type});
}

/// Collects the expressions of the `return` statements of a body, without
/// those of the functions it declares.
final class _Returns extends RecursiveAstVisitor<void> {
  final List<Expression> expressions = <Expression>[];

  @override
  void visitReturnStatement(ReturnStatement node) {
    final expression = node.expression;
    if (expression != null) {
      expressions.add(expression);
    }
  }

  @override
  void visitFunctionExpression(FunctionExpression node) {}

  @override
  void visitFunctionDeclarationStatement(FunctionDeclarationStatement node) {}
}

/// Reports the expressions that break [ReadOnlyObservableFromService].
final class _Visitor extends SimpleAstVisitor<void> {
  final ReadOnlyObservableFromService rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    for (final found in ReadOnlyObservableFromService.inUnit(node)) {
      rule.reportAtNode(found.expression, arguments: <Object>[found.member.name.lexeme, found.type]);
    }
  }
}
