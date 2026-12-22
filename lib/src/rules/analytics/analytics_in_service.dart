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
import 'package:fiber_services_lints/src/analysis/analytics/analytics_groups.dart';
import 'package:fiber_services_lints/src/analysis/logs/log_groups.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a group of analytics events, a class annotated with
/// `@Analytics`, declared in a file that declares no service, and on a
/// second group of a file of services: the events a service sends are read
/// with the service, in its file, in one group.
///
/// Bad:
///
/// ```dart
/// // lib/src/payments/payment_analytics.dart
/// @Analytics(tag: 'payment')
/// abstract final class PaymentAnalytics { ... }
/// ```
///
/// Good:
///
/// ```dart
/// // lib/src/payments/payment_service.dart
/// part '../../gen/analytika/payments/payment_service.g.dart';
///
/// @Analytics(tag: 'payment')
/// abstract final class PaymentAnalytics { ... }
///
/// abstract interface class PaymentService { ... }
///
/// @Service()
/// final class PaymentServiceImpl extends ServiceImpl implements PaymentService { ... }
/// ```
///
/// A group several services send goes in the file of one of them. There is
/// no quick fix: moving the group means changing its `part` and merging its
/// imports into those of the service, and merging two groups means choosing
/// one tag, which renames the events of the other. `service_file_order`
/// reports a group below the contract.
final class AnalyticsInService extends AnalysisRule {
  /// The diagnostic: `{0}` is the group, `{1}` where it is.
  static const LintCode code = LintCode(
    'analytics_in_service',
    "'{0}' is a group of analytics events {1}.",
    correctionMessage:
        "Move the events of '{0}' into the one group of the file of the service that sends them, above its "
        'contract.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  AnalyticsInService()
    : super(
        name: 'analytics_in_service',
        description: 'A group of analytics events is declared in the file of a service.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the groups that break [AnalyticsInService].
final class _Visitor extends SimpleAstVisitor<void> {
  final AnalyticsInService rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    final groups = AnalyticsGroups.of(node);
    final isInService = LogGroups.anchorOf(node) != null;
    for (final group in isInService ? groups.skip(1) : groups) {
      final name = group.namePart.typeName;
      final where = isInService
          ? "after '${groups.first.namePart.typeName.lexeme}', the group of this file"
          : 'in a file that declares no service';
      rule.reportAtToken(name, arguments: <Object>[name.lexeme, where]);
    }
  }
}
