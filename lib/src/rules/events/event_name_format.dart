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
import 'package:fiber_services_lints/src/analysis/naming/snake_case.dart';
import 'package:fiber_services_lints/src/analysis/services/event_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on the name of an `@Event` that is not in snake_case, or that
/// another event of the file already has: the name is what the logs and
/// the errors call the event, made of lowercase letters, digits and
/// underscores, starting with a letter, and unique in the app.
///
/// Bad:
///
/// ```dart
/// @Event('PaymentSucceeded')
/// final class PaymentSucceeded { ... }
/// ```
///
/// Good:
///
/// ```dart
/// @Event('payment_succeeded')
/// final class PaymentSucceeded { ... }
/// ```
///
/// The rule sees one file at a time: the build refuses two events of one
/// name in two files. The quick fix writes the name in snake_case,
/// `paymentSucceeded` giving `payment_succeeded`, unless another event of
/// the file has it. Events live in memory only, and their member under
/// `events` comes from the class, so renaming one changes nothing else.
final class EventNameFormat extends AnalysisRule {
  /// The diagnostic: `{0}` is the name, `{1}` what is wrong with it, `{2}`
  /// a name to write instead.
  static const LintCode code = LintCode(
    'event_name_format',
    "The event name '{0}' {1}: an event is named in lowercase letters, digits and underscores, unique in the app.",
    correctionMessage: "Name it in snake_case, starting with a letter, such as '{2}'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The names the build accepts.
  static final RegExp format = RegExp(r'^[a-z][a-z0-9]*(?:_[a-z0-9]+)*$');

  /// The rule, as the plugin registers it.
  EventNameFormat()
    : super(name: 'event_name_format', description: 'An event name is in snake_case and unique in the app.');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));

  /// The names the events of [unit] give, in the order of the file, a name
  /// that is not a plain string left out.
  static List<String> namesIn(CompilationUnit unit) => <String>[
    for (final event in EventDeclaration.inUnit(unit)) ?event.nameLiteral?.value,
  ];

  /// [name] in snake_case, or null when the build would still refuse it
  /// or another event of [unit] has it.
  static String? fixedOf({required String name, required CompilationUnit unit}) {
    final words = name.replaceAll(RegExp('[^A-Za-z0-9]+'), '_');
    final fixed = SnakeCase.of(words).replaceAll(RegExp('_+'), '_');
    if (!format.hasMatch(fixed) || namesIn(unit).contains(fixed)) return null;
    return fixed;
  }
}

/// Reports the names that break [EventNameFormat].
final class _Visitor extends SimpleAstVisitor<void> {
  final EventNameFormat rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    final seen = <String>[];
    for (final event in EventDeclaration.inUnit(node)) {
      final literal = event.nameLiteral;
      if (literal == null) continue;
      final name = literal.value;
      final fault = !EventNameFormat.format.hasMatch(name)
          ? 'is not in snake_case starting with a letter'
          : (seen.contains(name) ? 'names another event of this file too' : null);
      seen.add(name);
      if (fault == null) continue;
      final fixed = EventNameFormat.fixedOf(name: name, unit: node);
      rule.reportAtNode(literal, arguments: <Object>[name, fault, fixed ?? SnakeCase.of(event.name)]);
    }
  }
}
