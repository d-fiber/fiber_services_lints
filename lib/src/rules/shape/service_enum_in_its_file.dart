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
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a private enum of a file of services, and on a use from
/// another file of an enum of `lib/src/`: an enum a service keeps for
/// itself is public, as a type of the package is, but only its file reads
/// it. An enum two services share, or the app reads, is a model of
/// `lib/models/`.
///
/// Bad:
///
/// ```dart
/// // lib/src/flags/feature_flag_service.dart
/// enum _FlagSource { server, override }
///
/// // lib/src/flags/flag_report_service.dart
/// FlagSource source = FlagSource.server;
/// ```
///
/// Good:
///
/// ```dart
/// // lib/src/flags/feature_flag_service.dart
/// enum FlagSource { server, override }
///
/// // lib/models/flags/flag_source.dart, when another service reads it
/// enum FlagSource { server, override }
/// ```
///
/// The quick fix makes a private enum public and renames its uses in the
/// file. A use from another file has no fix: move the enum to
/// `lib/models/`. An enum the contract names is reported by
/// `service_contract_types` as well.
final class ServiceEnumInItsFile extends AnalysisRule {
  /// The diagnostic: `{0}` is the enum, `{1}` what is wrong with it, `{2}`
  /// how to fix it.
  static const LintCode code = LintCode(
    'service_enum_in_its_file',
    "'{0}' {1}: an enum of a service is public, and read by the file of that service only.",
    correctionMessage: '{2}',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceEnumInItsFile()
    : super(
        name: 'service_enum_in_its_file',
        description: 'An enum of a service is public, and read by the file of that service only.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the enums and the uses that break [ServiceEnumInItsFile].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceEnumInItsFile rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    final source = ServiceSource.of(node);
    if (source == null) return;
    if (source.isInSrc && ServiceDeclaration.inUnit(node).isNotEmpty) {
      for (final declaration in node.declarations.whereType<EnumDeclaration>()) {
        final name = declaration.namePart.typeName;
        if (!name.lexeme.startsWith('_')) continue;
        final public = name.lexeme.replaceFirst(RegExp('^_+'), '');
        rule.reportAtToken(
          name,
          arguments: <Object>[name.lexeme, 'is private', "Make it public, '$public', and rename its uses in the file."],
        );
      }
    }
    final library = node.declaredFragment?.element;
    final reported = <int>{};
    TopLevelUses.usesIn(node).forEach((use, element) {
      if (element is! EnumElement || element.library == library) return;
      if (!source.isOwnSource(element) || !reported.add(use.offset)) return;
      rule.reportAtNode(
        use,
        arguments: <Object>[
          element.name ?? '',
          'is read from another file',
          "Move it to 'lib/models/', where the services share their models.",
        ],
      );
    });
  }
}
