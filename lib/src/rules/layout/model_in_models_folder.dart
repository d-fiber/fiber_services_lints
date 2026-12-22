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
import 'package:fiber_services_lints/src/analysis/layout/models_folder.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a public declaration of `lib/src/` that is not part of a
/// service: `lib/src/` holds the services, and `lib/models/` everything
/// they exchange, so a reader finds every model of the package in one
/// folder, and a service file reads as the service alone.
///
/// Bad:
///
/// ```dart
/// // lib/src/tasks/task.dart
/// final class Task { ... }
///
/// // lib/src/cloud/sync_skip_reason.dart
/// enum SyncSkipReason { offline, meteredNetwork }
/// ```
///
/// Good:
///
/// ```dart
/// // lib/models/tasks/task.dart
/// final class Task { ... }
///
/// // lib/models/cloud/sync_skip_reason.dart
/// enum SyncSkipReason { offline, meteredNetwork }
/// ```
///
/// A file of `lib/src/` keeps its top-level constants, its group of log
/// messages, its group of analytics events, its contract, its implementations and the unnamed extension of
/// each one, its private declarations, its jobs, and the enums of its
/// service, which `service_enum_in_its_file` keeps to that file. Everything else is
/// reported: classes, enums, extension types, mixins, named extensions,
/// typedefs, functions and variables. There is no quick fix, since moving a
/// declaration means creating a file and changing the imports of every file
/// that reads it: move it to the same path under `lib/models/`, such as
/// `lib/models/tasks/task.dart` for `lib/src/tasks/task.dart`, then export it
/// from the library of the package if the app reads it. The functions and
/// variables of a file that declares no service are left to
/// `only_service_files_in_src`, which reports the file.
final class ModelInModelsFolder extends AnalysisRule {
  /// The diagnostic: `{0}` is the declaration.
  static const LintCode code = LintCode(
    'model_in_models_folder',
    "'{0}' is not part of a service: a services package keeps its models, enums, ids, errors and events in "
        "'${ModelsFolder.path}'.",
    correctionMessage: "Move '{0}' to its own file under '${ModelsFolder.path}', in the folder of its feature.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ModelInModelsFolder()
    : super(
        name: 'model_in_models_folder',
        description: "What is not part of a service is declared in '${ModelsFolder.path}'.",
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the declarations that break [ModelInModelsFolder].
final class _Visitor extends SimpleAstVisitor<void> {
  final ModelInModelsFolder rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    final source = ServiceSource.of(node);
    if (source == null || !source.isInSrc) return;
    final isServiceFile = ServiceDeclaration.inUnit(node).isNotEmpty;
    for (final declaration in ModelsFolder.modelsIn(node)) {
      final isFunctionOrVariable = declaration is FunctionDeclaration || declaration is TopLevelVariableDeclaration;
      if (!isServiceFile && isFunctionOrVariable) continue;
      final name = ModelsFolder.nameOf(declaration);
      rule.reportAtToken(name, arguments: <Object>[name.lexeme]);
    }
  }
}
