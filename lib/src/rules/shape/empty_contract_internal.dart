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
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a service whose contract has no member and that is not
/// `@Service(isInternal: true)`.
///
/// A contract with no member gives the app nothing to read: such a service
/// only works in its `init()` or for the other services, so it stays out of
/// `Services`, where a getter would return an empty interface. An internal
/// service is still created, started and released with the others.
///
/// Bad:
///
/// ```dart
/// abstract interface class AnalyticsService {}
///
/// @Service()
/// final class AnalyticsServiceImpl extends ServiceImpl implements AnalyticsService { ... }
/// ```
///
/// Good:
///
/// ```dart
/// @Service(isInternal: true)
/// final class AnalyticsServiceImpl extends ServiceImpl implements AnalyticsService { ... }
/// ```
///
/// The quick fix writes `isInternal: true`.
final class EmptyContractInternal extends AnalysisRule {
  /// The diagnostic: `{0}` is the service, `{1}` its contract.
  static const LintCode code = LintCode(
    'empty_contract_internal',
    "'{1}' has no member, so the app has nothing to read from '{0}': a service with an empty contract is internal.",
    correctionMessage: "Write '@Service(isInternal: true)', or give '{1}' the members the app reads.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  EmptyContractInternal()
    : super(name: 'empty_contract_internal', description: 'A service whose contract has no member is internal.');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));

  /// The services of [unit] that should be internal, each with its
  /// `@Service` annotation.
  static List<Annotation> inUnit(CompilationUnit unit) {
    if (ServiceSource.of(unit) == null) return const <Annotation>[];
    return <Annotation>[
      for (final contract in ContractDeclaration.inUnit(unit))
        if (contract.members.isEmpty)
          for (final service in contract.services)
            if (!ServiceDeclaration.isInternal(service.element)) ?annotationOf(service.node),
    ];
  }

  /// The `@Service` annotation of [node], or null when it has none.
  static Annotation? annotationOf(ClassDeclaration node) => node.metadata
      .where(
        (annotation) => annotation.name.name == 'Service' && ServiceDeclaration.isFromFiberServices(annotation.element),
      )
      .firstOrNull;
}

/// Reports the services that break [EmptyContractInternal].
final class _Visitor extends SimpleAstVisitor<void> {
  final EmptyContractInternal rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    for (final annotation in EmptyContractInternal.inUnit(node)) {
      final service = annotation.parent as ClassDeclaration;
      final element = service.declaredFragment?.element;
      final contract = element == null ? null : ServiceDeclaration.contractOf(element);
      rule.reportAtNode(annotation, arguments: <Object>[service.namePart.typeName.lexeme, contract?.name ?? '']);
    }
  }
}
