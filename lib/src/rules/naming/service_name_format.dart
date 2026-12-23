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
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/error/error.dart';
import 'package:fiber_services_lints/src/analysis/naming/text_name.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';

/// A warning on the `name` of a `@Service` that the build would refuse:
/// the name is written in snake_case, like the name of a job, and the
/// build writes it in lowerCamelCase as the getter of the service.
///
/// Bad:
///
/// ```dart
/// @Service(name: 'sharedPrefs')
/// final class SharedPreferencesServiceImpl extends ServiceImpl implements SharedPreferencesService { ... }
/// ```
///
/// Good:
///
/// ```dart
/// @Service(name: 'shared_prefs')
/// final class SharedPreferencesServiceImpl extends ServiceImpl implements SharedPreferencesService { ... }
/// ```
///
/// The quick fix writes the name in snake_case. The getter stays the same,
/// `Services.settings.sharedPrefs`.
final class ServiceNameFormat extends AnalysisRule {
  /// The diagnostic: `{0}` is the name, `{1}` what is wrong with it, `{2}`
  /// the name to write instead.
  static const LintCode code = LintCode(
    'service_name_format',
    "The service name '{0}' {1}: a service is named in lowercase letters, digits and underscores, and the build "
        'writes its getter in lowerCamelCase.',
    correctionMessage: "Name it in snake_case, starting with a letter, such as '{2}'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceNameFormat()
    : super(name: 'service_name_format', description: 'The name of a @Service is in snake_case and gives its getter.');

  @override
  LintCode get diagnosticCode => code;

  /// The literal that names the service in [meta], `null` when [meta] is
  /// not a `@Service` or does not write its name as a plain string.
  static SimpleStringLiteral? nameOf(Annotation meta) {
    final element = meta.element;
    final type = element is ConstructorElement ? element.enclosingElement : element;
    if (type?.name != 'Service' || !ServiceDeclaration.isFromFiberServices(type)) return null;
    for (final argument in meta.arguments?.arguments ?? const <Argument>[]) {
      if (argument is NamedArgument && argument.name.lexeme == 'name') {
        final value = argument.argumentExpression;
        return value is SimpleStringLiteral ? value : null;
      }
    }
    return null;
  }

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addAnnotation(this, _Visitor(this));
}

/// Reports the names that break [ServiceNameFormat].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceNameFormat rule;

  _Visitor(this.rule);

  @override
  void visitAnnotation(Annotation node) {
    final literal = ServiceNameFormat.nameOf(node);
    if (literal == null) return;
    final name = TextName(literal.value);
    final fault = name.fault;
    if (fault == null) return;
    rule.reportAtNode(literal, arguments: <Object>[name.text, fault, name.suggestion('preferences')]);
  }
}
