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

/// A warning on a file of `lib/src/` that declares no service, a `part of`
/// written by hand included: `lib/src/` holds the files of the services
/// only, so what a service needs is read in its own file.
///
/// Bad:
///
/// ```dart
/// // lib/src/backup/backup_schedule.dart
/// part of 'backup_service.dart';
///
/// const Duration backupEvery = Duration(hours: 24);
///
/// String archiveNameOf(DateTime at) => 'backup_${at.millisecondsSinceEpoch}.zip';
/// ```
///
/// Good:
///
/// ```dart
/// // lib/src/backup/backup_service.dart
/// const Duration _backupEvery = Duration(hours: 24);
///
/// ...
///
/// extension on BackupServiceImpl {
///   String archiveNameOf(DateTime at) => 'backup_${at.millisecondsSinceEpoch}.zip';
/// }
/// ```
///
/// The diagnostic goes on the `part of` directive, or on the first function
/// or variable of the file. A file that declares only types is left to
/// `model_in_models_folder`, which reports each of them, and the generated
/// files, `lib/gen/`, `lib/models/` and the files at the root of `lib/` are
/// not read. There is no quick fix, since the file has to be deleted.
final class OnlyServiceFilesInSrc extends AnalysisRule {
  /// The diagnostic: `{0}` is the name of the file.
  static const LintCode code = LintCode(
    'only_service_files_in_src',
    "'{0}' declares no service: 'lib/src/' holds the files of the services only.",
    correctionMessage:
        'Move its functions to the unnamed extension of the service that uses them, its constants to the file of '
        "that service as private constants, its types to 'lib/models/', then delete the file.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  OnlyServiceFilesInSrc()
    : super(name: 'only_service_files_in_src', description: "'lib/src/' holds the files of the services only.");

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the files that break [OnlyServiceFilesInSrc].
final class _Visitor extends SimpleAstVisitor<void> {
  final OnlyServiceFilesInSrc rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    final source = ServiceSource.of(node);
    if (source == null || !source.isInSrc) return;
    if (ServiceDeclaration.inUnit(node).isNotEmpty) return;
    final name = source.uri.pathSegments.last;
    final partOf = node.directives.whereType<PartOfDirective>().firstOrNull;
    if (partOf != null) {
      rule.reportAtNode(partOf, arguments: <Object>[name]);
      return;
    }
    for (final declaration in node.declarations) {
      switch (declaration) {
        case FunctionDeclaration(name: final token):
          rule.reportAtToken(token, arguments: <Object>[name]);
          return;
        case TopLevelVariableDeclaration(:final variables):
          rule.reportAtToken(variables.variables.first.name, arguments: <Object>[name]);
          return;
        default:
          continue;
      }
    }
  }
}
