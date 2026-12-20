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
import 'package:fiber_services_lints/src/analysis/services/event_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on an event that can change once sent: each field is `final`,
/// and the class has a `const` constructor, since every listener reads the
/// same object, one after the other.
///
/// Any type is allowed: events live in memory only, so nothing is saved.
///
/// Bad:
///
/// ```dart
/// @Event('payment_succeeded')
/// final class PaymentSucceeded {
///   String orderId;
///
///   PaymentSucceeded({required this.orderId});
/// }
/// ```
///
/// Good:
///
/// ```dart
/// @Event('payment_succeeded')
/// final class PaymentSucceeded {
///   final String orderId;
///
///   const PaymentSucceeded({required this.orderId});
/// }
/// ```
///
/// The quick fix makes a field `final`, and a constructor without a body
/// `const` once every field is `final`.
final class EventFieldType extends AnalysisRule {
  /// The diagnostic: `{0}` is the field or the class, `{1}` what is wrong.
  static const LintCode code = LintCode(
    'event_field_type',
    "'{0}' {1}: every listener reads the same event, which never changes once sent.",
    correctionMessage: 'Make each field of the event final, and its constructor const.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  EventFieldType() : super(name: 'event_field_type', description: 'An event has final fields and a const constructor.');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));

  /// The fields of [event] that are not `final`, static ones left out.
  static List<VariableDeclaration> mutableFieldsOf(EventDeclaration event) => <VariableDeclaration>[
    for (final field in event.node.body.members.whereType<FieldDeclaration>())
      if (!field.isStatic && !field.fields.isFinal && !field.fields.isConst) ...field.fields.variables,
  ];

  /// Whether [event] declares a `const` generative constructor.
  static bool hasConstConstructor(EventDeclaration event) => event.node.body.members
      .whereType<ConstructorDeclaration>()
      .any((constructor) => constructor.constKeyword != null && constructor.factoryKeyword == null);
}

/// Reports the events that break [EventFieldType].
final class _Visitor extends SimpleAstVisitor<void> {
  final EventFieldType rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final event in EventDeclaration.inUnit(node)) {
      for (final variable in EventFieldType.mutableFieldsOf(event)) {
        rule.reportAtToken(variable.name, arguments: <Object>[variable.name.lexeme, 'is not final']);
      }
      if (EventFieldType.hasConstConstructor(event)) continue;
      rule.reportAtToken(event.node.namePart.typeName, arguments: <Object>[event.name, 'has no const constructor']);
    }
  }
}
