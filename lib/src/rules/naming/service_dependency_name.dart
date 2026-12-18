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
import 'package:fiber_services_lints/src/analysis/services/dependency_name.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a field that keeps a service the constructor receives and
/// is not named after the getter of that service.
///
/// `Services.task` reads the `TaskService`, so a service that receives it
/// keeps it in `_task`, in every file: a reader knows which service a
/// field holds from its name alone, and `_tasks` stays free for a list of
/// tasks.
///
/// Bad:
///
/// ```dart
/// @Service()
/// final class SyncServiceImpl extends ServiceImpl implements SyncService {
///   final TaskService _tasks;
///
///   SyncServiceImpl(this._tasks);
/// }
/// ```
///
/// Good:
///
/// ```dart
/// @Service()
/// final class SyncServiceImpl extends ServiceImpl implements SyncService {
///   final TaskService _task;
///
///   SyncServiceImpl(this._task);
/// }
/// ```
///
/// The getter is the contract without `Service`, in lowerCamelCase
/// (`BlockedContactService` gives `_blockedContact`), or the `name` of its
/// `@Service(name: 'flags')`. The quick fix renames the field and its uses
/// in the file; the next build writes the new parameter name.
final class ServiceDependencyName extends AnalysisRule {
  /// The diagnostic: `{0}` is the field, `{1}` the type of the service,
  /// `{2}` the expected name.
  static const LintCode code = LintCode(
    'service_dependency_name',
    "'{0}' keeps the '{1}': a dependency is named after the getter of its service, '{2}'.",
    correctionMessage: "Rename it '{2}'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceDependencyName()
    : super(
        name: 'service_dependency_name',
        description: 'A field that keeps a dependency is named after the getter of its service.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));

  /// The fields of [service] its constructors set from a parameter
  /// `this._x`, each once.
  static List<FieldElement> dependenciesOf(ServiceDeclaration service) {
    final fields = <FieldElement>[];
    for (final constructor in service.node.body.members.whereType<ConstructorDeclaration>()) {
      for (final parameter in constructor.parameters.parameters) {
        final element = parameter.declaredFragment?.element;
        final field = element is FieldFormalParameterElement ? element.field : null;
        if (field != null && !field.isStatic && !fields.contains(field)) fields.add(field);
      }
    }
    return fields;
  }
}

/// Reports the fields that break [ServiceDependencyName].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceDependencyName rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final service in ServiceDeclaration.inUnit(node)) {
      final dependencies = ServiceDependencyName.dependenciesOf(service);
      if (dependencies.isEmpty) continue;
      for (final field in service.node.body.members.whereType<FieldDeclaration>()) {
        for (final variable in field.fields.variables) {
          final element = variable.declaredFragment?.element;
          if (element is! FieldElement || !dependencies.contains(element)) continue;
          final expected = DependencyName.of(element.type);
          if (expected == null || expected == variable.name.lexeme) continue;
          rule.reportAtToken(
            variable.name,
            arguments: <Object>[variable.name.lexeme, element.type.getDisplayString(), expected],
          );
        }
      }
    }
  }
}
