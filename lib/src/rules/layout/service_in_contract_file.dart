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

/// A warning on a service written in another file than its contract: the
/// contract and its implementations are read together, so they live in one
/// file, the file of the contract.
///
/// Bad:
///
/// ```dart
/// // lib/src/clock/clock_service.dart
/// abstract interface class ClockService {
///   DateTime now();
/// }
///
/// // lib/src/clock/system_clock_service.dart
/// @Service(isInternal: true)
/// final class ClockServiceImpl extends ServiceImpl implements ClockService {}
/// ```
///
/// Good:
///
/// ```dart
/// // lib/src/clock/clock_service.dart
/// abstract interface class ClockService {
///   DateTime now();
/// }
///
/// @Service(isInternal: true)
/// final class ClockServiceImpl extends ServiceImpl implements ClockService {}
/// ```
///
/// A contract of another package, or of a generated file such as a Pigeon
/// interface, is not reported: it cannot be moved. There is no quick fix,
/// since moving the class means merging the imports of two files: cut the
/// class, paste it below its contract, and delete the file left empty.
final class ServiceInContractFile extends AnalysisRule {
  /// The diagnostic: `{0}` is the service, `{1}` its contract.
  static const LintCode code = LintCode(
    'service_in_contract_file',
    "'{0}' implements '{1}', which is declared in another file: a service lives in the file of its contract.",
    correctionMessage: "Move '{0}' below '{1}', in the file of '{1}'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceInContractFile()
    : super(name: 'service_in_contract_file', description: 'A service is declared in the file of its contract.');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the services that break [ServiceInContractFile].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceInContractFile rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    final source = ServiceSource.of(node);
    if (source == null) return;
    for (final service in ServiceDeclaration.inUnit(node)) {
      final contract = service.contract;
      if (contract == null || source.declares(contract) || !source.isOwnHandWritten(contract)) continue;
      rule.reportAtToken(service.name, arguments: <Object>[service.name.lexeme, contract.name ?? '']);
    }
  }
}
