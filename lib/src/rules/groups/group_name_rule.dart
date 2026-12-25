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

import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:fiber_lint/fiber_lint.dart';
import 'package:fiber_services_lints/src/analysis/groups/service_group.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A rule on the group of a file of services that is not named after the
/// service, or whose tag is not: each kind of group gives [groupOf].
///
/// The diagnostic goes on the name of the group, or on its tag when only
/// the tag differs, with `{0}` the group, `{1}` the service, `{2}` the
/// name, `{3}` the tag and `{4}` the getter of the group. A tag that is not
/// a plain string is left alone.
abstract class GroupNameRule extends CodeRule {
  /// The rule reporting [code].
  GroupNameRule({required super.code, required super.description});

  /// The group of [unit] this rule checks, or null when it has none.
  ServiceGroup? groupOf(CompilationUnit unit);

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(rule: this, context: context));
}

/// Reports the group that breaks a [GroupNameRule].
final class _Visitor extends RuleVisitor<GroupNameRule> {
  _Visitor({required super.rule, required super.context});

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    final group = rule.groupOf(node);
    if (group == null || (group.isNamed && group.isTagged)) return;
    final name = group.group.namePart.typeName;
    final arguments = <Object>[name.lexeme, group.owner, group.name, group.tag, group.getter];
    final literal = group.tagLiteral;
    if (group.isNamed && literal != null) {
      rule.reportAtNode(literal, arguments: arguments);
      return;
    }
    rule.reportAtToken(name, arguments: arguments);
  }
}
