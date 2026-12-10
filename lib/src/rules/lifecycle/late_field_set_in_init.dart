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
import 'package:fiber_services_lints/src/analysis/services/hook_body.dart';
import 'package:fiber_services_lints/src/analysis/services/implementation_members.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a `late` field of an implementation that its `init()` does
/// not set: the services read a service once its `init()` completed, so a
/// `late` field set there is always ready, and one set anywhere else may be
/// read before it is, which throws a `LateInitializationError`.
///
/// Bad:
///
/// ```dart
/// @Service()
/// final class TaskServiceImpl extends ServiceImpl implements TaskService {
///   late final ServicesTables _database;
///
///   @override
///   Future<void> add(String title) async {
///     _database = await ServicesTables.open();
///   }
/// }
/// ```
///
/// Good:
///
/// ```dart
/// @Service()
/// final class TaskServiceImpl extends ServiceImpl implements TaskService {
///   late final ServicesTables _database;
///
///   @override
///   Future<void> init() async {
///     _database = await ServicesTables.open();
///   }
/// }
/// ```
///
/// The field may be set in `init()` itself, or in a helper of the extension
/// of the service that `init()` calls. A `late` field given a value where it
/// is declared, `late final x = ...`, is set on its first read and is not
/// reported.
final class LateFieldSetInInit extends AnalysisRule {
  /// The diagnostic: `{0}` is the field, `{1}` the service.
  static const LintCode code = LintCode(
    'late_field_set_in_init',
    "'{0}' is late, but the 'init()' of '{1}' does not set it: a late field of a service is set in 'init()', "
        'which completes before anything reads the service.',
    correctionMessage:
        "Set '{0}' in 'init()', or in a helper of the extension that 'init()' calls, or give it a value where it is "
        'declared.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  LateFieldSetInInit()
    : super(name: 'late_field_set_in_init', description: 'A late field of a service is set in its init().');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the fields that break [LateFieldSetInInit].
final class _Visitor extends SimpleAstVisitor<void> {
  final LateFieldSetInInit rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final service in ServiceDeclaration.inUnit(node)) {
      final members = ImplementationMembers.of(service: service, unit: node);
      if (members == null) continue;
      final init = HookBody.of(service: service, unit: node, name: 'init');
      for (final member in members.members) {
        if (member is! FieldDeclaration || member.isStatic || member.fields.lateKeyword == null) continue;
        for (final variable in member.fields.variables) {
          final name = variable.name.lexeme;
          if (variable.initializer != null || members.dependencies.contains(name)) continue;
          if (init.contains((node) => _isAssignmentOf(node: node, name: name))) continue;
          rule.reportAtToken(variable.name, arguments: <Object>[name, service.name.lexeme]);
        }
      }
    }
  }

  static bool _isAssignmentOf({required AstNode node, required String name}) {
    if (node is! AssignmentExpression) return false;
    final target = node.leftHandSide;
    return switch (target) {
      SimpleIdentifier() => target.name == name,
      PropertyAccess(target: ThisExpression(), :final propertyName) => propertyName.name == name,
      _ => false,
    };
  }
}
