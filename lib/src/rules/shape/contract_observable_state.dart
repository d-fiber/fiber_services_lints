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
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';
import 'package:fiber_services_lints/src/analysis/services/contract_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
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
/// A getter gives an `Observable`, a `Stream` or a `Future`. Two kinds of
/// getters are left alone, as they never change:
///
/// * a getter that every implementation keeps in a `final` or `late final`
///   field, whose type is not a collection and has only `final` fields
///   itself, down to the types of the package: an `Observable`, a function
///   or a type of another package counts as fixed, as
///   `late final CapabilityAccess access = CapabilityAccess(...)`;
/// * every getter of an internal contract, `@Service(isInternal: true)`,
///   which only other services read, never a screen.
///
/// Methods, which the app calls when it needs an answer, are not read.
final class ContractObservableState extends AnalysisRule {
  /// The diagnostic: `{0}` is the getter, `{1}` the contract, `{2}` its
  /// type, `{3}` the observable that keeps it.
  static const LintCode code = LintCode(
    'contract_observable_state',
    "'{0}' of '{1}' gives a '{2}' the app cannot follow: a screen reads it once and never learns it changed.",
    correctionMessage: "Give 'Observable<{2}>', the 'observable()' of a private '{3}' the service keeps.",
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
      if (contract.services.every((service) => ServiceDeclaration.isInternal(service.element))) continue;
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
    if (_isFixed(contract: contract, name: name, type: type)) return;
    final arguments = <Object>[name, contract.name.lexeme, type.getDisplayString(), ServiceTypes.observableFor(type)];
    rule.reportAtToken(at, arguments: arguments);
  }

  /// Whether every service of [contract] keeps [name] in a `final` field,
  /// set once, of a [type] that cannot change either: its value is the
  /// same for as long as the service lives.
  static bool _isFixed({required ContractDeclaration contract, required String name, required DartType type}) {
    for (final service in contract.services) {
      final field = service.element.getField(name);
      if (field == null || !field.isOriginDeclaration || field.isStatic || !field.isFinal) return false;
    }
    final package = _packageOf(contract.element.library);
    return package != null && _isImmutable(type: type, package: package, seen: <InterfaceElement>{});
  }

  /// Whether a value of [type] cannot change once built: a value of
  /// `dart:core` that is not a collection, an observable, a function, a
  /// type of another package, or a class or a record of [package] whose
  /// fields are all `final` and of such types.
  static bool _isImmutable({required DartType type, required String package, required Set<InterfaceElement> seen}) {
    if (type is FunctionType || ServiceTypes.isObservable(type) || _isFollowed(type)) return true;
    if (type is RecordType) {
      return <DartType>[
        for (final field in type.positionalFields) field.type,
        for (final field in type.namedFields) field.type,
      ].every((field) => _isImmutable(type: field, package: package, seen: seen));
    }
    if (type is! InterfaceType) return false;
    if (type.isDartCoreIterable || type.isDartCoreList || type.isDartCoreSet || type.isDartCoreMap) return false;
    final element = type.element;
    if (_packageOf(element.library) != package) return true;
    if (element is EnumElement || !seen.add(element)) return true;
    for (final field in element.fields) {
      if (field.isStatic || !field.isOriginDeclaration) continue;
      if (!field.isFinal || !_isImmutable(type: field.type, package: package, seen: seen)) return false;
    }
    return true;
  }

  /// The package of [library], or null when it is not in a package.
  static String? _packageOf(LibraryElement library) {
    final uri = library.uri;
    return uri.isScheme('package')
        ? uri.pathSegments.first
        : uri.isScheme('dart')
        ? 'dart:${uri.path}'
        : null;
  }

  static bool _isFollowed(DartType type) =>
      ServiceTypes.isObservable(type) ||
      ServiceScope.isDartType(type, 'Stream') ||
      type.isDartAsyncFuture ||
      type.isDartAsyncFutureOr;
}
