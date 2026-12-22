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
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';
import 'package:fiber_services_lints/src/analysis/analytics/analytics_groups.dart';
import 'package:fiber_services_lints/src/analysis/analytics/track_field.dart';

/// A warning on a parameter of a `@Track` that may hold personal data: a
/// `String`, an extension type over one, a `@Json` model that holds one, or
/// a parameter or a field of its model whose name holds a word such as
/// `email`, `name`, `address`, `phone`, `user`, `device` or `id`.
///
/// Bad:
///
/// ```dart
/// @Track()
/// void voted({required String pollId, required String comment});
/// ```
///
/// Good:
///
/// ```dart
/// @Track()
/// void voted({required PollKind kind, required int commentLength});
/// ```
///
/// What the user typed becomes its length, a closed set of values an enum.
/// The words are matched whole, in camelCase or snake_case, whatever their
/// case: `paid` is not `id`, `account` is not `count`. There is no quick
/// fix: only the developer knows which enum or number to keep. The build
/// refuses the same parameters.
final class AnalyticsNoPersonalData extends AnalysisRule {
  /// The diagnostic: `{0}` is the parameter, `{1}` why it may hold personal
  /// data.
  static const LintCode code = LintCode(
    'analytics_no_personal_data',
    "'{0}' {1}, which may be personal data: an analytics event keeps only counts, choices and flags.",
    correctionMessage:
        'Keep a number, such as the length of a text, or an enum of the values that matter, and a name that '
        'says so.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  AnalyticsNoPersonalData()
    : super(name: 'analytics_no_personal_data', description: 'An analytics event keeps no text and no personal data.');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addMethodDeclaration(this, _Visitor(this));

  /// Why a parameter [name] of [type] may hold personal data, or null when
  /// it may not.
  static String? reasonOf({required String name, required DartType type}) {
    if (TrackField.kindOf(type) == TrackFieldKind.text) return 'holds a text';
    final word = TrackField.personalWordOf(name);
    if (word != null) return "is named after '$word'";
    final erased = type.extensionTypeErasure;
    if (erased is! InterfaceType || !TrackField.isJsonModel(erased.element)) return null;
    for (final field in TrackField.fieldsOf(erased.element)) {
      final fieldWord = TrackField.personalWordOf(field.name ?? '');
      if (fieldWord != null) return "holds the field '${field.name}', named after '$fieldWord'";
    }
    return null;
  }
}

/// Reports the parameters that break [AnalyticsNoPersonalData].
final class _Visitor extends SimpleAstVisitor<void> {
  final AnalyticsNoPersonalData rule;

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
      final reason = AnalyticsNoPersonalData.reasonOf(name: name.lexeme, type: element.type);
      if (reason == null) continue;
      rule.reportAtToken(name, arguments: <Object>[name.lexeme, reason]);
    }
  }
}
