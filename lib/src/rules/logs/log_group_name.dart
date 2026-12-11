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
import 'package:fiber_services_lints/src/analysis/logs/service_log_group.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on the group of log messages of a file of services that is
/// not named after the service: for the contract `<X>Service`, the group
/// is `<X>Logs` and its tag `<X>` in snake case, so a log read in the
/// console or the database names the service that wrote it, and
/// `log.<x>` writes it.
///
/// Bad:
///
/// ```dart
/// @LogMessages(tag: 'tasks')
/// abstract final class TodoLogs { ... }
///
/// abstract interface class TaskService { ... }
/// ```
///
/// Good:
///
/// ```dart
/// @LogMessages(tag: 'task')
/// abstract final class TaskLogs { ... }
///
/// abstract interface class TaskService { ... }
/// ```
///
/// The diagnostic goes on the name of the group, or on its tag when only
/// the tag differs. A tag that is not a plain string is left alone.
final class LogGroupName extends AnalysisRule {
  /// The diagnostic: `{0}` is the group, `{1}` the service, `{2}` the name,
  /// `{3}` the tag, `{4}` the getter of the group on `log`.
  static const LintCode code = LintCode(
    'log_group_name',
    "'{0}' is the group of log messages of '{1}', so it is named '{2}' with the tag '{3}'.",
    correctionMessage:
        "Name the group '{2}' and give it the tag '{3}', then build again: its messages are then written with "
        "'log.{4}'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  LogGroupName()
    : super(
        name: 'log_group_name',
        description: 'The group of log messages of a service is named after it, and so is its tag.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));

  /// The getter the log builder gives a group of [tag]: [tag] in
  /// lowerCamelCase, so `launch_counter` gives `launchCounter`.
  static String getterOf(String tag) {
    final words = tag.split('_').where((word) => word.isNotEmpty).toList();
    return <String>[
      for (var i = 0; i < words.length; i++) i == 0 ? words[i] : '${words[i][0].toUpperCase()}${words[i].substring(1)}',
    ].join();
  }
}

/// Reports the group that breaks [LogGroupName].
final class _Visitor extends SimpleAstVisitor<void> {
  final LogGroupName rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    final group = ServiceLogGroup.of(node);
    if (group == null || (group.isNamed && group.isTagged)) return;
    final name = group.group.namePart.typeName;
    final arguments = <Object>[name.lexeme, group.owner, group.name, group.tag, LogGroupName.getterOf(group.tag)];
    final literal = group.tagLiteral;
    if (group.isNamed && literal != null) {
      rule.reportAtNode(literal, arguments: arguments);
      return;
    }
    rule.reportAtToken(name, arguments: arguments);
  }
}
