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
import 'package:fiber_services_lints/src/analysis/database/database_name.dart';
import 'package:fiber_services_lints/src/analysis/naming/text_name.dart';

/// A warning on the name of a `@Table`, a `@DatabaseView` or a
/// `@ColumnName` that is not in snake_case: the build of fiber_database
/// writes the getter of a table or a view in lowerCamelCase from it, and
/// the database keeps it as the name of the table or the column.
///
/// Bad:
///
/// ```dart
/// @Table(name: 'bookTags')
/// final class BookTag { ... }
/// ```
///
/// Good:
///
/// ```dart
/// @Table(name: 'book_tags')
/// final class BookTag { ... }
/// ```
///
/// The quick fix writes the name in snake_case. For a table or a column the
/// devices may already hold, it also keeps the old name in
/// `renamedFrom:` or `@RenamedFrom`, so the next version renames them and
/// keeps their rows.
final class TableNameFormat extends AnalysisRule {
  /// The diagnostic: `{0}` is what the name names, `{1}` the name, `{2}`
  /// what is wrong with it, `{3}` the name to write instead.
  static const LintCode code = LintCode(
    'table_name_format',
    "The {0} name '{1}' {2}: a name of the database is written in lowercase letters, digits and underscores, and the "
        'build writes its getter in lowerCamelCase.',
    correctionMessage: "Name it in snake_case, starting with a letter, such as '{3}'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  TableNameFormat()
    : super(
        name: 'table_name_format',
        description: 'The names of the tables, the views and the columns are in snake_case.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addAnnotation(this, _Visitor(this));
}

/// Reports the names that break [TableNameFormat].
final class _Visitor extends SimpleAstVisitor<void> {
  final TableNameFormat rule;

  _Visitor(this.rule);

  @override
  void visitAnnotation(Annotation node) {
    final written = DatabaseName.of(node);
    if (written == null) return;
    final name = TextName(written.literal.value);
    final fault = name.fault;
    if (fault == null) return;
    rule.reportAtNode(
      written.literal,
      arguments: <Object>[written.kind.name, name.text, fault, name.suggestion('${written.kind.name}s')],
    );
  }
}
