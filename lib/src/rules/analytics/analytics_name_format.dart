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
import 'package:fiber_services_lints/src/analysis/naming/text_name.dart';

/// A warning on the `tag` or the `name` of an `@Analytics` that the build
/// would refuse: both are written in snake_case, the tag starts the name of
/// each event, and the build writes the getter of the group on `analytika`
/// in lowerCamelCase.
///
/// Bad:
///
/// ```dart
/// @Analytics(tag: 'taskSync')
/// abstract final class TaskSyncAnalytics { ... }
/// ```
///
/// Good:
///
/// ```dart
/// @Analytics(tag: 'task_sync')
/// abstract final class TaskSyncAnalytics { ... }
/// ```
///
/// The quick fix writes the text in snake_case. The getter stays the same,
/// `analytika.taskSync`.
final class AnalyticsNameFormat extends AnalysisRule {
  /// The diagnostic: `{0}` is `tag` or `name`, `{1}` the text, `{2}` what
  /// is wrong with it, `{3}` the text to write instead.
  static const LintCode code = LintCode(
    'analytics_name_format',
    "The analytics {0} '{1}' {2}: a group of analytics events is named in lowercase letters, digits and "
        'underscores, and the build writes its getter on analytika in lowerCamelCase.',
    correctionMessage: "Write it in snake_case, starting with a letter, such as '{3}'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  AnalyticsNameFormat()
    : super(name: 'analytics_name_format', description: 'The tag and the name of an @Analytics are in snake_case.');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addAnnotation(this, _Visitor(this));
}

/// Reports the tags and the names that break [AnalyticsNameFormat].
final class _Visitor extends SimpleAstVisitor<void> {
  final AnalyticsNameFormat rule;

  _Visitor(this.rule);

  @override
  void visitAnnotation(Annotation node) {
    if (node.parent is! ClassDeclaration || !AnalyticsGroups.isGroup(node)) return;
    for (final argument in node.arguments?.arguments ?? const <Argument>[]) {
      if (argument is! NamedArgument) continue;
      final label = argument.name.lexeme;
      final value = argument.argumentExpression;
      if ((label != 'tag' && label != 'name') || value is! SimpleStringLiteral) continue;
      final name = TextName(value.value);
      final fault = name.fault;
      if (fault == null) continue;
      rule.reportAtNode(value, arguments: <Object>[label, name.text, fault, name.suggestion('payment')]);
    }
  }
}
