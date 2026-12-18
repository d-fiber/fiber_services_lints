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
import 'package:fiber_services_lints/src/analysis/layout/top_level_uses.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a public top-level variable of `lib/src/`, a constant or a
/// preference, and on a use of one from another file: what a service
/// declares at the top of its file is its own, so no other service reads
/// or changes it.
///
/// Bad:
///
/// ```dart
/// // lib/src/location/location_service.dart
/// const double earthRadiusMeters = 6371000;
/// ```
///
/// Good:
///
/// ```dart
/// // lib/src/location/location_service.dart
/// const double _earthRadiusMeters = 6371000;
/// ```
///
/// The quick fix makes the variable private and renames its uses in the
/// file; a use from another file has no fix, since the value is then
/// declared in that service too, or made a model of `lib/models/`. The
/// parts of a library read their variables as one file.
final class ServicePrivateConstants extends AnalysisRule {
  /// The diagnostic: `{0}` is the variable, `{1}` what is wrong with it,
  /// `{2}` how to fix it.
  static const LintCode code = LintCode(
    'service_private_constants',
    "'{0}' {1}: a top-level variable of a service belongs to the file of that service.",
    correctionMessage: '{2}',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServicePrivateConstants()
    : super(
        name: 'service_private_constants',
        description: "A top-level variable of 'lib/src/' is private to the file of its service.",
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the variables and the uses that break [ServicePrivateConstants].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServicePrivateConstants rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    final source = ServiceSource.of(node);
    if (source == null) return;
    if (source.isInSrc) {
      for (final declaration in node.declarations.whereType<TopLevelVariableDeclaration>()) {
        for (final variable in declaration.variables.variables) {
          final name = variable.name.lexeme;
          if (name.startsWith('_')) continue;
          rule.reportAtToken(
            variable.name,
            arguments: <Object>[name, 'is public', "Make it private, '_$name', and rename its uses in the file."],
          );
        }
      }
    }
    final library = node.declaredFragment?.element;
    TopLevelUses.usesIn(node).forEach((use, element) {
      if (element is! TopLevelVariableElement || element.library == library) return;
      if (!source.isOwnSource(element)) return;
      rule.reportAtNode(
        use,
        arguments: <Object>[
          element.name ?? '',
          'is read from another file',
          "Declare it in this service as a private variable, or make it a model of 'lib/models/'.",
        ],
      );
    });
  }
}
