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

/// A warning on a service whose name is not the name of its contract
/// followed by `Impl`: the implementation is found from the contract alone,
/// and the contract from the implementation.
///
/// Bad:
///
/// ```dart
/// abstract interface class ClockService {}
///
/// @Service(isInternal: true)
/// final class SystemClockService extends ServiceImpl implements ClockService {}
/// ```
///
/// Good:
///
/// ```dart
/// abstract interface class ClockService {}
///
/// @Service(isInternal: true)
/// final class ClockServiceImpl extends ServiceImpl implements ClockService {}
/// ```
///
/// A contract has one implementation in its package, so a second one, which
/// cannot have the same name, is reported too. A service with no contract is
/// reported by `service_impl_contract` instead. The quick fix renames the
/// class and its uses in the same file; a use in another file, and the
/// generated `services.g.dart` at the next build, are renamed after.
final class ServiceImplName extends AnalysisRule {
  /// The diagnostic: `{0}` is the service, `{1}` its contract, `{2}` the
  /// name it takes.
  static const LintCode code = LintCode(
    'service_impl_name',
    "'{0}' implements '{1}', so it is named '{2}'.",
    correctionMessage: "Rename it to '{2}': a contract has one implementation, named after it.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceImplName()
    : super(name: 'service_impl_name', description: "A service is named after its contract, followed by 'Impl'.");

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the services that break [ServiceImplName].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceImplName rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final service in ServiceDeclaration.inUnit(node)) {
      final contract = service.contract?.name;
      if (contract == null) continue;
      final expected = ServiceDeclaration.implementationNameOf(contract);
      if (service.name.lexeme == expected) continue;
      rule.reportAtToken(service.name, arguments: <Object>[service.name.lexeme, contract, expected]);
    }
  }
}
