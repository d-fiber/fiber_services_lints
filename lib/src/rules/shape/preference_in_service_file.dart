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
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';
import 'package:fiber_services_lints/src/analysis/services/service_types.dart';
import 'package:fiber_services_lints/src/rules/lifecycle/initialize_functions.dart';

/// A warning on a preference declared anywhere else than at the top of the
/// file of the service that reads it, as a top-level `final`.
///
/// A preference belongs to one service: the service checks what is
/// written, logs it, and gives it to the app through its contract. A class
/// of preferences that every file imports lets any service, or any model,
/// write the preference of another one.
///
/// Bad:
///
/// ```dart
/// // lib/models/settings/app_preferences.dart
/// abstract final class AppPreferences {
///   static final PreferenceBoolean showDone = PreferenceBoolean(key: 'show_done');
/// }
/// ```
///
/// Good:
///
/// ```dart
/// // lib/src/tasks/task_service.dart
/// final PreferenceBoolean _showDone = PreferenceBoolean(key: 'show_done');
///
/// abstract interface class TaskService { ... }
/// ```
///
/// The functions of `lib/init.dart`, which run before any service, keep
/// their preferences in that file too. Moving a preference keeps its key,
/// so the value kept on each device is read again.
final class PreferenceInServiceFile extends AnalysisRule {
  /// The diagnostic: `{0}` is the preference, `{1}` where it is declared.
  static const LintCode code = LintCode(
    'preference_in_service_file',
    "'{0}' is a preference declared {1}: a preference belongs to the service that reads it, as a top-level 'final' "
        'of its file.',
    correctionMessage:
        'Move it, with the same key, to the top of the file of the service that reads it, and let the other '
        'services read it through the contract of that service.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  PreferenceInServiceFile()
    : super(
        name: 'preference_in_service_file',
        description: 'A preference is a top-level final of the file of the service that reads it.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the preferences that break [PreferenceInServiceFile].
final class _Visitor extends RecursiveAstVisitor<void> {
  final PreferenceInServiceFile rule;
  bool _isServiceFile = false;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    final source = ServiceSource.of(node);
    if (source == null) return;
    final segments = source.uri.pathSegments;
    final isInitFile = segments.length == 2 && segments.last == InitializeFunctions.file;
    _isServiceFile = isInitFile || (source.isInSrc && ServiceDeclaration.inUnit(node).isNotEmpty);
    super.visitCompilationUnit(node);
  }

  @override
  void visitTopLevelVariableDeclaration(TopLevelVariableDeclaration node) {
    final where = !_isServiceFile
        ? 'in a file that declares no service'
        : (node.variables.isFinal || node.variables.isConst ? null : "without 'final'");
    _check(variables: node.variables, where: where);
  }

  @override
  void visitFieldDeclaration(FieldDeclaration node) => _check(variables: node.fields, where: 'in a class');

  void _check({required VariableDeclarationList variables, required String? where}) {
    if (where == null) return;
    for (final variable in variables.variables) {
      final element = variable.declaredFragment?.element;
      if (element == null || !ServiceTypes.isPreference(element.type)) continue;
      rule.reportAtToken(variable.name, arguments: <Object>[variable.name.lexeme, where]);
    }
  }
}
