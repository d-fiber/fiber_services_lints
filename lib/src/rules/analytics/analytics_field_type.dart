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
import 'package:fiber_services_lints/src/analysis/analytics/track_field.dart';

/// A warning on a parameter of a `@Track` whose type an event cannot keep:
/// a field is a number, a bool, an enum, an extension type over a number or
/// a bool, or a `@Json` model of them, each nullable or not, so that every
/// value of the event is a plain value the reports count and compare.
///
/// Bad:
///
/// ```dart
/// @Track()
/// void completed({required Duration openFor, required List<int> steps});
/// ```
///
/// Good:
///
/// ```dart
/// @Track()
/// void completed({required int openForMinutes, required int stepCount});
/// ```
///
/// A `Duration` or a `DateTime` becomes an `int` whose name carries the
/// unit, a `List` its length. A `String` is left to
/// `analytics_no_personal_data`. The build refuses the same types. There is
/// no quick fix: only the developer knows which number to keep.
final class AnalyticsFieldType extends AnalysisRule {
  /// The diagnostic: `{0}` is the parameter, `{1}` its type.
  static const LintCode code = LintCode(
    'analytics_field_type',
    "'{0}' is a {1}, which an analytics event cannot keep.",
    correctionMessage:
        'Give it a number, a bool, an enum, an extension type over a number or a bool, or a @Json model of them: '
        'a Duration becomes an int whose name carries the unit, such as openForMinutes.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  AnalyticsFieldType()
    : super(
        name: 'analytics_field_type',
        description: 'A field of an analytics event is a number, a bool, an enum or a @Json model of them.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addMethodDeclaration(this, _Visitor(this));
}

/// Reports the parameters that break [AnalyticsFieldType].
final class _Visitor extends SimpleAstVisitor<void> {
  final AnalyticsFieldType rule;

  _Visitor(this.rule);

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    final group = node.parent?.parent;
    if (group is! ClassDeclaration || !group.metadata.any(AnalyticsGroups.isGroup)) return;
    if (!node.metadata.any(AnalyticsGroups.isTrack)) return;
    for (final parameter in node.parameters?.parameters ?? const <FormalParameter>[]) {
      final element = parameter.declaredFragment?.element;
      final name = parameter.name;
      if (element == null || name == null) continue;
      if (TrackField.kindOf(element.type) != TrackFieldKind.refused) continue;
      rule.reportAtToken(name, arguments: <Object>[name.lexeme, element.type.getDisplayString()]);
    }
  }
}
