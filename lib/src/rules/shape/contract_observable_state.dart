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
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';
import 'package:fiber_services_lints/src/analysis/services/contract_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_scope.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';
import 'package:fiber_services_lints/src/analysis/services/service_types.dart';

/// A warning on a getter or a field of a contract whose type a screen
/// cannot follow, such as a `DateTime?` or a `List`: the app reads it once
/// and never learns it changed, so a screen shows an old value.
///
/// Bad:
///
/// ```dart
/// abstract interface class LocationService {
///   /// When the position was reported.
///   DateTime? get reportedAt;
/// }
/// ```
///
/// Good:
///
/// ```dart
/// abstract interface class LocationService {
///   /// When the position was reported.
///   Observable<DateTime?> get reportedAt;
/// }
/// ```
///
/// A getter gives an `Observable`, a `Stream` or a `Future`. Methods, which
/// the app calls when it needs an answer, are not read.
final class ContractObservableState extends AnalysisRule {
  /// The diagnostic: `{0}` is the getter, `{1}` the contract, `{2}` its
  /// type, `{3}` the observable that keeps it.
  static const LintCode code = LintCode(
    'contract_observable_state',
    "'{0}' of '{1}' gives a '{2}' the app cannot follow: a screen reads it once and never learns it changed.",
    correctionMessage: "Give 'Observable<{2}>', the 'toObservable()' of a private '{3}' the service keeps.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ContractObservableState()
    : super(name: 'contract_observable_state', description: 'A contract gives its state as an observable.');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the getters that break [ContractObservableState].
final class _Visitor extends SimpleAstVisitor<void> {
  final ContractObservableState rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final contract in ContractDeclaration.inUnit(node)) {
      for (final member in contract.members) {
        switch (member) {
          case MethodDeclaration(isGetter: true, isStatic: false, :final name, :final returnType):
            _check(contract: contract, name: name.lexeme, type: returnType?.type, at: name);
          case FieldDeclaration(isStatic: false, :final fields):
            for (final variable in fields.variables) {
              _check(contract: contract, name: variable.name.lexeme, type: fields.type?.type, at: variable.name);
            }
          default:
            break;
        }
      }
    }
  }

  void _check({
    required ContractDeclaration contract,
    required String name,
    required DartType? type,
    required Token at,
  }) {
    if (type == null || type is DynamicType || type is InvalidType || _isFollowed(type)) return;
    final arguments = <Object>[name, contract.name.lexeme, type.getDisplayString(), ServiceTypes.observableFor(type)];
    rule.reportAtToken(at, arguments: arguments);
  }

  static bool _isFollowed(DartType type) =>
      ServiceTypes.isObservable(type) ||
      ServiceScope.isDartType(type, 'Stream') ||
      type.isDartAsyncFuture ||
      type.isDartAsyncFutureOr;
}
