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
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a contract, or a member of a contract, with no doc
/// comment.
///
/// The contract is what the app reads, often from another team: its doc
/// comments say what each member gives and when, which the name alone
/// cannot. The implementation, its helpers and the models are not checked.
///
/// Bad:
///
/// ```dart
/// abstract interface class SyncService {
///   Future<SyncResult> sync();
/// }
/// ```
///
/// Good:
///
/// ```dart
/// /// Sends the tasks changed since the last sync.
/// abstract interface class SyncService {
///   /// Sends the changed tasks, unless the device is offline.
///   Future<SyncResult> sync();
/// }
/// ```
final class DocumentedContract extends AnalysisRule {
  /// The diagnostic: `{0}` is the contract or the member, `{1}` what it is.
  static const LintCode code = LintCode(
    'documented_contract',
    "'{0}' has no doc comment: {1} is what the app reads, so it says what it gives and when.",
    correctionMessage: "Write a '///' comment above it: what it gives, when, and an example when it helps.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  DocumentedContract()
    : super(name: 'documented_contract', description: 'A contract and each of its members have a doc comment.');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the declarations that break [DocumentedContract].
final class _Visitor extends SimpleAstVisitor<void> {
  final DocumentedContract rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final contract in ContractDeclaration.inUnit(node)) {
      if (contract.node.documentationComment == null) {
        rule.reportAtToken(contract.name, arguments: <Object>[contract.name.lexeme, 'a contract']);
      }
      for (final member in contract.members) {
        if (member.documentationComment != null) continue;
        for (final name in ContractDeclaration.namesOf(member).take(1)) {
          rule.reportAtToken(name, arguments: <Object>[name.lexeme, 'a member of a contract']);
        }
      }
    }
  }
}
