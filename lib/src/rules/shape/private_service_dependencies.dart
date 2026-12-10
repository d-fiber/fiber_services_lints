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

/// A warning on a public field of a service, and on a parameter of its
/// constructor that is not a private field: what a service needs, the
/// builder gives it through its constructor, and the service keeps it to
/// itself. The rest of the app reads the service through its contract only.
///
/// Bad:
///
/// ```dart
/// @Service()
/// final class SyncServiceImpl extends ServiceImpl implements SyncService {
///   final TaskService tasks;
///
///   SyncServiceImpl(this.tasks);
/// }
/// ```
///
/// Good:
///
/// ```dart
/// @Service()
/// final class SyncServiceImpl extends ServiceImpl implements SyncService {
///   final TaskService _tasks;
///   final ClockService _clock;
///
///   const SyncServiceImpl({required this._tasks, required this._clock});
/// }
/// ```
///
/// One dependency is positional, `this._tasks`; from two on they are named,
/// `{required this._tasks, required this._clock}`, as `named_parameters_from_two`
/// asks. A field marked `@override`, which implements a member of the
/// contract, is part of the contract and not reported. `fields_first`
/// reports a constructor written above the fields.
final class PrivateServiceDependencies extends AnalysisRule {
  /// The diagnostic: `{0}` is the field or the parameter, `{1}` the service.
  static const LintCode code = LintCode(
    'private_service_dependencies',
    "'{0}' of '{1}' is public: a service keeps its dependencies in private fields that its constructor sets.",
    correctionMessage: "Make it a private field, '_{0}', set by the constructor with 'this._{0}'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  PrivateServiceDependencies()
    : super(
        name: 'private_service_dependencies',
        description: 'A service keeps its dependencies in private fields that its constructor sets.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the fields and parameters that break [PrivateServiceDependencies].
final class _Visitor extends SimpleAstVisitor<void> {
  final PrivateServiceDependencies rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final service in ServiceDeclaration.inUnit(node)) {
      final body = service.node.body;
      if (body is! BlockClassBody) continue;
      for (final member in body.members) {
        if (member is FieldDeclaration) {
          _checkField(field: member, service: service);
        }
        if (member is ConstructorDeclaration && member.factoryKeyword == null) {
          _checkConstructor(constructor: member, service: service);
        }
      }
    }
  }

  void _checkField({required FieldDeclaration field, required ServiceDeclaration service}) {
    final isOverride = field.metadata.any((meta) => meta.name.name == 'override');
    if (field.isStatic || isOverride) return;
    for (final variable in field.fields.variables) {
      _report(name: variable.name, service: service);
    }
  }

  void _checkConstructor({required ConstructorDeclaration constructor, required ServiceDeclaration service}) {
    for (final parameter in constructor.parameters.parameters) {
      final name = parameter.name;
      if (name == null || parameter is SuperFormalParameter) continue;
      if (parameter is FieldFormalParameter && name.lexeme.startsWith('_')) continue;
      _reportAlways(name: name, service: service);
    }
  }

  void _report({required Token name, required ServiceDeclaration service}) {
    if (name.lexeme.startsWith('_')) return;
    _reportAlways(name: name, service: service);
  }

  void _reportAlways({required Token name, required ServiceDeclaration service}) {
    final bare = name.lexeme.startsWith('_') ? name.lexeme.substring(1) : name.lexeme;
    rule.reportAtToken(name, arguments: <Object>[bare, service.name.lexeme]);
  }
}
