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

/// A warning on an extension on the contract of a service: everything the
/// app reads of a service is in its contract, documented, and implemented
/// by the service. The only extension of a file of services is the unnamed
/// one of the implementation, which holds its helpers.
///
/// Bad:
///
/// ```dart
/// abstract interface class FeatureFlagService {
///   bool isOn(String flag);
/// }
///
/// extension FeatureFlagShortcutsExtension on FeatureFlagService {
///   bool get isBetaOn => isOn('beta');
/// }
/// ```
///
/// Good:
///
/// ```dart
/// abstract interface class FeatureFlagService {
///   /// Whether the beta features are on.
///   bool get isBetaOn;
///
///   bool isOn(String flag);
/// }
/// ```
///
/// Named or not, an extension on a contract declared in the file is
/// reported. A named extension on the implementation is left to
/// `service_extension_layout`. There is no quick fix: the members are added
/// to the contract and implemented by the service.
final class ContractWithoutExtension extends AnalysisRule {
  /// The diagnostic: `{0}` is the extension, `{1}` the contract.
  static const LintCode code = LintCode(
    'contract_without_extension',
    "'{0}' adds to the contract '{1}': everything the app reads is in the contract, documented.",
    correctionMessage: "Add its members to '{1}', implement them in its service, then remove the extension.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ContractWithoutExtension()
    : super(
        name: 'contract_without_extension',
        description: 'Everything the app reads of a service is in its contract, never in an extension.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the extensions that break [ContractWithoutExtension].
final class _Visitor extends SimpleAstVisitor<void> {
  final ContractWithoutExtension rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    final contracts = <Object>[
      for (final service in ServiceDeclaration.inUnit(node))
        if (service.contract case final contract?) contract,
    ];
    for (final extension in node.declarations.whereType<ExtensionDeclaration>()) {
      final extended = extension.onClause?.extendedType.type?.element;
      if (extended == null || !contracts.contains(extended)) continue;
      final name = extension.name;
      rule.reportAtToken(
        name ?? extension.extensionKeyword,
        arguments: <Object>[name?.lexeme ?? 'extension on ${extended.name}', extended.name ?? ''],
      );
    }
  }
}
