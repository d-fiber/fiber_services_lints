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
import 'package:fiber_services_lints/src/analysis/services/contract_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/package_barrel.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on the contract of a service the app reads that the library
/// of the package does not export.
///
/// A service that is not `isInternal` gets a getter in `Services`, which
/// returns its contract: without the export, the app reads the getter but
/// cannot name what it returns.
///
/// Bad:
///
/// ```dart
/// // lib/services.dart
/// export 'package:services/gen/services.g.dart';
/// // TaskService is missing
/// ```
///
/// Good:
///
/// ```dart
/// export 'package:services/src/tasks/task_service.dart' show TaskService;
/// ```
///
/// A contract with no member is left to `empty_contract_internal`, and a
/// package without a library named after it is left alone. The quick fix
/// writes the export in the library.
final class ContractExported extends AnalysisRule {
  /// The diagnostic: `{0}` is the contract, `{1}` the library.
  static const LintCode code = LintCode(
    'contract_exported',
    "'{0}' is the contract of a service the app reads, but '{1}' does not export it.",
    correctionMessage: "Export it from '{1}', with 'show {0}'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ContractExported()
    : super(
        name: 'contract_exported',
        description: 'The library of the package exports the contract of every service that is not internal.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(rule: this, context: context));

  /// The contracts of [unit] that [barrel] should export and does not.
  static List<ContractDeclaration> missingIn({required CompilationUnit unit, required PackageBarrel barrel}) {
    final source = ServiceSource.of(unit);
    if (source == null || !source.isInSrc) return const <ContractDeclaration>[];
    return <ContractDeclaration>[
      for (final contract in ContractDeclaration.inUnit(unit))
        if (contract.members.isNotEmpty &&
            contract.services.every((service) => !ServiceDeclaration.isInternal(service.element)) &&
            !barrel.isExported(name: contract.name.lexeme, declaredIn: source.uri))
          contract,
    ];
  }
}

/// Reports the contracts that break [ContractExported].
final class _Visitor extends SimpleAstVisitor<void> {
  final ContractExported rule;
  final RuleContext context;

  _Visitor({required this.rule, required this.context});

  @override
  void visitCompilationUnit(CompilationUnit node) {
    final uri = node.declaredFragment?.source.uri;
    final barrel = uri == null ? null : PackageBarrel.of(context: context, fileUri: uri);
    if (barrel == null) return;
    for (final contract in ContractExported.missingIn(unit: node, barrel: barrel)) {
      rule.reportAtToken(contract.name, arguments: <Object>[contract.name.lexeme, 'lib/${barrel.file.shortName}']);
    }
  }
}
