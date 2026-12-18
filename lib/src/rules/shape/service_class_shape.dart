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
import 'package:analyzer/error/error.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a service whose classes are not written the one way the
/// builder of fiber_services reads them: the contract is an
/// `abstract interface class` whose members have no body, and the
/// implementation is a `final class`.
///
/// A contract with a body, or a contract that a class can extend, holds
/// code the app runs without going through the service; an implementation
/// that is not `final` can be extended, and its overrides changed, out of
/// the file of the service.
///
/// Bad:
///
/// ```dart
/// abstract class ConfigService {
///   String get value;
///
///   bool get isSet => value.isNotEmpty;
/// }
///
/// @Service()
/// class ConfigServiceImpl extends ServiceImpl implements ConfigService { ... }
/// ```
///
/// Good:
///
/// ```dart
/// abstract interface class ConfigService {
///   String get value;
///
///   bool get isSet;
/// }
///
/// @Service()
/// final class ConfigServiceImpl extends ServiceImpl implements ConfigService { ... }
/// ```
///
/// The quick fix writes the modifiers. A body is moved by hand into the
/// implementation, which implements every member of the contract. A
/// service without one contract is reported by `service_impl_contract`
/// alone.
final class ServiceClassShape extends AnalysisRule {
  /// The diagnostic: `{0}` is the class, `{1}` what it is, `{2}` the
  /// declaration to write, `{3}` what goes with it.
  static const LintCode code = LintCode(
    'service_class_shape',
    "'{0}' is {1}: declare it '{2}'{3}.",
    correctionMessage: "Write 'abstract interface class' for the contract and 'final class' for its implementation.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The modifiers of a contract.
  static const String contractModifiers = 'abstract interface';

  /// The modifiers of an implementation.
  static const String implementationModifiers = 'final';

  /// The rule, as the plugin registers it.
  ServiceClassShape()
    : super(
        name: 'service_class_shape',
        description: "A contract is an 'abstract interface class' without bodies, its implementation a 'final class'.",
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));

  /// The modifiers written before `class` in [node], as `abstract base`.
  static String modifiersOf(ClassDeclaration node) => <Token?>[
    node.abstractKeyword,
    node.baseKeyword,
    node.interfaceKeyword,
    node.finalKeyword,
    node.sealedKeyword,
    node.mixinKeyword,
  ].nonNulls.map((token) => token.lexeme).join(' ');

  /// Whether [member] of a contract has a body: a field, a constructor, or
  /// a method, getter or setter with one. A static member belongs to the
  /// type, not to what the service implements.
  static bool hasBody(ClassMember member) => switch (member) {
    MethodDeclaration(:final isStatic, :final body) => !isStatic && body is! EmptyFunctionBody,
    FieldDeclaration(:final isStatic, :final abstractKeyword) => !isStatic && abstractKeyword == null,
    ConstructorDeclaration() => true,
    _ => false,
  };
}

/// Reports the classes that break [ServiceClassShape].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceClassShape rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final service in ServiceDeclaration.inUnit(node)) {
      final contract = service.contract;
      if (!service.isExtendingServiceImpl || contract == null) continue;
      final name = service.name.lexeme;
      if (ServiceClassShape.modifiersOf(service.node) != ServiceClassShape.implementationModifiers) {
        rule.reportAtToken(
          service.name,
          arguments: <Object>[name, 'a service', '${ServiceClassShape.implementationModifiers} class $name', ''],
        );
      }
      final declaration = _declarationOf(unit: node, name: contract.name);
      if (declaration == null) continue;
      final arguments = <Object>[
        contract.name!,
        "the contract of '$name'",
        '${ServiceClassShape.contractModifiers} class ${contract.name}',
        ', with no member body',
      ];
      if (ServiceClassShape.modifiersOf(declaration) != ServiceClassShape.contractModifiers) {
        rule.reportAtToken(declaration.namePart.typeName, arguments: arguments);
      }
      for (final member in declaration.body.members) {
        if (!ServiceClassShape.hasBody(member)) continue;
        final name = _nameOf(member);
        if (name == null) {
          rule.reportAtNode(member, arguments: arguments);
        } else {
          rule.reportAtToken(name, arguments: arguments);
        }
      }
    }
  }

  static ClassDeclaration? _declarationOf({required CompilationUnit unit, required String? name}) {
    for (final declaration in unit.declarations) {
      if (declaration is ClassDeclaration && declaration.namePart.typeName.lexeme == name) return declaration;
    }
    return null;
  }

  static Token? _nameOf(ClassMember member) => switch (member) {
    MethodDeclaration(:final name) => name,
    FieldDeclaration(:final fields) => fields.variables.first.name,
    _ => null,
  };
}
