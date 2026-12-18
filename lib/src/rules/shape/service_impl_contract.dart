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

/// A warning on a service that does not extend `ServiceImpl`, or that
/// implements no contract: every service is a contract that the rest of the
/// app reads, and an implementation that extends `ServiceImpl`, the only way
/// it gets `init()`, `dispose()` and its `log`, `analytika` and `daemon`.
///
/// Bad:
///
/// ```dart
/// @Service()
/// final class AnalyticsService extends ServiceImpl {}
///
/// @Service()
/// final class ClockServiceImpl extends ClockService implements ServiceImpl {}
/// ```
///
/// Good:
///
/// ```dart
/// abstract interface class AnalyticsService {}
///
/// @Service()
/// final class AnalyticsServiceImpl extends ServiceImpl implements AnalyticsService {}
/// ```
///
/// A service that implements several interfaces, as
/// `implements FlagService, Resettable`, has no contract either: the
/// builder registers it as itself. This rule alone reports it, and the
/// rules on the name of the contract and of its file wait for it to have
/// one.
///
/// There is no quick fix: the contract holds what the app reads of the
/// service, which only the developer can write.
final class ServiceImplContract extends AnalysisRule {
  /// The diagnostic: `{0}` is the service, `{1}` what it lacks.
  static const LintCode code = LintCode(
    'service_impl_contract',
    "'{0}' is a service, so it extends 'ServiceImpl' and implements its contract: {1}.",
    correctionMessage:
        "Write it 'final class {0} extends ServiceImpl implements <Contract>', below the 'abstract interface "
        "class' of its contract.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceImplContract()
    : super(name: 'service_impl_contract', description: "A service extends 'ServiceImpl' and implements its contract.");

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the services that break [ServiceImplContract].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceImplContract rule;

  _Visitor(this.rule);

  /// What a service without a contract lacks: none of [interfaces] is its
  /// contract when it has several.
  static String _withoutContract(List<String> interfaces) => interfaces.length < 2
      ? 'it implements no contract'
      : "it implements ${interfaces.map((name) => "'$name'").join(' and ')}, so none is its contract and it is "
            'registered as itself';

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final service in ServiceDeclaration.inUnit(node)) {
      final lacks = !service.isExtendingServiceImpl
          ? "it does not extend 'ServiceImpl'"
          : service.contract == null
          ? _withoutContract(service.interfaceNames)
          : null;
      if (lacks == null) continue;
      rule.reportAtToken(service.name, arguments: <Object>[service.name.lexeme, lacks]);
    }
  }
}
