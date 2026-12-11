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
import 'package:fiber_services_lints/src/analysis/services/service_names.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a service of `lib/src/` whose name does not end with
/// `Service`: the name a service is read as, its contract or the service
/// itself, tells what it is wherever it is read, and gives its file name.
///
/// Bad:
///
/// ```dart
/// abstract interface class Clock {
///   DateTime now();
/// }
///
/// @Service(isInternal: true)
/// final class ClockImpl extends ServiceImpl implements Clock {}
/// ```
///
/// Good:
///
/// ```dart
/// abstract interface class ClockService {
///   DateTime now();
/// }
///
/// @Service(isInternal: true)
/// final class ClockServiceImpl extends ServiceImpl implements ClockService {}
/// ```
///
/// Only the name the service is read as is reported: `Clock` above, not
/// `ClockImpl`. The quick fix adds `Service` to that name and to its uses
/// in the same file; a use in another file is renamed by hand.
final class ServiceNameSuffix extends AnalysisRule {
  /// The diagnostic: `{0}` is the name, `{1}` the name with the suffix.
  static const LintCode code = LintCode(
    'service_name_suffix',
    "'{0}' is the name a service is read as, so it ends with 'Service'.",
    correctionMessage: "Rename it to '{1}'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceNameSuffix()
    : super(name: 'service_name_suffix', description: "The name a service is read as ends with 'Service'.");

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the names that break [ServiceNameSuffix].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceNameSuffix rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    final source = ServiceSource.of(node);
    if (source == null || !source.isInSrc) return;
    for (final name in ServiceNames.declaredIn(unit: node, source: source)) {
      if (name.lexeme.endsWith(ServiceNames.suffix)) continue;
      rule.reportAtToken(name, arguments: <Object>[name.lexeme, ServiceNames.withSuffix(name.lexeme)]);
    }
  }
}
