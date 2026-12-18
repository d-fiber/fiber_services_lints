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
import 'package:fiber_services_lints/src/analysis/naming/snake_case.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a second service, or a second contract, in one file: a file
/// of a service holds one contract and the one implementation of it, so the
/// file named after the contract is where the whole service reads.
///
/// Bad:
///
/// ```dart
/// // lib/src/tasks/task_service.dart
/// abstract interface class TaskService { ... }
///
/// @Service()
/// final class TaskServiceImpl extends ServiceImpl implements TaskService { ... }
///
/// abstract interface class TagService { ... }
///
/// @Service()
/// final class TagServiceImpl extends ServiceImpl implements TagService { ... }
/// ```
///
/// Good:
///
/// ```dart
/// // lib/src/tasks/task_service.dart
/// abstract interface class TaskService { ... }
///
/// @Service()
/// final class TaskServiceImpl extends ServiceImpl implements TaskService { ... }
///
/// // lib/src/tasks/tag_service.dart
/// abstract interface class TagService { ... }
///
/// @Service()
/// final class TagServiceImpl extends ServiceImpl implements TagService { ... }
/// ```
///
/// The first service and the first contract of the file stay; each one
/// after them is reported. A contract is an abstract class or interface a
/// service of the package implements, or one whose name ends with
/// `Service`. A second implementation of the same contract is reported by
/// `service_impl_name` too, and an implementation away from its contract by
/// `service_in_contract_file`. There is no quick fix: the service takes its
/// log messages, its preferences, its extension and its imports to the new
/// file.
final class OneServicePerFile extends AnalysisRule {
  /// The diagnostic: `{0}` is the class, `{1}` what it is, `{2}` the file it
  /// goes to.
  static const LintCode code = LintCode(
    'one_service_per_file',
    "'{0}' is a second {1} in this file: a file holds one service, its contract and its implementation.",
    correctionMessage: "Move '{0}' to its own file, '{2}', with what belongs to it.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  OneServicePerFile()
    : super(name: 'one_service_per_file', description: 'A file holds one service: one contract, one implementation.');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the classes that break [OneServicePerFile].
final class _Visitor extends SimpleAstVisitor<void> {
  final OneServicePerFile rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    var isServiceSeen = false;
    var isContractSeen = false;
    for (final declaration in node.declarations) {
      if (declaration is! ClassDeclaration) continue;
      final element = declaration.declaredFragment?.element;
      if (element == null) continue;
      final service = ServiceDeclaration.of(declaration);
      if (service != null) {
        if (isServiceSeen) {
          _report(declaration: declaration, kind: 'service', contract: service.contract?.name ?? element.name);
        }
        isServiceSeen = true;
        continue;
      }
      if (!_isContract(element)) continue;
      if (isContractSeen) {
        _report(declaration: declaration, kind: 'contract', contract: element.name);
      }
      isContractSeen = true;
    }
  }

  void _report({required ClassDeclaration declaration, required String kind, required String? contract}) {
    final name = declaration.namePart.typeName;
    final file = '${SnakeCase.of(contract ?? name.lexeme)}.dart';
    rule.reportAtToken(name, arguments: <Object>[name.lexeme, kind, file]);
  }

  static bool _isContract(ClassElement element) =>
      (element.isAbstract || element.isInterface) &&
      (ServiceDeclaration.isContract(element) || (element.name?.endsWith('Service') ?? false));
}
