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

/// A warning on a class that extends `ServiceImpl` without `@Service()`:
/// the builder creates only the classes annotated with it, so the service
/// would never be created, and `Services` would not offer it.
///
/// Bad:
///
/// ```dart
/// final class ClockServiceImpl extends ServiceImpl implements ClockService {}
/// ```
///
/// Good:
///
/// ```dart
/// @Service()
/// final class ClockServiceImpl extends ServiceImpl implements ClockService {}
/// ```
///
/// Every argument of `@Service()` has a default, so the quick fix writes
/// `@Service()`; add `isInternal: true`, `isLazy: true` or an `order` after. A
/// class annotated with `@Service()` that does not extend `ServiceImpl` is
/// reported by `service_impl_contract`.
final class ServiceAnnotation extends AnalysisRule {
  /// The diagnostic: `{0}` is the class.
  static const LintCode code = LintCode(
    'service_annotation',
    "'{0}' extends 'ServiceImpl' without '@Service()', so the builder never creates it.",
    correctionMessage: "Annotate it with '@Service()'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceAnnotation() : super(name: 'service_annotation', description: "A service is annotated with '@Service()'.");

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the classes that break [ServiceAnnotation].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceAnnotation rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final service in ServiceDeclaration.inUnit(node)) {
      if (service.isAnnotated) continue;
      rule.reportAtToken(service.name, arguments: <Object>[service.name.lexeme]);
    }
  }
}
